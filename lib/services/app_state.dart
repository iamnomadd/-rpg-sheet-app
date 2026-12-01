import 'dart:async';
import 'dart:convert';
import 'dart:math';
import '../core/app_version.dart';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/campaign.dart';
import '../models/character.dart';
import '../models/rpg_system.dart';
import '../utils/error_message.dart';
import 'backup_merge.dart';
import 'character_publish_queue.dart';
import 'cloud_service.dart';
import 'safe_items.dart';

/// Espaço de referência do armazenamento do navegador (~5 MB por site).
const storageQuotaBytes = 5 * 1024 * 1024;

/// Acima disso, um personagem 2D personalizado não é salvo.
const customSpriteStorageLimitBytes = 4.5 * 1024 * 1024;

/// Mensagem do aviso de salvamento que falhou.
const saveFailedMessage = 'Não foi possível salvar neste aparelho: o espaço está cheio. Remova personagens 2D personalizados ou exporte um backup em Dados e sincronização.';

class AppState extends ChangeNotifier {
  final _uuid = const Uuid();
  List<Character> characters = [];
  List<RpgSystem> systems = [];
  List<Campaign> campaigns = [];
  bool loaded = false;

  /// Dispensa o aviso de dados que não puderam ser lidos (só nesta sessão).
  void dismissLoadWarning() {
    loadWarningDismissed = true;
    notifyListeners();
  }

  /// 1.3.95: o que não pôde ser lido ao abrir os dados salvos (itens pulados,
  /// texto inválido ou erro inesperado). Nulo quando tudo foi lido.
  LoadWarning? loadWarning;

  /// O aviso de [loadWarning] foi dispensado nesta sessão.
  bool loadWarningDismissed = false;

  /// Cópias guardadas dos dados que não puderam ser lidos (chave → texto
  /// original). Nunca são apagadas automaticamente; vão no backup exportado.
  Map<String, String> unreadableCopies = {};

  /// 1.3.96: itens da nuvem que este aparelho não conseguiu ler na última
  /// sincronização (rótulos "Ficha: Aaron"). Enquanto houver, nada é enviado
  /// sem eles, a não ser pelo botão "Enviar mesmo assim".
  List<String> cloudUnreadableItems = [];

  /// As cópias desses itens foram guardadas neste aparelho.
  bool cloudUnreadableCopied = false;

  /// Ligado só durante o "Enviar mesmo assim" (nunca na automática).
  bool _sendWithoutUnreadable = false;

  /// Listas que o [save] não grava (a cópia dos dados ilegíveis não pôde ser
  /// guardada: gravar apagaria o original).
  final Set<String> _saveBlocked = {};
  String themeId = 'classic';
  bool largeText = false;
  bool compactMode = false;
  bool reduceAnimations = false;
  bool masterToolsEnabled = false;
  bool autoSync = true;

  /// Último "é administrador do app" conhecido (1.3.91), só para a tela de
  /// Configurações não piscar no primeiro quadro. NÃO é checagem de
  /// segurança: a tela de convites e o servidor continuam exigindo admin.
  bool lastKnownAppAdmin = false;
  DateTime? lastLocalChangeUtc;

  /// Ligada pelo "Apagar todos os dados": enquanto estiver ligada e a nuvem
  /// tiver dados, a sincronização só traz a nuvem de volta (aparelho vazio) e
  /// nunca substitui o backup sem confirmação (chave 'cloud_restore_pending').
  bool cloudRestorePending = false;

  /// Exclusões feitas pelo usuário ({kind, id, deletedAt}), para a junção da
  /// sincronização não trazer de volta o que foi apagado em outro aparelho.
  List<Map<String, dynamic>> deletedItems = [];

  /// O último salvamento falhou (por exemplo, espaço cheio). A interface mostra
  /// um aviso fixo até um salvamento dar certo.
  bool lastSaveFailed = false;
  String? lastSaveError;

  /// Tamanho aproximado (em caracteres ≈ bytes) do que o app guarda neste
  /// aparelho, recalculado no load e a cada salvamento.
  int storageUsage = 0;

  /// Substitui a gravação de textos nos testes (para simular falha).
  @visibleForTesting
  Future<bool> Function(String key, String value)? writeStringOverride;
  DateTime? lastSyncUtc;
  String syncStatus = 'Aguardando';
  bool _applyingCloud = false;
  bool _syncing = false;
  Timer? _autoSyncDebounce;
  int _localRevision = 0;

  static List<RpgSystem> _builtInSystems() => [
        RpgSystem(
          id: 'generic',
          name: 'Sistema Padrão',
          description: 'Ficha genérica e flexível do Grimório.',
          attributes: ['FOR', 'DES', 'CON', 'INT', 'SAB', 'CAR'],
          skills: [],
          resources: ['Vida', 'Energia'],
          sections: ['História', 'Traços', 'Anotações'],
          dice: [4, 6, 8, 10, 12, 20, 100],
        ),
        RpgSystem(
          id: 'dnd5e',
          name: 'D&D 5e',
          description: 'Estrutura para Dungeons & Dragons 5ª edição.',
          attributes: ['Força', 'Destreza', 'Constituição', 'Inteligência', 'Sabedoria', 'Carisma'],
          skills: ['Acrobacia', 'Arcanismo', 'Atletismo', 'Atuação', 'Enganação', 'Furtividade', 'História', 'Intimidação', 'Intuição', 'Investigação', 'Lidar com Animais', 'Medicina', 'Natureza', 'Percepção', 'Persuasão', 'Prestidigitação', 'Religião', 'Sobrevivência'],
          resources: ['Vida', 'PV Temporários', 'Inspiração'],
          sections: ['Classe e Subclasse', 'Antecedente', 'CA e Iniciativa', 'Salvaguardas', 'Dados de Vida', 'Testes contra Morte', 'Proficiências e Idiomas', 'Magias', 'Traços', 'Anotações'],
          dice: [4, 6, 8, 10, 12, 20, 100],
          skillAttributes: Map<String, String>.from(dnd5eSkillAttributes),
        ),
        RpgSystem(
          id: 'tormenta20',
          name: 'Tormenta20',
          description: 'Estrutura de personagem para Tormenta20.',
          attributes: ['Força', 'Destreza', 'Constituição', 'Inteligência', 'Sabedoria', 'Carisma'],
          skills: ['Acrobacia', 'Adestramento', 'Atletismo', 'Atuação', 'Cavalgar', 'Conhecimento', 'Cura', 'Diplomacia', 'Enganação', 'Fortitude', 'Furtividade', 'Guerra', 'Iniciativa', 'Intimidação', 'Intuição', 'Investigação', 'Jogatina', 'Ladinagem', 'Luta', 'Misticismo', 'Nobreza', 'Ofício', 'Percepção', 'Pilotagem', 'Pontaria', 'Reflexos', 'Religião', 'Sobrevivência', 'Vontade'],
          resources: ['PV', 'PM'],
          sections: ['Origem', 'Raça', 'Classe', 'Defesa', 'Deslocamento', 'Proficiências', 'Poderes', 'Magias', 'Anotações'],
          dice: [4, 6, 8, 10, 12, 20, 100],
        ),
        RpgSystem(
          id: 'ordem_paranormal',
          name: 'Ordem Paranormal',
          description: 'Estrutura de agente para Ordem Paranormal RPG.',
          attributes: ['Agilidade', 'Intelecto', 'Vigor', 'Presença', 'Força'],
          skills: ['Acrobacia', 'Adestramento', 'Artes', 'Atletismo', 'Atualidades', 'Ciências', 'Crime', 'Diplomacia', 'Enganação', 'Fortitude', 'Furtividade', 'Iniciativa', 'Intimidação', 'Intuição', 'Investigação', 'Luta', 'Medicina', 'Ocultismo', 'Percepção', 'Pilotagem', 'Pontaria', 'Profissão', 'Reflexos', 'Religião', 'Sobrevivência', 'Tática', 'Tecnologia', 'Vontade'],
          resources: ['PV', 'PE', 'Sanidade'],
          sections: ['Origem', 'Classe e Trilha', 'NEX', 'Defesa', 'Deslocamento', 'Proteção e Resistências', 'Rituais', 'Poderes', 'Anotações'],
          dice: [4, 6, 8, 10, 12, 20, 100],
        ),
        RpgSystem(
          id: 'shadowdark',
          name: 'Shadowdark',
          description: 'Estrutura enxuta para Shadowdark RPG.',
          attributes: ['FOR', 'DES', 'CON', 'INT', 'SAB', 'CAR'],
          skills: [],
          resources: ['PV'],
          sections: ['Classe', 'Ancestralidade', 'CA', 'Iniciativa', 'Talentos', 'Magias', 'Equipamento', 'Tochas e Luz', 'Anotações'],
          dice: [4, 6, 8, 10, 12, 20, 100],
        ),
      ];

  List<dynamic> _safeDecodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded : const [];
    } catch (_) {
      return const [];
    }
  }

  /// Prefixo das chaves com as cópias dos dados que não puderam ser lidos.
  static bool isUnreadableCopyKey(String key) => RegExp(r'^(characters|systems|campaigns)_unreadable_backup').hasMatch(key);

  /// Guarda [content] (texto original) em 'LISTA_unreadable_backup' (LISTA = [list]). Nunca
  /// grava por cima de uma cópia diferente: uma cópia nova ganha um sufixo
  /// com a data. Conteúdo igual a uma cópia existente não é guardado de novo.
  /// Devolve a chave usada, ou null se a gravação falhou.
  Future<String?> _keepUnreadableCopy(SharedPreferences prefs, String list, String content) async {
    final base = '${list}_unreadable_backup';
    for (final key in prefs.getKeys()) {
      if ((key == base || key.startsWith('${base}_')) && prefs.get(key) == content) {
        unreadableCopies[key] = content;
        return key;
      }
    }
    var key = base;
    if (prefs.containsKey(key)) {
      final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(RegExp(r'[^0-9]'), '').substring(0, 14);
      key = '${base}_$stamp';
      for (var n = 2; prefs.containsKey(key); n++) {
        key = '${base}_${stamp}_$n';
      }
    }
    try {
      if (!await _setString(prefs, key, content)) return null;
    } catch (_) {
      return null;
    }
    unreadableCopies[key] = content;
    return key;
  }

  /// Lê uma lista salva item por item. Texto inválido (ou que não é uma
  /// lista): guarda o texto inteiro à parte e devolve []. Itens com problema:
  /// guarda só esses itens à parte e devolve os bons. Sem conseguir guardar a
  /// cópia, a lista não é gravada nesta sessão.
  Future<List<T>> _loadList<T>(SharedPreferences prefs, String list, T Function(Map<String, dynamic>) parse, LoadWarning warning) async {
    String? text;
    try {
      final value = prefs.get(list);
      if (value == null) return [];
      text = value is String ? value : jsonEncode(value);
      if (text.trim().isEmpty) return [];
      Object? decoded;
      try {
        decoded = jsonDecode(text);
      } catch (_) {
        decoded = null;
      }
      if (decoded is! List) {
        warning.unreadableLists.add(list);
        await _keepCopyOrBlock(prefs, list, text, warning);
        return [];
      }
      final result = decodeItems(decoded, parse);
      if (result.skipped.isNotEmpty) {
        warning.skipped[list] = result.skipped.length;
        await _keepCopyOrBlock(prefs, list, jsonEncode(result.skipped), warning);
      }
      return result.items;
    } catch (e) {
      // Erro inesperado: nada desta lista é carregado e o texto original fica
      // guardado à parte.
      warning.errors.add('${dataListLabels[list]}: $e');
      warning.unreadableLists.add(list);
      if (text != null) {
        await _keepCopyOrBlock(prefs, list, text, warning);
      } else {
        warning.saveBlocked.add(list);
        _saveBlocked.add(list);
      }
      return [];
    }
  }

  Future<void> _keepCopyOrBlock(SharedPreferences prefs, String list, String content, LoadWarning warning) async {
    final key = await _keepUnreadableCopy(prefs, list, content);
    if (key != null) {
      warning.backupKeys.add(key);
    } else {
      warning.saveBlocked.add(list);
      _saveBlocked.add(list);
    }
  }

  /// Mantém fichas/sistemas personalizados existentes e garante os cinco
  /// presets oficiais do app. O preset genérico antigo é atualizado para
  /// "Sistema Padrão" sem trocar seu id, preservando todas as fichas já
  /// vinculadas a "generic".
  void _ensureBuiltInSystems() {
    for (final preset in _builtInSystems().reversed) {
      final index = systems.indexWhere((item) => item.id == preset.id);
      if (index < 0) {
        systems.insert(0, preset);
      } else if (preset.id == 'generic') {
        final current = systems[index];
        if (current.name == 'Sistema Genérico') {
          systems[index] = current.copyWith(name: 'Sistema Padrão');
        }
      }
    }
  }

  /// Abre os dados salvos (1.3.95: nunca fica preso carregando). Cada ficha,
  /// sistema e campanha é lido sozinho; o que não puder ser lido é guardado à
  /// parte e fica em [loadWarning]. Qualquer erro inesperado também libera a
  /// tela ([loaded] = true) com o que foi possível ler.
  Future<void> load() async {
    final warning = LoadWarning();
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      try {
        themeId = prefs.getString('theme_id') ?? 'classic';
        largeText = prefs.getBool('large_text') ?? false;
        compactMode = prefs.getBool('compact_mode') ?? false;
        reduceAnimations = prefs.getBool('reduce_animations') ?? false;
        masterToolsEnabled = prefs.getBool('master_tools_enabled') ?? false;
        autoSync = prefs.getBool('auto_sync') ?? true;
        lastKnownAppAdmin = prefs.getBool('last_known_app_admin') ?? false;
        lastLocalChangeUtc = DateTime.tryParse(prefs.getString('last_local_change_utc') ?? '')?.toUtc();
        cloudRestorePending = prefs.getBool('cloud_restore_pending') ?? false;
        lastSyncUtc = DateTime.tryParse(prefs.getString('last_sync_utc') ?? '')?.toUtc();
      } catch (e) {
        warning.errors.add('Preferências: $e');
      }
      try {
        // Exclusões com mais de 90 dias são descartadas.
        deletedItems = cleanDeletedItems(_safeDecodeList(prefs.getString('deleted_items')));
      } catch (e) {
        warning.errors.add('Exclusões: $e');
      }
      unreadableCopies = {
        for (final key in prefs.getKeys())
          if (isUnreadableCopyKey(key) && prefs.get(key) is String) key: prefs.get(key) as String,
      };

      characters = await _loadList(prefs, 'characters', Character.fromJson, warning);
      systems = await _loadList(prefs, 'systems', RpgSystem.fromJson, warning);
      campaigns = await _loadList(prefs, 'campaigns', Campaign.fromJson, warning);
    } catch (e) {
      warning.errors.add('$e');
    }
    try {
      _ensureBuiltInSystems();
    } catch (e) {
      warning.errors.add('Sistemas padrão: $e');
      if (!systems.any((s) => s.id == 'generic')) systems = [_builtInSystems().first, ...systems];
    }
    if (!warning.isEmpty) {
      loadWarning = warning;
      debugPrint('Dados salvos com problema: ${warning.detailLines.join(' | ')}');
    }

    loaded = true;
    if (prefs != null) storageUsage = _storageUsageOf(prefs);
    notifyListeners();
    // Local data is ready immediately. Cloud sync runs after startup instead of
    // holding the first usable screen behind network/auth latency.
    if (autoSync && prefs != null) {
      Future<void>.delayed(const Duration(milliseconds:900),(){
        // Confere de novo: o "Apagar todos os dados" pode ter desligado a
        // sincronização automática nesse meio-tempo.
        if (autoSync) syncNow(silent:true, automatic:true);
      });
    }
  }

  /// Grava o estado local. Com [markLocalChange] false (só o "Apagar todos os
  /// dados" e a aplicação da nuvem), não marca uma alteração local nova nem
  /// agenda sincronização.
  ///
  /// Nunca lança: se a gravação falhar (por exemplo, espaço cheio no
  /// navegador), liga [lastSaveFailed], guarda a mensagem e avisa a interface.
  /// Os dados continuam na memória (e a sincronização, se ligada, segue).
  Future<void> save({bool markLocalChange = true}) async {
    Object? failure;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      final results = <bool>[
        // 1.3.95: uma lista cuja cópia de segurança não pôde ser guardada no
        // load não é gravada (gravar apagaria os dados originais).
        for (final key in const ['characters', 'systems', 'campaigns'])
          if (!_saveBlocked.contains(key)) await _setString(prefs, key, _dataKeyValue(key)),
        await _setString(prefs, 'deleted_items', jsonEncode(deletedItems)),
        await prefs.setString('theme_id', themeId),
        await prefs.setBool('large_text', largeText),
        await prefs.setBool('compact_mode', compactMode),
        await prefs.setBool('reduce_animations', reduceAnimations),
        await prefs.setBool('master_tools_enabled', masterToolsEnabled),
        await prefs.setBool('auto_sync', autoSync),
      ];
      if (results.contains(false)) failure = 'O armazenamento recusou a gravação.';
      // 1.3.95: o histórico de dados saiu do app; as chaves antigas somem.
      for (final key in _legacyDiceKeys) {
        if (prefs.containsKey(key)) await prefs.remove(key);
      }
    } catch (e) {
      failure = e;
    }
    if (!_applyingCloud && markLocalChange) {
      _localRevision++;
      lastLocalChangeUtc = DateTime.now().toUtc();
      try {
        await prefs?.setString('last_local_change_utc', lastLocalChangeUtc!.toIso8601String());
      } catch (e) {
        failure ??= e;
      }
    }
    try {
      if (lastSyncUtc != null) await prefs?.setString('last_sync_utc', lastSyncUtc!.toIso8601String());
    } catch (e) {
      failure ??= e;
    }
    if (prefs != null) storageUsage = _storageUsageOf(prefs);
    final failed = failure != null;
    if (failed) debugPrint('Salvar falhou: $failure');
    if (failed != lastSaveFailed || failed) {
      lastSaveFailed = failed;
      lastSaveError = failed ? failure.toString() : null;
      notifyListeners();
    }
    if (!_applyingCloud && markLocalChange && autoSync && loaded) {
      _autoSyncDebounce?.cancel();
      _autoSyncDebounce=Timer(const Duration(milliseconds:700),(){
        syncNow(silent:true, automatic:true);
      });
    }
  }

  Future<bool> _setString(SharedPreferences prefs, String key, String value) {
    final override = writeStringOverride;
    return override != null ? override(key, value) : prefs.setString(key, value);
  }

  /// Chaves de dados que o [save] grava a partir da memória.
  static const _dataKeys = ['characters', 'systems', 'campaigns', 'deleted_items'];

  /// Chaves do antigo histórico de dados (removidas na próxima gravação).
  static const _legacyDiceKeys = ['dice_history', 'saved_rolls'];

  static int _entrySize(String key, Object? value) {
    // No navegador cada chave fica como 'flutter.<chave>' e o valor em JSON.
    final text = value is String ? value.length + 2 : '$value'.length;
    return 'flutter.$key'.length + text;
  }

  static int _storageUsageOf(SharedPreferences prefs) {
    var total = 0;
    for (final key in prefs.getKeys()) {
      total += _entrySize(key, prefs.get(key));
    }
    return total;
  }

  String _dataKeyValue(String key) => switch (key) {
        'characters' => jsonEncode(characters.map((e) => e.toJson()).toList()),
        'systems' => jsonEncode(systems.map((e) => e.toJson()).toList()),
        'campaigns' => jsonEncode(campaigns.map((e) => e.toJson()).toList()),
        _ => jsonEncode(deletedItems),
      };

  /// Tamanho que o armazenamento teria com os dados que estão na memória
  /// agora (antes de salvar), para recusar mudanças que não cabem.
  Future<int> projectedStorageUsage() async {
    final prefs = await SharedPreferences.getInstance();
    var total = 0;
    for (final key in prefs.getKeys()) {
      if (!_dataKeys.contains(key) && !_legacyDiceKeys.contains(key)) total += _entrySize(key, prefs.get(key));
    }
    for (final key in _dataKeys) {
      total += _entrySize(key, _dataKeyValue(key));
    }
    return total;
  }

  /// Data de agora para marcar itens alterados pelo usuário.
  static String _nowIso() => DateTime.now().toUtc().toIso8601String();

  /// Registra a exclusão feita pelo usuário (vale também para outros
  /// aparelhos, via sincronização).
  void _recordDeletion(String kind, String id) {
    deletedItems.removeWhere((e) => e['kind'] == kind && e['id'] == id);
    deletedItems.add({'kind': kind, 'id': id, 'deletedAt': _nowIso()});
  }

  Map<String, dynamic> cloudPayload() => {
        'backupSchema': 5,
        'appVersion': appVersion,
        'characters': characters.map((e) => e.toJson()).toList(),
        'systems': systems.map((e) => e.toJson()).toList(),
        'campaigns': campaigns.map((e) => e.toJson()).toList(),
        'preferences': {
          'themeId': themeId,
          'largeText': largeText,
          'compactMode': compactMode,
          'reduceAnimations': reduceAnimations,
          'masterToolsEnabled': masterToolsEnabled,
        },
        'localChangedAt': lastLocalChangeUtc?.toIso8601String(),
        'deletedItems': deletedItems,
      };

  /// Aparelho sem fichas e sem campanhas.
  bool get isLocalEmpty => characters.isEmpty && campaigns.isEmpty;

  /// Quantas fichas e campanhas há num backup da nuvem.
  static ({int characters, int campaigns}) backupCounts(Map<String, dynamic>? payload) {
    int count(Object? value) => value is List ? value.length : 0;
    return (characters: count(payload?['characters']), campaigns: count(payload?['campaigns']));
  }

  /// O envio substituiria um backup da nuvem com dados por um aparelho vazio.
  bool wouldOverwriteCloudWithEmpty(Map<String, dynamic>? cloudPayload) {
    if (!isLocalEmpty || cloudPayload == null) return false;
    final counts = backupCounts(cloudPayload);
    return counts.characters > 0 || counts.campaigns > 0;
  }

  /// Quantos itens (fichas, sistemas, campanhas) de [cloud] sumiriam se
  /// [upload] fosse enviado no lugar dele, sem contar os excluídos de
  /// propósito ([deleted]). Itens da nuvem que este aparelho não conseguiu
  /// ler não entram em [upload]; enviar apagaria esses itens da nuvem.
  static int cloudItemsMissingFrom(Map<String, dynamic>? cloud, Map<String, dynamic> upload, List<Map<String, dynamic>> deleted) =>
      cloudItemsMissingList(cloud, upload, deleted).length;

  /// Os itens de [cloud] que sumiriam se [upload] fosse enviado (ver
  /// [cloudItemsMissingFrom]), com a lista de onde vieram (1.3.96).
  static List<({String list, Object? item})> cloudItemsMissingList(Map<String, dynamic>? cloud, Map<String, dynamic> upload, List<Map<String, dynamic>> deleted) {
    if (cloud == null) return const [];
    const kinds = {'characters': 'character', 'systems': 'system', 'campaigns': 'campaign'};
    final missing = <({String list, Object? item})>[];
    for (final MapEntry(key: list, value: kind) in kinds.entries) {
      final uploadList = upload[list] as List? ?? const [];
      final uploadIds = {
        for (final item in uploadList)
          if (item is Map) item['id']?.toString() ?? '',
      };
      final deletedIds = {
        for (final d in deleted)
          if (d['kind'] == kind) d['id']?.toString(),
      };
      final cloudList = cloud[list];
      if (cloudList is! List) continue;
      // Itens sem id (dados antigos) ficam com id '' no aparelho: compara as
      // quantidades.
      final cloudWithoutId = <Object?>[];
      for (final item in cloudList) {
        if (item is! Map) {
          // Nem é um item: nenhum aparelho o lê; enviar o apagaria.
          missing.add((list: list, item: item));
          continue;
        }
        final id = item['id']?.toString() ?? '';
        if (id.isEmpty) {
          cloudWithoutId.add(item);
        } else if (!uploadIds.contains(id) && !deletedIds.contains(id)) {
          missing.add((list: list, item: item));
        }
      }
      final uploadWithoutId = uploadList.where((item) => item is Map && (item['id']?.toString() ?? '').isEmpty).length;
      if (cloudWithoutId.length > uploadWithoutId) {
        for (final item in cloudWithoutId.skip(uploadWithoutId)) {
          missing.add((list: list, item: item));
        }
      }
    }
    return missing;
  }

  /// Rótulo de um item da nuvem que não pôde ser lido: "Ficha: Aaron" ou
  /// "Sistema: Sem nome (a1b2c3)".
  static String unreadableItemLabel(String list, Object? item) {
    final kind = switch (list) {
      'characters' => 'Ficha',
      'systems' => 'Sistema',
      _ => 'Campanha',
    };
    final name = item is Map ? item['name'] : null;
    if (name is String && name.trim().isNotEmpty) return '$kind: ${name.trim()}';
    final id = item is Map ? (item['id']?.toString() ?? '') : '';
    final shortId = id.length > 6 ? id.substring(0, 6) : id;
    return shortId.isEmpty ? '$kind: Sem nome' : '$kind: Sem nome ($shortId)';
  }

  /// Liga/desliga a marca de "aparelho apagado, nuvem a restaurar" e grava.
  Future<void> setCloudRestorePending(bool value) async {
    cloudRestorePending = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('cloud_restore_pending', value);
  }

  /// O backup tem pelo menos uma ficha ou campanha.
  static bool backupHasData(Map<String, dynamic>? payload) {
    final counts = backupCounts(payload);
    return counts.characters > 0 || counts.campaigns > 0;
  }

  /// Sincroniza juntando por item (1.3.68): baixa a nuvem; sem backup, envia
  /// o aparelho; com backup, calcula a junção ([mergeBackups]), aplica no
  /// aparelho se mudou algo (sem marcar alteração local nova) e envia se a
  /// nuvem precisar. Se o envio esbarrar num conflito (a nuvem mudou no meio),
  /// refaz o ciclo uma vez.
  ///
  /// [automatic] (a sincronização ao abrir o app e a do salvamento): com o
  /// aparelho sem nada para guardar e sem sessão salva, não cria uma conta
  /// anônima nova (não chama ensureSession).
  Future<String> syncNow({bool silent = false, bool automatic = false}) async {
    if (_syncing) return syncStatus;
    if (!CloudService.configured) {
      syncStatus = 'Nuvem não configurada';
      if (!silent) notifyListeners();
      return syncStatus;
    }
    if (automatic && !hasDataToKeep && await CloudService.loadSession() == null) {
      syncStatus = 'Nada para sincronizar ainda';
      if (!silent) notifyListeners();
      return syncStatus;
    }
    _syncing = true;
    syncStatus = 'Sincronizando…';
    if (!silent) notifyListeners();
    try {
      for (var attempt = 1;; attempt++) {
        try {
          await _syncOnce();
          break;
        } on AppMessageException catch (e) {
          // Conflito no envio: a nuvem mudou entre o download e o envio.
          if (attempt >= 2 || !_isCloudConflict(e)) rethrow;
        }
      }
      lastSyncUtc = DateTime.now().toUtc();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_sync_utc', lastSyncUtc!.toIso8601String());
      if (lastLocalChangeUtc != null) await prefs.setString('last_local_change_utc', lastLocalChangeUtc!.toIso8601String());
    } catch (_) {
      syncStatus = 'Falha na sincronização';
      if (!silent) rethrow;
    } finally {
      _syncing = false;
      notifyListeners();
    }
    return syncStatus;
  }

  static bool _isCloudConflict(AppMessageException e) => e is CloudConflictException;

  /// Ids dos sistemas que já vêm com o app.
  static final Set<String> _builtInSystemIds = _builtInSystems().map((s) => s.id).toSet();

  /// Há algo deste aparelho para guardar na nuvem (fichas, campanhas ou
  /// sistemas personalizados).
  bool get hasDataToKeep => characters.isNotEmpty || campaigns.isNotEmpty || systems.any((s) => !_builtInSystemIds.contains(s.id));

  static bool _sameData(Map<String, dynamic> a, Map<String, dynamic> b) => jsonEncode(backupDataView(a)) == jsonEncode(backupDataView(b));

  Future<void> _syncOnce() async {
    final revisionAtStart = _localRevision;
    final session = await CloudService.ensureSession();
    final cloud = await CloudService.downloadSnapshot(session);
    if (cloud == null) {
      // Nada a proteger na nuvem: envia o aparelho.
      if (cloudRestorePending) await setCloudRestorePending(false);
      await CloudService.uploadBackup(session, cloudPayload());
      syncStatus = 'Enviado para a nuvem';
      return;
    }
    final wasLocalEmpty = isLocalEmpty;
    // Aparelho vazio SEM exclusões registradas = "Apagar todos os dados" (ou
    // aparelho novo): não envia por cima da nuvem. Com exclusões (por exemplo,
    // a última ficha foi excluída), envia a junção normalmente.
    final blockEmptyUpload = wasLocalEmpty && deletedItems.isEmpty;
    final local = cloudPayload();
    final merged = mergeBackups(local, cloud.payload, localTime: lastLocalChangeUtc, cloudTime: cloud.updatedAt);
    final changesLocal = !_sameData(merged, local);
    final changesCloud = !_sameData(merged, cloud.payload);
    if (changesLocal || changesCloud) {
      // Alteração local durante a requisição: não sobrescreve o aparelho; a
      // próxima sincronização junta com segurança.
      if (revisionAtStart != _localRevision) {
        syncStatus = 'Alterações locais preservadas';
        return;
      }
    }
    if (changesLocal) {
      _applyingCloud = true;
      try {
        await replaceFromBackup(merged);
      } finally {
        _applyingCloud = false;
      }
    }
    var uploaded = false;
    var keptUnreadable = false;
    var unreadable = const <({String list, Object? item})>[];
    if (changesCloud) {
      if (blockEmptyUpload && backupHasData(cloud.payload)) {
        // Proteção da 1.3.66: um aparelho vazio nunca envia sozinho por cima de
        // um backup com dados (ele só recebe a nuvem neste ciclo).
      } else {
        // 1.3.95: algum item da nuvem (não excluído) não pôde ser lido neste
        // aparelho e sumiria do backup: não envia (a nuvem fica como está).
        // 1.3.96: guarda uma cópia de cada um e lista na Sincronização; só o
        // botão "Enviar mesmo assim" envia sem eles, e só com a cópia guardada.
        unreadable = cloudItemsMissingList(cloud.payload, cloudPayload(), deletedItems);
        final copied = unreadable.isEmpty || await _keepCloudUnreadableCopies(unreadable);
        if (unreadable.isNotEmpty && !(_sendWithoutUnreadable && copied)) {
          keptUnreadable = true;
        } else {
          await CloudService.uploadBackup(session, cloudPayload(), expectedCloudUpdatedAt: cloud.updatedAt);
          uploaded = true;
        }
      }
    }
    if (!keptUnreadable && cloudUnreadableItems.isNotEmpty) {
      cloudUnreadableItems = [];
      cloudUnreadableCopied = false;
    }
    // Depois do "Apagar todos os dados", a junção já trouxe a nuvem.
    if (cloudRestorePending) await setCloudRestorePending(false);
    syncStatus = uploaded
        ? 'Alterações enviadas'
        : keptUnreadable
            ? unreadableStatus(unreadable.length)
        : changesLocal
            ? 'Atualizado pela nuvem'
            : wasLocalEmpty && changesCloud
                ? 'Nada enviado: este aparelho está vazio'
                : 'Tudo sincronizado';
  }

  /// "Nada enviado: N itens da nuvem não puderam ser lidos. Veja em
  /// Sincronização." (1.3.96)
  static String unreadableStatus(int count) => count == 1
      ? 'Nada enviado: 1 item da nuvem não pôde ser lido. Veja em Sincronização.'
      : 'Nada enviado: $count itens da nuvem não puderam ser lidos. Veja em Sincronização.';

  /// Guarda o JSON original de cada item da nuvem que não pôde ser lido (nas
  /// chaves de cópia da 1.3.95, sem gravar por cima) e lista os itens em
  /// [cloudUnreadableItems]. Devolve true se todas as cópias foram guardadas.
  Future<bool> _keepCloudUnreadableCopies(List<({String list, Object? item})> items) async {
    var ok = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final list in const ['characters', 'systems', 'campaigns']) {
        final ofList = [for (final entry in items) if (entry.list == list) entry.item];
        if (ofList.isEmpty) continue;
        if (await _keepUnreadableCopy(prefs, list, jsonEncode(ofList)) == null) ok = false;
      }
    } catch (_) {
      ok = false;
    }
    cloudUnreadableItems = [for (final entry in items) unreadableItemLabel(entry.list, entry.item)];
    cloudUnreadableCopied = ok;
    return ok;
  }

  /// "Manter na nuvem": não envia nada; só esconde a lista até a próxima
  /// sincronização encontrar os itens de novo.
  void keepUnreadableInCloud() {
    cloudUnreadableItems = [];
    notifyListeners();
  }

  /// "Enviar mesmo assim" (só pelo botão): sincroniza enviando o aparelho sem
  /// os itens da nuvem que não puderam ser lidos, desde que a cópia de cada um
  /// tenha sido guardada. Devolve a mensagem para mostrar.
  Future<String> sendWithoutUnreadable() async {
    _sendWithoutUnreadable = true;
    try {
      await syncNow(silent: true);
    } finally {
      _sendWithoutUnreadable = false;
    }
    if (cloudUnreadableItems.isNotEmpty && !cloudUnreadableCopied) {
      return 'Não foi possível guardar a cópia neste aparelho. Nada foi enviado.';
    }
    return syncStatus;
  }

  Future<void> setAutoSync(bool value) async {
    autoSync = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_sync', value);
    notifyListeners();
    if (value) await syncNow(silent: true);
  }

  Future<Character> addCharacter({
    required String name,
    String systemId = 'generic',
  }) async {
    final system = systems.firstWhere(
      (s) => s.id == systemId,
      orElse: () => systems.firstWhere((s) => s.id == 'generic'),
    );

    final attributes = <String, int>{};
    for (final attribute in system.attributes) {
      attributes[attribute] = system.initialAttributeValue;
    }

    final resourceValues = <String, int>{};
    final resourceMaxValues = <String, int>{};
    for (final resource in system.resources) {
      final key = resource.toLowerCase();
      final isLife = key == 'vida' || key == 'pv';
      final isEnergy = key == 'energia' || key == 'pm' || key == 'pe';
      final isSanity = key == 'sanidade';
      final isInspiration = key == 'inspiração';
      final isTemporaryHp = key == 'pv temporários';
      final start = isLife ? 10 : isSanity ? 10 : isInspiration ? 0 : isTemporaryHp ? 0 : isEnergy ? 0 : 0;
      resourceValues[resource] = start;
      resourceMaxValues[resource] = isLife || isSanity ? 10 : 0;
    }

    final sectionNotes = <String, String>{};
    for (final section in system.sections) {
      sectionNotes[section] = '';
    }

    final character = Character(
      id: _uuid.v4(),
      name: name,
      systemId: system.id,
      attributes: attributes,
      resourceValues: resourceValues,
      resourceMaxValues: resourceMaxValues,
      sectionNotes: sectionNotes,
      updatedAt: _nowIso(),
    );
    characters.add(character);
    await save();
    notifyListeners();
    return character;
  }

  /// Limpeza na nuvem ao apagar uma ficha compartilhada (vínculos com o
  /// Mestre e a ficha publicada). Substituível só em testes.
  @visibleForTesting
  Future<void> Function(String characterId, String shareCode) deleteSharedCleanup = _deleteSharedInCloud;

  static Future<void> _deleteSharedInCloud(String characterId, String shareCode) async {
    if (!CloudService.configured) return;
    final session = await CloudService.loadSession();
    if (session == null) return;
    try { await CloudService.deleteLinkRequestsByShareCode(session, shareCode); } catch (_) {}
    await CloudService.deleteSharedCharacter(session, characterId);
  }

  Future<void> deleteCharacter(String id) async {
    final shareCode = characters.where((c) => c.id == id).map((c) => c.shareCode).firstWhere((code) => code.isNotEmpty, orElse: () => '');
    if (characters.any((c) => c.id == id)) _recordDeletion('character', id);
    characters.removeWhere((c) => c.id == id);
    await save();
    notifyListeners();
    if (shareCode.isEmpty) return;
    // Melhor esforço e sem atrasar a remoção local; offline ou sem sessão, a
    // reconciliação do Mestre cobre o vínculo.
    unawaited(() async {
      try { await deleteSharedCleanup(id, shareCode); } catch (_) {}
    }());
  }

  Future<void> addImportedCharacter(Character character) async {
    character.updatedAt = _nowIso();
    characters.add(character);
    await save();
    notifyListeners();
  }

  /// Lê fichas, sistemas e campanhas de um backup item por item (1.3.95).
  /// Os itens que não puderam ser lidos ficam guardados à parte (como no
  /// load) e a quantidade vem no retorno. 'savedRolls'/'diceHistory' de
  /// backups antigos são ignorados.
  Future<int> _readGameData(Map<String, dynamic> data) async {
    final c = decodeItems(data['characters'], Character.fromJson);
    final s = decodeItems(data['systems'], RpgSystem.fromJson);
    final k = decodeItems(data['campaigns'], Campaign.fromJson);
    characters = c.items;
    systems = s.items;
    campaigns = k.items;
    var skipped = 0;
    for (final (list, raw, result) in [('characters', data['characters'], c), ('systems', data['systems'], s), ('campaigns', data['campaigns'], k)]) {
      // Uma lista que nem é lista conta como 1 item ignorado.
      final lost = raw != null && raw is! List ? [raw] : result.skipped;
      if (lost.isEmpty) continue;
      skipped += lost.length;
      try {
        final prefs = await SharedPreferences.getInstance();
        await _keepUnreadableCopy(prefs, list, jsonEncode(lost));
      } catch (_) {
        // Sem conseguir guardar: os itens continuam na origem (nuvem/arquivo).
      }
    }
    await _keepImportedCopies(data['unreadableBackups']);
    return skipped;
  }

  /// Cópias de dados ilegíveis que vieram num backup exportado (1.3.95):
  /// guardadas de novo neste aparelho, sem gravar por cima de nenhuma.
  Future<void> _keepImportedCopies(Object? copies) async {
    if (copies is! Map) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final entry in copies.entries) {
        final match = RegExp(r'^(characters|systems|campaigns)_unreadable_backup').firstMatch('${entry.key}');
        if (match == null || entry.value is! String) continue;
        await _keepUnreadableCopy(prefs, match.group(1)!, entry.value as String);
      }
    } catch (_) {}
  }

  /// Substitui os dados pelos do backup. Devolve quantos itens não puderam
  /// ser lidos (1.3.95: pulados, com cópia guardada à parte).
  Future<int> replaceFromBackup(Map<String, dynamic> data) async {
    final skipped = await _readGameData(data);
    // Backups antigos (schema 4) não têm exclusões.
    deletedItems = cleanDeletedItems(data['deletedItems']);

    final preferences = Map<String, dynamic>.from(data['preferences'] ?? {});
    themeId = preferences['themeId']?.toString() ?? themeId;
    largeText = preferences['largeText'] is bool
        ? preferences['largeText'] as bool
        : largeText;
    compactMode = preferences['compactMode'] is bool
        ? preferences['compactMode'] as bool
        : compactMode;
    reduceAnimations = preferences['reduceAnimations'] is bool
        ? preferences['reduceAnimations'] as bool
        : reduceAnimations;
    masterToolsEnabled = preferences['masterToolsEnabled'] is bool
        ? preferences['masterToolsEnabled'] as bool
        : masterToolsEnabled;

    if (!systems.any((s) => s.id == 'generic')) {
      systems.insert(0, _builtInSystems().first);
    }

    await save();
    notifyListeners();
    return skipped;
  }

  /// Ids atuais de fichas, campanhas e sistemas, por kind.
  Map<String, Set<String>> _currentIds() => {
        'character': characters.map((c) => c.id).toSet(),
        'campaign': campaigns.map((c) => c.id).toSet(),
        'system': systems.map((s) => s.id).toSet(),
      };

  /// Depois de restaurar um arquivo .rpg (substituir tudo): os itens
  /// restaurados ficam com updatedAt = agora e os ids que existiam antes e
  /// não estão no backup viram exclusões, para a próxima sincronização
  /// respeitar a restauração.
  void _markFileRestore(Map<String, Set<String>> before, List<Map<String, dynamic>> previousDeleted) {
    final now = _nowIso();
    for (final c in characters) {
      c.updatedAt = now;
    }
    for (final c in campaigns) {
      c.updatedAt = now;
    }
    for (final sys in systems) {
      sys.updatedAt = now;
    }
    deletedItems = unionDeletedItems(previousDeleted, deletedItems);
    final after = _currentIds();
    for (final entry in before.entries) {
      for (final id in entry.value.difference(after[entry.key]!)) {
        _recordDeletion(entry.key, id);
      }
    }
  }

  /// Restaurar a partir de um arquivo .rpg (substitui tudo) — ver
  /// [_markFileRestore].
  Future<int> restoreFromFileBackup(Map<String, dynamic> data) async {
    final before = _currentIds();
    final previousDeleted = [...deletedItems];
    final skipped = await replaceFromBackup(data);
    _markFileRestore(before, previousDeleted);
    await save();
    notifyListeners();
    return skipped;
  }

  /// Restaura partes de um backup. Devolve quantos itens não puderam ser
  /// lidos (1.3.95). [restoreRollData] não faz mais nada: o histórico de
  /// dados saiu do app (fica só para quem ainda passa o parâmetro).
  Future<int> restoreBackupSections(
    Map<String, dynamic> data, {
    required bool restoreGameData,
    bool restoreRollData = false,
    required bool restorePreferences,
  }) async {
    final before = _currentIds();
    final previousDeleted = [...deletedItems];
    var skipped = 0;
    if (restoreGameData) {
      skipped = await _readGameData(data);

      if (!systems.any((s) => s.id == 'generic')) {
        systems.insert(0, _builtInSystems().first);
      }
      deletedItems = cleanDeletedItems(data['deletedItems']);
      _markFileRestore(before, previousDeleted);
    }

    if (restorePreferences) {
      final preferences = Map<String, dynamic>.from(data['preferences'] ?? {});
      themeId = preferences['themeId']?.toString() ?? themeId;
      largeText = preferences['largeText'] is bool
          ? preferences['largeText'] as bool
          : largeText;
      compactMode = preferences['compactMode'] is bool
          ? preferences['compactMode'] as bool
          : compactMode;
      reduceAnimations = preferences['reduceAnimations'] is bool
          ? preferences['reduceAnimations'] as bool
          : reduceAnimations;
      masterToolsEnabled = preferences['masterToolsEnabled'] is bool
          ? preferences['masterToolsEnabled'] as bool
          : masterToolsEnabled;
    }

    await save();
    notifyListeners();
    return skipped;
  }

  Future<void> publishExistingShareCodes() async {
    if (!CloudService.configured) return;
    try {
      final session = await CloudService.ensureSession();
      for (final character in characters) {
        if (character.shareCode.isNotEmpty) {
          await CloudService.publishCharacter(session, character.toJson(), character.shareCode);
        }
      }
    } catch (_) {}
  }

  Future<void> updateCharacter(Character character) async {
    final index = characters.indexWhere((c) => c.id == character.id);
    if (index >= 0) {
      character.updatedAt = _nowIso();
      characters[index] = character;
    }
    await save();
    notifyListeners();
    // Ficha que não existe mais localmente (apagada) não é republicada. O envio
    // é agrupado: toques seguidos geram uma publicação do estado mais recente.
    if (index >= 0 && character.shareCode.isNotEmpty && (CloudService.configured || sharedCharacterPublisherOverride != null)) {
      _publishQueue.schedule(character.id);
    }
  }

  /// Substitui o envio da ficha compartilhada nos testes.
  @visibleForTesting
  Future<void> Function(Map<String, dynamic> snapshot, String shareCode)? sharedCharacterPublisherOverride;

  late final CharacterPublishQueue _publishQueue = CharacterPublishQueue(publish: _publishShared);

  /// Envia na hora as publicações pendentes das fichas compartilhadas (o app
  /// foi para segundo plano ou ficou oculto).
  Future<void> flushSharedCharacterPublications() => _publishQueue.flush();

  Future<void> _publishShared(String characterId) async {
    final current = characters.where((c) => c.id == characterId).firstOrNull;
    // Apagada ou descompartilhada depois do agendamento: não publica.
    if (current == null || current.shareCode.isEmpty) return;
    final snapshot = sharedSnapshotFor(current.toJson());
    final override = sharedCharacterPublisherOverride;
    if (override != null) return override(snapshot, current.shareCode);
    final session = await CloudService.loadSession();
    if (session != null) await CloudService.publishCharacter(session, snapshot, current.shareCode);
  }

  Future<void> addSystem(RpgSystem system) async {
    system.updatedAt = _nowIso();
    systems.add(system);
    await save();
    notifyListeners();
  }

  Future<void> updateSystem(
    RpgSystem system, {
    Map<String, String> attributeRenames = const {},
    Map<String, String> skillRenames = const {},
    Map<String, String> resourceRenames = const {},
    Map<String, String> sectionRenames = const {},
  }) async {
    final index = systems.indexWhere((s) => s.id == system.id);
    if (index < 0) return;

    final now = _nowIso();
    for (final character in characters.where((c) => c.systemId == system.id)) {
      // As fichas do sistema podem mudar (renomeações e campos novos).
      character.updatedAt = now;
      for (final entry in attributeRenames.entries) {
        if (character.attributes.containsKey(entry.key)) {
          final value = character.attributes.remove(entry.key)!;
          character.attributes.putIfAbsent(entry.value, () => value);
        }
        // Requisito de atributo da árvore acompanha o nome novo (1.3.76).
        for (final node in character.skillTree) {
          if (node['reqAttribute'] == entry.key) node['reqAttribute'] = entry.value;
        }
      }

      for (final entry in resourceRenames.entries) {
        if (character.resourceValues.containsKey(entry.key)) {
          final value = character.resourceValues.remove(entry.key)!;
          character.resourceValues.putIfAbsent(entry.value, () => value);
        }
        if (character.resourceMaxValues.containsKey(entry.key)) {
          final value = character.resourceMaxValues.remove(entry.key)!;
          character.resourceMaxValues.putIfAbsent(entry.value, () => value);
        }
      }

      for (final entry in sectionRenames.entries) {
        if (character.sectionNotes.containsKey(entry.key)) {
          final value = character.sectionNotes.remove(entry.key)!;
          character.sectionNotes.putIfAbsent(entry.value, () => value);
        }
      }

      for (final entry in skillRenames.entries) {
        character.skills = character.skills
            .map((skill) => skill == entry.key ? entry.value : skill)
            .toSet()
            .toList();
      }

      for (final attribute in system.attributes) {
        character.attributes.putIfAbsent(attribute, () => system.initialAttributeValue);
      }
      for (final resource in system.resources) {
        character.resourceValues.putIfAbsent(resource, () => resource.toLowerCase() == 'vida' ? 10 : 0);
        character.resourceMaxValues.putIfAbsent(resource, () => resource.toLowerCase() == 'vida' ? 10 : 0);
      }
      for (final section in system.sections) {
        character.sectionNotes.putIfAbsent(section, () => '');
      }
    }

    system.updatedAt = now;
    systems[index] = system;
    await save();
    notifyListeners();
  }

  Future<RpgSystem?> duplicateSystem(String id) async {
    final index = systems.indexWhere((s) => s.id == id);
    if (index < 0) return null;

    final source = systems[index];
    final baseName = '${source.name} - Cópia';
    var copyName = baseName;
    var counter = 2;
    while (systems.any((s) => s.name.toLowerCase() == copyName.toLowerCase())) {
      copyName = '$baseName ($counter)';
      counter++;
    }

    final copy = source.copyWith(id: _uuid.v4(), name: copyName)..updatedAt = _nowIso();

    systems.add(copy);
    await save();
    notifyListeners();
    return copy;
  }

  Future<bool> deleteSystem(String id) async {
    if (id == 'generic') return false;
    if (characters.any((c) => c.systemId == id)) return false;
    if (systems.any((s) => s.id == id)) _recordDeletion('system', id);
    systems.removeWhere((s) => s.id == id);
    await save();
    notifyListeners();
    return true;
  }

  Future<void> addCampaign(Campaign campaign) async {
    campaign.updatedAt = _nowIso();
    campaigns.add(campaign);
    await save();
    notifyListeners();
  }

  Future<void> updateCampaign(Campaign campaign) async {
    final index = campaigns.indexWhere((c) => c.id == campaign.id);
    if (index >= 0) {
      campaign.updatedAt = _nowIso();
      campaigns[index] = campaign;
      await save();
      notifyListeners();
    }
  }

  Future<void> deleteCampaign(String id) async {
    if (campaigns.any((c) => c.id == id)) _recordDeletion('campaign', id);
    campaigns.removeWhere((c) => c.id == id);
    await save();
    notifyListeners();
  }

  Map<String, dynamic> rollAdvanced({
    required int sides,
    int count = 1,
    int modifier = 0,
    String mode = 'normal',
    String? label,
  }) {
    final random = Random();
    final rolls = <int>[];
    var total = modifier;

    if ((mode == 'advantage' || mode == 'disadvantage') && count == 1) {
      final first = random.nextInt(sides) + 1;
      final second = random.nextInt(sides) + 1;
      rolls.add(first);
      rolls.add(second);
      total += mode == 'advantage'
          ? (first > second ? first : second)
          : (first < second ? first : second);
    } else {
      for (var i = 0; i < count; i++) {
        final value = random.nextInt(sides) + 1;
        rolls.add(value);
        total += value;
      }
    }

    final entry = <String, dynamic>{
      'expression': '${count}d$sides${modifier == 0 ? '' : modifier > 0 ? ' + $modifier' : ' - ${modifier.abs()}'}',
      'sides': sides,
      'count': count,
      'modifier': modifier,
      'mode': mode,
      'rolls': rolls,
      'result': total,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
    };
    // 1.3.95: o histórico de dados saiu do app; a rolagem (da perícia) só
    // devolve o resultado.
    return entry;
  }

  int roll(int sides, {int count = 1, int modifier = 0}) {
    return rollAdvanced(sides: sides, count: count, modifier: modifier)['result'] as int;
  }

  Future<void> setTheme(String id) async {
    themeId = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_id', id);
    notifyListeners();
  }

  Future<void> setLargeText(bool value) async {
    largeText = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('large_text', value);
    notifyListeners();
  }

  Future<void> setCompactMode(bool value) async {
    compactMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('compact_mode', value);
    notifyListeners();
  }

  /// Guarda o resultado da verificação real de admin (1.3.91).
  Future<void> setLastKnownAppAdmin(bool value) async {
    if (lastKnownAppAdmin == value) return;
    lastKnownAppAdmin = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('last_known_app_admin', value);
  }

  Future<void> setReduceAnimations(bool value) async {
    reduceAnimations = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('reduce_animations', value);
    notifyListeners();
  }

  Future<void> setMasterToolsEnabled(bool value) async {
    masterToolsEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('master_tools_enabled', value);
    notifyListeners();
  }

  List<String> get dataIntegrityIssues {
    final issues = <String>[];
    final systemIds = systems.map((s) => s.id).toSet();
    final characterIds = characters.map((c) => c.id).toSet();

    if (!systemIds.contains('generic')) {
      issues.add('Sistema Padrão ausente.');
    }

    final orphanCharacters = characters
        .where((c) => !systemIds.contains(c.systemId))
        .length;
    if (orphanCharacters > 0) {
      issues.add('$orphanCharacters ficha(s) apontam para sistemas inexistentes.');
    }

    var invalidCampaignLinks = 0;
    var invalidHiddenLinks = 0;
    var invalidRounds = 0;
    for (final campaign in campaigns) {
      invalidCampaignLinks += campaign.characterIds
          .where((id) => !characterIds.contains(id))
          .length;
      invalidHiddenLinks += campaign.hiddenCharacterIds
          .where((id) => !campaign.characterIds.contains(id))
          .length;
      if (campaign.sessionRound < 1) invalidRounds++;
    }
    if (invalidCampaignLinks > 0) {
      issues.add('$invalidCampaignLinks vínculo(s) de campanha apontam para fichas inexistentes.');
    }
    if (invalidHiddenLinks > 0) {
      issues.add('$invalidHiddenLinks ficha(s) oculta(s) não pertencem mais à campanha.');
    }
    if (invalidRounds > 0) {
      issues.add('$invalidRounds campanha(s) possuem rodada inválida.');
    }
    return issues;
  }

  Future<int> repairDataIntegrity() async {
    var repairs = 0;

    if (!systems.any((s) => s.id == 'generic')) {
      systems.insert(0, _builtInSystems().first);
      repairs++;
    }

    final systemIds = systems.map((s) => s.id).toSet();
    final now = _nowIso();
    for (final character in characters) {
      if (!systemIds.contains(character.systemId)) {
        character.systemId = 'generic';
        character.updatedAt = now;
        repairs++;
      }
    }

    final characterIds = characters.map((c) => c.id).toSet();
    for (final campaign in campaigns) {
      final beforeCharacters = campaign.characterIds.length;
      campaign.characterIds = campaign.characterIds
          .where(characterIds.contains)
          .toSet()
          .toList();
      repairs += beforeCharacters - campaign.characterIds.length;

      final beforeHidden = campaign.hiddenCharacterIds.length;
      campaign.hiddenCharacterIds = campaign.hiddenCharacterIds
          .where(campaign.characterIds.contains)
          .toSet()
          .toList();
      repairs += beforeHidden - campaign.hiddenCharacterIds.length;

      var roundFixed = false;
      if (campaign.sessionRound < 1) {
        campaign.sessionRound = 1;
        roundFixed = true;
        repairs++;
      }
      if (roundFixed || campaign.characterIds.length != beforeCharacters || campaign.hiddenCharacterIds.length != beforeHidden) {
        campaign.updatedAt = now;
      }
    }

    if (repairs > 0) {
      await save();
      notifyListeners();
    }
    return repairs;
  }

  /// Apaga os dados SÓ deste aparelho. Não pode apagar o backup da nuvem:
  /// 1. cancela a sincronização automática pendente;
  /// 2. desliga a sincronização automática (e salva a preferência);
  /// 3. apaga os dados locais;
  /// 4. não marca o apagar como alteração local nova (lastLocalChangeUtc
  ///    nulo), para uma sincronização futura trazer a nuvem de volta;
  /// 5. salva sem disparar sincronização.
  Future<void> clearAll() async {
    _autoSyncDebounce?.cancel();
    _autoSyncDebounce = null;
    final prefs = await SharedPreferences.getInstance();
    autoSync = false;
    await prefs.setBool('auto_sync', false);
    characters.clear();
    systems = [_builtInSystems().first];
    campaigns.clear();
    // Uma sincronização em andamento não aplica a nuvem por cima do apagar.
    _localRevision++;
    lastLocalChangeUtc = null;
    await prefs.remove('last_local_change_utc');
    // Até a nuvem voltar (ou a pessoa confirmar um envio), nada substitui o
    // backup da nuvem.
    cloudRestorePending = true;
    await prefs.setBool('cloud_restore_pending', true);
    await save(markLocalChange: false);
    notifyListeners();
  }
}