part of 'campaigns_screen.dart';

// Aba NPCs do Mestre: lista e ações (criar, copiar, duplicar e excluir).
// 2.15.0: o NPC abre na mesma ficha dos personagens (CharacterScreen.npc) e
// só aparece aqui; o formato antigo (só o nome) é migrado ao carregar a
// campanha (Campaign.fromJson), sem a conversão manual de antes.
extension _MasterNpcs on _MasterScreenState {
  /// Abre a ficha do NPC no "modo NPC" da CharacterScreen.
  Future<void> _openNpc(BuildContext context, Campaign c, String npcId) =>
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => CharacterScreen.npc(campaignId: c.id, npcId: npcId)));

  Widget _npcs(BuildContext context, Campaign c) {
    return LazyListView(key: const PageStorageKey('master-npcs'), padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const AbyssTabTitle('NPCs e Monstros', compact: true),
          const SizedBox(height: 2),
          Text('Fichas controladas pelo Mestre',
              style: Theme.of(context).textTheme.bodySmall)
        ])),
        FilledButton.tonalIcon(
            onPressed: () => _addNpc(context, c),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar')),
      ]),
      const SizedBox(height: 12),
      if (c.npcSheets.isEmpty)
        const Card(
            child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(children: [
                  AbyssArtIcon('assets/icons/master/master_npcs.webp',
                      size: _emptyStateArtSize),
                  SizedBox(height: 10),
                  Text('Nenhum NPC ou monstro cadastrado.'),
                  SizedBox(height: 4),
                  Text('Crie uma ficha própria ou copie uma ficha existente.',
                      textAlign: TextAlign.center)
                ]))),
      LazyItems(c.npcSheets, (_, npc) {
        final raw = npc['sheet'];
        final sheet = raw is Map
            ? Character.fromJson(Map<String, dynamic>.from(raw))
            : null;
        final kind = '${npc['kind'] ?? 'NPC'}';
        final hp = sheet?.resourceValues['Vida'] ?? sheet?.hp ?? 0;
        final max = sheet?.resourceMaxValues['Vida'] ?? sheet?.maxHp ?? 0;
        return Card(
            child: ListTile(
          key: ValueKey('npc-tile-${npc['id']}'),
          leading: _npcArt(context, kind),
          title: Text(sheet?.name ?? '${npc['name'] ?? 'NPC'}'),
          subtitle: Text(
              '$kind • Vida $hp/$max${npc['source'] == 'character' ? ' • cópia de ficha' : ''}'),
          trailing: PopupMenuButton<String>(
              itemBuilder: (_) => const [
                    PopupMenuItem(value: 'open', child: Text('Abrir ficha')),
                    PopupMenuItem(value: 'duplicate', child: Text('Duplicar')),
                    PopupMenuItem(value: 'delete', child: Text('Excluir'))
                  ],
              onSelected: (v) async {
                if (v == 'open') await _openNpc(context, c, '${npc['id']}');
                if (v == 'duplicate' && context.mounted) {
                  await _duplicateNpc(context, c, npc);
                }
                if (v == 'delete' && context.mounted) {
                  final npcName = sheet?.name ?? '${npc['name'] ?? 'NPC'}';
                  if (!await confirmDelete(context,
                      title: 'Excluir NPC?',
                      message:
                          '"$npcName" e sua ficha serão removidos da campanha e da iniciativa.')) {
                    return;
                  }
                  if (!context.mounted) return;
                  c.npcSheets.remove(npc);
                  c.initiative
                      .removeWhere((e) => e['id'] == 'npc:${npc['id']}');
                  await context.read<AppState>().updateCampaign(c);
                }
              }),
          onTap: () => _openNpc(context, c, '${npc['id']}'),
        ));
      }, spaced: true),
    ]);
  }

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
    if (context.mounted) await _openNpc(context, c, id);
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
    if (context.mounted) await _openNpc(context, c, id);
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
}
