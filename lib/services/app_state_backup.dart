part of 'app_state.dart';

// Restauração de backups (arquivo e nuvem) e integridade dos dados.
// Movido de app_state.dart na 1.3.105, sem mudança de comportamento.
mixin _AppStateBackup on _AppStateBase {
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
  @override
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
      systems.insert(0, AppState._builtInSystems().first);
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
    final now = AppState._nowIso();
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
        systems.insert(0, AppState._builtInSystems().first);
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
      systems.insert(0, AppState._builtInSystems().first);
      repairs++;
    }

    final systemIds = systems.map((s) => s.id).toSet();
    final now = AppState._nowIso();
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
}
