part of 'campaigns_screen.dart';

// Ações da aba NPCs do Mestre: criar, copiar, duplicar e converter NPCs.
// Movido de master_screen.dart na 1.3.106, sem mudança de comportamento.
extension _MasterNpcs on _MasterScreenState {
  Future<void> _addNpc(BuildContext context, Campaign c) async {
    final choice = await showModalBottomSheet<String>(
        context: context,
        builder: (sheet) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ListTile(
                      leading: const Icon(Icons.add_circle_outline),
                      title: const Text('Criar NPC / Monstro'),
                      subtitle:
                          const Text('Montar uma ficha controlada pelo Mestre'),
                      onTap: () => Navigator.pop(sheet, 'new')),
                  ListTile(
                      leading: const Icon(Icons.content_copy),
                      title: const Text('Usar ficha existente'),
                      subtitle: const Text(
                          'Cria uma cópia independente de uma ficha de personagem'),
                      onTap: () => Navigator.pop(sheet, 'copy')),
                ]))));
    if (choice == 'new' && context.mounted) await _createNpcSheet(context, c);
    if (choice == 'copy' && context.mounted) {
      await _copyCharacterAsNpc(context, c);
    }
  }

  Future<void> _createNpcSheet(BuildContext context, Campaign c,
      {String? initialName}) async {
    final state = context.read<AppState>();
    final name = TextEditingController(text: initialName ?? '');
    String kind = 'NPC';
    String systemId =
        state.systems.isEmpty ? 'generic' : state.systems.first.id;
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (d) => StatefulBuilder(
            builder: (context, setD) => AlertDialog(
                    actionsOverflowDirection: VerticalDirection.up,
                    title: const Text('Criar NPC / Monstro'),
                    contentPadding: kKeyboardFormDialogPadding,
                    content: KeyboardFormContent(child: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextField(
                          controller: name,
                          autofocus: true,
                          decoration: const InputDecoration(labelText: 'Nome')),
                      const SizedBox(height: 10),
                      AbyssDropdownField<String>(style: abyssFieldValueStyle(context), 
                          value: kind,
                          decoration: const InputDecoration(labelText: 'Tipo'),
                          items: const ['NPC', 'Monstro', 'Aliado', 'Chefe']
                              .map((e) =>
                                  DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setD(() => kind = v ?? kind)),
                      const SizedBox(height: 10),
                      AbyssDropdownField<String>(style: abyssFieldValueStyle(context), 
                          value: systemId,
                          decoration:
                              const InputDecoration(labelText: 'Sistema'),
                          items: state.systems
                              .map((s) => DropdownMenuItem(
                                  value: s.id, child: Text(s.name)))
                              .toList(),
                          onChanged: (v) =>
                              setD(() => systemId = v ?? systemId)),
                    ])),
                    actions: abyssDialogActions([
                      OutlinedButton(
                          onPressed: () => Navigator.pop(d, false),
                          child: const Text('Cancelar')),
                      FilledButton(
                          onPressed: () => Navigator.pop(d, true),
                          child: const Text('Criar ficha'))
                    ]))));
    if (ok != true || name.text.trim().isEmpty || !context.mounted) return;
    final matches = state.systems.where((s) => s.id == systemId);
    final system = matches.isEmpty ? null : matches.first;
    final id = const Uuid().v4();
    final resources = <String, int>{};
    final resourceMax = <String, int>{};
    for (final r in system?.resources ?? const ['Vida', 'Energia']) {
      resources[r] = r == 'Vida' || r == 'PV' ? 10 : 0;
      resourceMax[r] = r == 'Vida' || r == 'PV' ? 10 : 0;
    }
    if (resources.isEmpty) {
      resources['Vida'] = 10;
      resourceMax['Vida'] = 10;
    }
    final attrs = <String, int>{
      for (final a in system?.attributes ??
          const ['FOR', 'DES', 'CON', 'INT', 'SAB', 'CAR'])
        a: system?.initialAttributeValue ?? 10
    };
    final ch = Character(
        id: id,
        name: name.text.trim(),
        player: 'Mestre',
        systemId: systemId,
        attributes: attrs,
        resourceValues: resources,
        resourceMaxValues: resourceMax,
        skills: List<String>.from(system?.skills ?? const []));
    c.npcSheets.add({
      'id': id,
      'name': ch.name,
      'kind': kind,
      'source': 'custom',
      'sheet': ch.toJson()
    });
    await state.updateCampaign(c);
    if (context.mounted) {
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => NpcSheetScreen(campaignId: c.id, npcId: id)));
    }
  }

  Future<void> _copyCharacterAsNpc(BuildContext context, Campaign c) async {
    final state = context.read<AppState>();
    if (state.characters.isEmpty) {
      showGrimorioNotice(context, 'Nenhuma ficha criada para copiar.', kind: GrimorioNoticeKind.warning);
      return;
    }
    final chosen = await showSurgeDialog<String>(
        context: context,
        builder: (d) => SimpleDialog(
            title: const Text('Escolher ficha'),
            children: state.characters
                .map((ch) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(d, ch.id),
                    child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: AbyssArtIcon(abyssMasterArt('master_players')),
                        title: Text(ch.name),
                        subtitle: Text(
                            ch.player.isEmpty ? 'Sem jogador' : ch.player))))
                .toList()));
    if (chosen == null || !context.mounted) return;
    final original = state.characters.firstWhere((ch) => ch.id == chosen);
    String kind = 'NPC';
    final k = await showSurgeDialog<String>(
        context: context,
        builder: (d) => SimpleDialog(
            title: const Text('Tipo da cópia'),
            children: ['NPC', 'Monstro', 'Aliado', 'Chefe']
                .map((x) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(d, x), child: Text(x)))
                .toList()));
    if (k != null) kind = k;
    final id = const Uuid().v4();
    final data = Map<String, dynamic>.from(original.toJson());
    data['id'] = id;
    data['player'] = 'Mestre';
    data['shareCode'] = '';
    // A cópia para NPC não leva o personagem 2D personalizado (as imagens não se repetem dentro da campanha).
    data['customSpriteImages'] = <String, String>{};
    data['customSpriteEnabled'] = false;
    final copy = Character.fromJson(data);
    c.npcSheets.add({
      'id': id,
      'name': copy.name,
      'kind': kind,
      'source': 'character',
      'sourceCharacterId': original.id,
      'sheet': copy.toJson()
    });
    await state.updateCampaign(c);
    if (context.mounted) {
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => NpcSheetScreen(campaignId: c.id, npcId: id)));
    }
  }

  Future<void> _duplicateNpc(
      BuildContext context, Campaign c, Map<String, dynamic> npc) async {
    final id = const Uuid().v4();
    final copy = Map<String, dynamic>.from(npc);
    copy['id'] = id;
    final raw = npc['sheet'];
    if (raw is Map) {
      final data = Map<String, dynamic>.from(raw);
      data['id'] = id;
      data['name'] = '${data['name'] ?? 'NPC'} (cópia)';
      copy['name'] = data['name'];
      copy['sheet'] = data;
    }
    c.npcSheets.add(copy);
    await context.read<AppState>().updateCampaign(c);
  }

  Future<void> _convertLegacyNpc(
      BuildContext context, Campaign c, int index, String name) async {
    final state = context.read<AppState>();
    final id = const Uuid().v4();
    final ch = Character(id: id, name: name, player: 'Mestre');
    c.npcSheets.add({
      'id': id,
      'name': name,
      'kind': 'NPC',
      'source': 'legacy',
      'sheet': ch.toJson()
    });
    c.npcs.removeAt(index);
    await state.updateCampaign(c);
    if (context.mounted) {
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => NpcSheetScreen(campaignId: c.id, npcId: id)));
    }
  }
}
