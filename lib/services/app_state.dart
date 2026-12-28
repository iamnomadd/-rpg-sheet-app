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
import 'error_reporter.dart';
import 'safe_items.dart';
import 'system_renames.dart';

part 'app_state_load.dart';
part 'app_state_save.dart';
part 'app_state_sync.dart';
part 'app_state_backup.dart';
part 'app_state_prefs.dart';
part 'app_state_images.dart';

/// Espaço de referência do armazenamento do navegador (~5 MB por site).
const storageQuotaBytes = 5 * 1024 * 1024;

/// Acima disso, um personagem 2D personalizado não é salvo.
const customSpriteStorageLimitBytes = 4.5 * 1024 * 1024;

/// 2.0.0: resumo dos itens ilegíveis ao abrir, para o monitoramento de erros.
/// Só quantidade e tipo (characters/systems/campaigns), nunca conteúdo.
String loadWarningReport(LoadWarning warning) {
  final parts = <String>[
    for (final list in const ['characters', 'systems', 'campaigns'])
      if (warning.unreadableLists.contains(list))
        '$list: lista ilegível'
      else if ((warning.skipped[list] ?? 0) > 0)
        '$list: ${warning.skipped[list]} ilegíve${warning.skipped[list] == 1 ? 'l' : 'is'}',
    if (warning.errors.isNotEmpty) 'erros inesperados: ${warning.errors.length}',
    if (warning.saveBlocked.isNotEmpty) 'gravação bloqueada: ${(warning.saveBlocked.toList()..sort()).join(', ')}',
  ];
  return 'Itens ilegíveis no carregamento (${parts.join('; ')})';
}

/// Mensagem do aviso de salvamento que falhou.
const saveFailedMessage = 'Não foi possível salvar neste aparelho: o espaço está cheio. Remova personagens 2D personalizados ou exporte um backup em Dados e sincronização.';

class AppState extends _AppStateBase with _AppStateLoad, _AppStateSave, _AppStateSync, _AppStateBackup, _AppStatePrefs, _AppStateImages {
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

  /// Prefixo das chaves com as cópias dos dados que não puderam ser lidos.
  static bool isUnreadableCopyKey(String key) => RegExp(r'^(characters|systems|campaigns)_unreadable_backup').hasMatch(key);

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
        oledBackground = prefs.getBool('oled_background') ?? false;
        masterToolsEnabled = prefs.getBool('master_tools_enabled') ?? false;
        autoSync = prefs.getBool('auto_sync') ?? true;
        lastKnownAppAdmin = prefs.getBool('last_known_app_admin') ?? false;
        lastLocalChangeUtc = DateTime.tryParse(prefs.getString('last_local_change_utc') ?? '')?.toUtc();
        cloudRestorePending = prefs.getBool('cloud_restore_pending') ?? false;
        lastSyncUtc = DateTime.tryParse(prefs.getString('last_sync_utc') ?? '')?.toUtc();
        // 2.18.0: o updated_at da nuvem que esta abertura conhece.
        _knownCloudStamp = prefs.getString('cloud_backup_synced_at');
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

      // 2.18.0: as imagens do personagem 2D vêm da chave própria de cada
      // ficha (ou do campo, no formato antigo).
      final store = prefs;
      characters = await _loadList(prefs, 'characters', (json) => _parseLocalCharacter(store, json), warning);
      systems = await _loadList(prefs, 'systems', RpgSystem.fromJson, warning);
      campaigns = await _loadList(prefs, 'campaigns', Campaign.fromJson, warning);
      // 2.18.0: o texto que está salvo, para gravar só as listas que mudarem.
      for (final key in AppState._dataKeys) {
        final saved = prefs.get(key);
        if (saved is String) _writtenLists[key] = saved;
      }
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
      // 2.0.0: só quantidade e tipo (sem conteúdo).
      ErrorReporter.report('manual', loadWarningReport(warning), null);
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
  @override
  Future<void> save({bool markLocalChange = true}) async {
    // 2.8.0: os dados podem ter mudado (as fichas mudam no lugar).
    dataRevision++;
    Object? failure;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      // 2.18.0: primeiro as imagens (só as que mudaram), depois a lista.
      // Rodada 1: ficha a ficha; imagem que não cabe vai dentro da lista, que
      // é gravada mesmo assim.
      final charactersBlocked = _saveBlocked.contains('characters');
      final written = charactersBlocked ? (images: true, list: true) : await _writeCharacters(prefs);
      final imagesOk = written.images;
      final charactersOk = written.list;
      // Imagem que não coube na chave própria foi junto na lista: com a lista
      // gravada, nada se perdeu (não conta como falha).
      final results = <bool>[
        imagesOk || charactersOk,
        charactersOk,
        // 1.3.95: uma lista cuja cópia de segurança não pôde ser guardada no
        // load não é gravada (gravar apagaria os dados originais).
        for (final key in const ['systems', 'campaigns'])
          if (!_saveBlocked.contains(key)) await _writeDataKey(prefs, key),
        await _writeDataKey(prefs, 'deleted_items'),
        prefs.getString('theme_id') == themeId || await prefs.setString('theme_id', themeId),
        await _setBoolIfChanged(prefs, 'large_text', largeText),
        await _setBoolIfChanged(prefs, 'compact_mode', compactMode),
        await _setBoolIfChanged(prefs, 'reduce_animations', reduceAnimations),
        await _setBoolIfChanged(prefs, 'oled_background', oledBackground),
        await _setBoolIfChanged(prefs, 'master_tools_enabled', masterToolsEnabled),
        await _setBoolIfChanged(prefs, 'auto_sync', autoSync),
      ];
      if (results.contains(false)) failure = 'O armazenamento recusou a gravação.';
      // A lista nova já não tem as fichas que saíram: as imagens delas saem.
      if (!charactersBlocked && charactersOk) await _removeOrphanImages(prefs);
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
    if (failed) {
      debugPrint('Salvar falhou: $failure');
      // 2.0.0: mensagem genérica (só o tipo do erro, sem conteúdo).
      ErrorReporter.report('manual', 'Falha ao salvar neste aparelho (${failure is String ? 'gravação recusada' : failure.runtimeType})', null);
    }
    if (failed != lastSaveFailed || failed) {
      lastSaveFailed = failed;
      lastSaveError = failed ? failure.toString() : null;
      notifyListeners();
    }
    if (!_applyingCloud && markLocalChange && autoSync && loaded) _scheduleAutoSync();
  }

  /// 2.18.0: grava a lista [key] só se ela mudou desde a última gravação.
  @override
  Future<bool> _writeDataKey(SharedPreferences prefs, String key) async {
    final value = _dataKeyValue(key);
    if (_writtenLists[key] == value && prefs.get(key) == value) return true;
    final ok = await _setString(prefs, key, value);
    if (ok) {
      _writtenLists[key] = value;
    } else {
      _writtenLists.remove(key);
    }
    return ok;
  }

  static Future<bool> _setBoolIfChanged(SharedPreferences prefs, String key, bool value) async =>
      prefs.getBool(key) == value || await prefs.setBool(key, value);

  /// 2.18.0: espera da sincronização automática depois de um salvamento.
  static const autoSyncIdle = Duration(seconds: 4);
  static const autoSyncMaxWait = Duration(seconds: 20);

  /// 2.18.0: resumo dos dados que estavam na nuvem na última sincronização.
  static const syncedDigestKey = 'cloud_backup_synced_digest';

  static const localChangesKeptStatus = 'Alterações locais preservadas';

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

  /// Data de agora para marcar itens alterados pelo usuário.
  static String _nowIso() => DateTime.now().toUtc().toIso8601String();

  /// Quantas fichas e campanhas há num backup da nuvem.
  static ({int characters, int campaigns}) backupCounts(Map<String, dynamic>? payload) {
    int count(Object? value) => value is List ? value.length : 0;
    return (characters: count(payload?['characters']), campaigns: count(payload?['campaigns']));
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

  /// O backup tem pelo menos uma ficha ou campanha.
  static bool backupHasData(Map<String, dynamic>? payload) {
    final counts = backupCounts(payload);
    return counts.characters > 0 || counts.campaigns > 0;
  }

  static bool _isCloudConflict(AppMessageException e) => e is CloudConflictException;

  /// Ids dos sistemas que já vêm com o app.
  static final Set<String> _builtInSystemIds = _builtInSystems().map((s) => s.id).toSet();

  static bool _sameData(Map<String, dynamic> a, Map<String, dynamic> b) => jsonEncode(backupDataView(a)) == jsonEncode(backupDataView(b));

  /// "Nada enviado: N itens da nuvem não puderam ser lidos. Veja em
  /// Sincronização." (1.3.96)
  static String unreadableStatus(int count) => count == 1
      ? 'Nada enviado: 1 item da nuvem não pôde ser lido. Veja em Sincronização.'
      : 'Nada enviado: $count itens da nuvem não puderam ser lidos. Veja em Sincronização.';

  static Future<void> _deleteSharedInCloud(String characterId, String shareCode) async {
    if (!CloudService.configured) return;
    final session = await CloudService.loadSession();
    if (session == null) return;
    try { await CloudService.deleteLinkRequestsByShareCode(session, shareCode); } catch (_) {}
    await CloudService.deleteSharedCharacter(session, characterId);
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
    _autoSyncMaxTimer?.cancel();
    _autoSyncMaxTimer = null;
    final prefs = await SharedPreferences.getInstance();
    autoSync = false;
    await prefs.setBool('auto_sync', false);
    characters.clear();
    systems = [_builtInSystems().first];
    campaigns.clear();
    // 2.18.0: as imagens dos personagens 2D (chaves próprias) também.
    await _removeAllImages(prefs);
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

/// Campos do [AppState] (1.3.105: separados para os mixins dos arquivos
/// `part` usarem; nomes, tipos e valores iniciais iguais).
abstract class _AppStateBase extends ChangeNotifier {
  final _uuid = const Uuid();
  List<Character> characters = [];
  List<RpgSystem> systems = [];
  List<Campaign> campaigns = [];
  bool loaded = false;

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

  /// 2.8.0: "Fundo OLED" (só neste aparelho): fundo, barra e trilhas em
  /// preto absoluto, sem gradiente nem fumaça.
  bool oledBackground = false;

  /// 2.8.0 — sobe a cada gravação dos dados (fichas, sistemas e campanhas
  /// mudam no lugar): quem observa só a própria ficha com `select` usa isto
  /// para saber que ela pode ter mudado.
  int dataRevision = 0;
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

  /// 2.18.0: texto de cada lista na última gravação (só grava o que mudou).
  final Map<String, String> _writtenLists = {};

  /// 2.18.0: imagens de cada ficha na chave própria (lidas ou gravadas nesta
  /// sessão).
  final Map<String, Map<String, String>> _writtenImages = {};

  /// Rodada 1: fichas cujas imagens estão dentro da lista salva (formato
  /// antigo, ainda não migradas, ou que não couberam na chave própria).
  final Set<String> _inlineImages = {};

  /// Rodada 1: imagens que não couberam na chave própria nesta abertura (não
  /// tenta de novo a cada gravação; tenta se mudarem).
  final Map<String, Map<String, String>> _failedImages = {};

  /// 2.18.0: fichas com a chave de imagens ilegível (abrem com o personagem
  /// do tema; a chave fica como está).
  final Set<String> _unreadableImages = {};

  /// 2.18.0: pedido de sincronização feito durante outra (roda no fim).
  bool _syncAgain = false;

  /// 2.18.0: publishExistingShareCodes já rodou nesta abertura do app.
  bool _publishedExistingShareCodes = false;
  bool _lastSyncSucceeded = false;

  /// 2.18.0: updated_at da nuvem que esta instância leu ou enviou (outra aba
  /// que sincronizou depois muda o guardado, e aí vale o caminho completo).
  String? _knownCloudStamp;
  Timer? _autoSyncMaxTimer;
  int _localRevision = 0;

  /// Limpeza na nuvem ao apagar uma ficha compartilhada (vínculos com o
  /// Mestre e a ficha publicada). Substituível só em testes.
  @visibleForTesting
  Future<void> Function(String characterId, String shareCode) deleteSharedCleanup = AppState._deleteSharedInCloud;

  /// Substitui o envio da ficha compartilhada nos testes.
  @visibleForTesting
  Future<void> Function(Map<String, dynamic> snapshot, String shareCode)? sharedCharacterPublisherOverride;

  late final CharacterPublishQueue _publishQueue = CharacterPublishQueue(publish: _publishShared);

  // Métodos usados de um arquivo `part` em outro (implementados nos mixins).
  Future<void> save({bool markLocalChange});
  Future<bool> _setString(SharedPreferences prefs, String key, String value);
  void _recordDeletion(String kind, String id);
  Future<void> _publishShared(String characterId);
  Future<String?> _keepUnreadableCopy(SharedPreferences prefs, String list, String content);
  Future<String> syncNow({bool silent, bool automatic});
  Future<int> replaceFromBackup(Map<String, dynamic> data);
  Map<String, dynamic> _keepCloudImagesOfUnreadable(Map<String, dynamic> local, Map<String, dynamic>? cloud);
  Future<void> _restoreUnreadableImagesFromCloud(Map<String, dynamic>? cloud);
  Future<bool> _writeDataKey(SharedPreferences prefs, String key);
}
