part of 'app_state.dart';

// Alterações de fichas, sistemas e campanhas, uso do armazenamento e publicação
// das fichas compartilhadas (o save() fica em app_state.dart).
// Movido de app_state.dart na 1.3.105, sem mudança de comportamento.
mixin _AppStateSave on _AppStateBase {
  @override
  Future<bool> _setString(SharedPreferences prefs, String key, String value) {
    final override = writeStringOverride;
    return override != null ? override(key, value) : prefs.setString(key, value);
  }

  String _dataKeyValue(String key) => switch (key) {
        // 2.18.0: sem as imagens (ficam na chave própria de cada ficha).
        'characters' => jsonEncode(characters.map(_localCharacterJson).toList()),
        'systems' => jsonEncode(systems.map((e) => e.toJson()).toList()),
        'campaigns' => jsonEncode(campaigns.map((e) => e.toJson()).toList()),
        _ => jsonEncode(deletedItems),
      };

  /// Tamanho que o armazenamento teria com os dados que estão na memória
  /// agora (antes de salvar), para recusar mudanças que não cabem.
  Future<int> projectedStorageUsage() async {
    final prefs = await SharedPreferences.getInstance();
    // 2.18.0: as chaves de imagens das fichas na memória vêm da memória; as
    // outras (de fichas que não abriram) ficam como estão.
    final imageKeys = {for (final c in characters) characterImagesKey(c.id): c};
    var total = 0;
    for (final key in prefs.getKeys()) {
      if (AppState._dataKeys.contains(key) || AppState._legacyDiceKeys.contains(key)) continue;
      final owner = imageKeys[key];
      if (owner != null && !_unreadableImages.contains(owner.id)) continue;
      total += AppState._entrySize(key, prefs.get(key));
    }
    for (final key in AppState._dataKeys) {
      total += AppState._entrySize(key, _dataKeyValue(key));
    }
    for (final MapEntry(:key, value: c) in imageKeys.entries) {
      if (c.customSpriteImages.isEmpty) continue;
      total += AppState._entrySize(key, jsonEncode(c.customSpriteImages));
    }
    return total;
  }

  /// Registra a exclusão feita pelo usuário (vale também para outros
  /// aparelhos, via sincronização).
  @override
  void _recordDeletion(String kind, String id) {
    deletedItems.removeWhere((e) => e['kind'] == kind && e['id'] == id);
    deletedItems.add({'kind': kind, 'id': id, 'deletedAt': AppState._nowIso()});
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
      updatedAt: AppState._nowIso(),
    );
    characters.add(character);
    await save();
    notifyListeners();
    return character;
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
    character.updatedAt = AppState._nowIso();
    characters.add(character);
    await save();
    notifyListeners();
  }

  /// Republica as fichas compartilhadas. 2.18.0: no máximo uma vez por
  /// abertura do app e com o limite de tamanho da ficha compartilhada
  /// ([sharedSnapshotFor]).
  Future<void> publishExistingShareCodes() async {
    if (_publishedExistingShareCodes) return;
    if (!CloudService.configured && sharedCharacterPublisherOverride == null) return;
    _publishedExistingShareCodes = true;
    try {
      final override = sharedCharacterPublisherOverride;
      final session = override == null ? await CloudService.ensureSession() : null;
      for (final character in characters) {
        if (character.shareCode.isEmpty) continue;
        final snapshot = sharedSnapshotFor(character.toJson());
        if (override != null) {
          await override(snapshot, character.shareCode);
        } else {
          await CloudService.publishCharacter(session!, snapshot, character.shareCode);
        }
      }
    } catch (_) {}
  }

  Future<void> updateCharacter(Character character) async {
    final index = characters.indexWhere((c) => c.id == character.id);
    if (index >= 0) {
      character.updatedAt = AppState._nowIso();
      characters[index] = character;
    }
    // 2.18.0: a tela muda na hora; a gravação segue sem segurar a tela (o
    // aviso de falha ao salvar continua vindo do save).
    final saving = save();
    notifyListeners();
    await saving;
    // Ficha que não existe mais localmente (apagada) não é republicada. O envio
    // é agrupado: toques seguidos geram uma publicação do estado mais recente.
    if (index >= 0 && character.shareCode.isNotEmpty && (CloudService.configured || sharedCharacterPublisherOverride != null)) {
      _publishQueue.schedule(character.id);
    }
  }

  /// Envia na hora as publicações pendentes das fichas compartilhadas (o app
  /// foi para segundo plano ou ficou oculto).
  Future<void> flushSharedCharacterPublications() => _publishQueue.flush();

  @override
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
    system.updatedAt = AppState._nowIso();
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

    final now = AppState._nowIso();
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

    final copy = source.copyWith(id: _uuid.v4(), name: copyName)..updatedAt = AppState._nowIso();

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
    campaign.updatedAt = AppState._nowIso();
    campaigns.add(campaign);
    await save();
    notifyListeners();
  }

  Future<void> updateCampaign(Campaign campaign) async {
    final index = campaigns.indexWhere((c) => c.id == campaign.id);
    if (index >= 0) {
      campaign.updatedAt = AppState._nowIso();
      campaigns[index] = campaign;
      // 2.18.0: a tela muda na hora; a gravação segue sem segurar a tela.
      final saving = save();
      notifyListeners();
      await saving;
    }
  }

  Future<void> deleteCampaign(String id) async {
    if (campaigns.any((c) => c.id == id)) _recordDeletion('campaign', id);
    campaigns.removeWhere((c) => c.id == id);
    await save();
    notifyListeners();
  }
}
