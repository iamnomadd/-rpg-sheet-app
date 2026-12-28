part of 'app_state.dart';

// Carregamento seguro: parse por item, cópias ilegíveis e aviso de carregamento
// (o load() fica em app_state.dart).
// Movido de app_state.dart na 1.3.105, sem mudança de comportamento.
mixin _AppStateLoad on _AppStateBase {
  /// Dispensa o aviso de dados que não puderam ser lidos (só nesta sessão).
  void dismissLoadWarning() {
    loadWarningDismissed = true;
    notifyListeners();
  }

  List<dynamic> _safeDecodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded : const [];
    } catch (_) {
      return const [];
    }
  }

  /// Guarda [content] (texto original) em 'LISTA_unreadable_backup' (LISTA = [list]). Nunca
  /// grava por cima de uma cópia diferente: uma cópia nova ganha um sufixo
  /// com a data. Conteúdo igual a uma cópia existente não é guardado de novo.
  /// Devolve a chave usada, ou null se a gravação falhou.
  @override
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
  /// presets oficiais do app (2.18.0: menos os que o usuário excluiu). O preset genérico antigo é atualizado para
  /// "Sistema Padrão" sem trocar seu id, preservando todas as fichas já
  /// vinculadas a "generic".
  void _ensureBuiltInSystems() {
    // 2.18.0: sistema padrão excluído pelo usuário (menos o Sistema Padrão)
    // não volta.
    final deletedSystems = {
      for (final entry in deletedItems)
        if (entry['kind'] == 'system') entry['id']?.toString(),
    };
    for (final preset in AppState._builtInSystems().reversed) {
      final index = systems.indexWhere((item) => item.id == preset.id);
      if (index < 0) {
        if (preset.id != 'generic' && deletedSystems.contains(preset.id)) continue;
        systems.insert(0, preset);
      } else if (preset.id == 'generic') {
        final current = systems[index];
        if (current.name == 'Sistema Genérico') {
          systems[index] = current.copyWith(name: 'Sistema Padrão');
        }
      }
    }
  }
}
