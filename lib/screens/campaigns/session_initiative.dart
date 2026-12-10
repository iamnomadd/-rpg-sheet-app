part of 'campaigns_screen.dart';

// Iniciativa e combate das ferramentas da sessão: rodadas, rolagem, turnos e participantes.
// Movido de session_tools_screen.dart na 1.3.108, sem mudança de comportamento.
extension _SessionInitiative on SessionToolsScreen {
  Future<void> _syncCombat(Campaign campaign) => _syncCombatState(campaign);

  Future<void> _changeRound(
      BuildContext context, Campaign campaign, int delta) async {
    campaign.sessionRound = (campaign.sessionRound + delta).clamp(1, 9999);
    campaign.addSessionLog(
        'Rodada alterada manualmente para ${campaign.sessionRound}.');
    await context.read<AppState>().updateCampaign(campaign);
    await _syncCombat(campaign);
  }

  Future<void> _resetRound(BuildContext context, Campaign campaign) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Reiniciar rodada?'),
        content:
            const Text('A rodada voltará para 1. A iniciativa será mantida.'),
        actions: abyssDialogActions([
          OutlinedButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reiniciar')),
        ]),
      ),
    );
    if (ok == true && context.mounted) {
      campaign.sessionRound = 1;
      campaign.currentTurnIndex = 0;
      for (final e in campaign.initiative) {
        e['done'] = false;
      }
      campaign.addSessionLog('Rodadas reiniciadas.');
      await context.read<AppState>().updateCampaign(campaign);
      await _syncCombat(campaign);
    }
  }

  Future<void> _rollInitiative(BuildContext context, Campaign campaign) async {
    final state = context.read<AppState>();
    final options = <Map<String, String>>[];
    for (final id in campaign.characterIds) {
      final found = state.characters.where((c) => c.id == id);
      if (found.isNotEmpty) {
        options.add({'id': id, 'name': found.first.name, 'type': 'player'});
      }
    }
    for (final linked in campaign.linkedCharacters) {
      final snapshot = linked['snapshot'];
      if (snapshot is Map) {
        final id = '${snapshot['id'] ?? linked['character_id'] ?? ''}';
        final name = '${snapshot['name'] ?? 'Jogador'}';
        if (!options.any((e) => e['id'] == id)) {
          options.add({'id': id, 'name': name, 'type': 'player'});
        }
      }
    }
    for (final npc in campaign.npcSheets) {
      final raw = npc['sheet'];
      final name = raw is Map
          ? '${raw['name'] ?? npc['name'] ?? 'NPC'}'
          : '${npc['name'] ?? 'NPC'}';
      options.add({'id': 'npc:${npc['id']}', 'name': name, 'type': 'npc'});
    }
    for (var i = 0; i < campaign.npcs.length; i++) {
      options
          .add({'id': 'legacyNpc:$i', 'name': campaign.npcs[i], 'type': 'npc'});
    }
    if (options.isEmpty) {
      showGrimorioNotice(context, 'Adicione jogadores ou NPCs antes de iniciar o combate.', kind: GrimorioNoticeKind.warning);
      return;
    }

    final selected = <String, bool>{for (final o in options) o['id']!: true};
    final controllers = <String, TextEditingController>{
      for (final o in options) o['id']!: TextEditingController()
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Rolar iniciativa'),
                contentPadding: kKeyboardFormDialogPadding,
                content: KeyboardFormContent(child: SizedBox(
                  width: double.maxFinite,
                  child: ListView(
                    shrinkWrap: true,
                    children: options
                        .map((o) => Row(children: [
                              Checkbox(
                                  value: selected[o['id']] == true,
                                  onChanged: (v) => setDialogState(
                                      () => selected[o['id']!] = v == true)),
                              Expanded(child: Text(o['name']!)),
                              SizedBox(
                                  width: 82,
                                  child: TextField(
                                    controller: controllers[o['id']],
                                    enabled: selected[o['id']] == true,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                        labelText: 'Inic.'),
                                  )),
                            ]))
                        .toList(),
                  ),
                )),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: const Text('Iniciar')),
                ]),
              )),
    );
    if (ok != true || !context.mounted) return;
    final entries = <Map<String, dynamic>>[];
    for (final o in options.where((o) => selected[o['id']] == true)) {
      final value = int.tryParse(controllers[o['id']]!.text.trim());
      if (value == null) continue;
      entries.add({
        'id': o['id'],
        'name': o['name'],
        'type': o['type'],
        'value': value,
        'done': false
      });
    }
    for (final c in controllers.values) {
      c.dispose();
    }
    if (entries.isEmpty) return;
    entries.sort((a, b) {
      final byValue = (b['value'] as int).compareTo(a['value'] as int);
      if (byValue != 0) return byValue;
      return '${a['name']}'
          .toLowerCase()
          .compareTo('${b['name']}'.toLowerCase());
    });
    campaign.initiative = entries;
    campaign.sessionRound = 1;
    campaign.currentTurnIndex = 0;
    campaign.combatActive = true;
    campaign.addSessionLog('Combate iniciado.');
    await context.read<AppState>().updateCampaign(campaign);
    await _syncCombat(campaign);
  }

  Future<void> _finishTurn(BuildContext context, Campaign campaign,
      List<Map<String, dynamic>> participants, int index) async {
    if (!campaign.combatActive || participants.isEmpty) return;
    final current = campaign.currentTurnIndex.clamp(0, participants.length - 1);
    if (index != current) return;
    participants[index]['done'] = true;
    final finishedName = '${participants[index]['name'] ?? 'Participante'}';
    campaign.addSessionLog(
        'Rodada ${campaign.sessionRound}: $finishedName concluiu o turno.');
    final original = campaign.initiative.firstWhere(
        (e) =>
            e['id'] == participants[index]['id'] &&
            e['value'] == participants[index]['value'],
        orElse: () => participants[index]);
    original['done'] = true;

    if (index >= participants.length - 1) {
      campaign.sessionRound += 1;
      campaign.addSessionLog('Rodada ${campaign.sessionRound} iniciada.');
      campaign.currentTurnIndex = 0;
      for (final e in campaign.initiative) {
        e['done'] = false;
      }
    } else {
      campaign.currentTurnIndex = index + 1;
    }
    await context.read<AppState>().updateCampaign(campaign);
    await _syncCombat(campaign);
  }

  Future<void> _endCombat(BuildContext context, Campaign campaign) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Encerrar combate?'),
        content: const Text(
            'A iniciativa e o estado de turno serão encerrados. Fichas, recursos e condições serão mantidos.'),
        actions: abyssDialogActions([
          OutlinedButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          DangerButton(
              onPressed: () => Navigator.pop(context, true),
              label: 'Encerrar',
              icon: const Icon(Icons.stop_circle_outlined)),
        ]),
      ),
    );
    if (ok != true || !context.mounted) return;
    campaign.combatActive = false;
    campaign.currentTurnIndex = 0;
    for (final e in campaign.initiative) {
      e['done'] = false;
    }
    campaign
        .addSessionLog('Combate encerrado na rodada ${campaign.sessionRound}.');
    await context.read<AppState>().updateCampaign(campaign);
    await _syncCombat(campaign);
  }

  Future<void> _editInitiativeValue(BuildContext context, Campaign campaign,
      Map<String, dynamic> entry) async {
    final controller = TextEditingController(text: '${entry['value'] ?? 0}');
    final value = await showDialog<int>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              actionsOverflowDirection: VerticalDirection.up,
              title: Text('Iniciativa • ${entry['name'] ?? 'Participante'}'),
              contentPadding: kKeyboardFormDialogPadding,
              content: KeyboardFormContent(child: TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Iniciativa'))),
              actions: abyssDialogActions([
                OutlinedButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () => Navigator.pop(
                        dialogContext, int.tryParse(controller.text.trim())),
                    child: const Text('Salvar')),
              ]),
            ));
    controller.dispose();
    if (value == null || !context.mounted) return;
    final currentId = campaign.combatActive && campaign.initiative.isNotEmpty
        ? ([...campaign.initiative]..sort((a, b) => ((b['value'] ?? 0) as int)
                .compareTo((a['value'] ?? 0) as int)))[
            campaign.currentTurnIndex
                .clamp(0, campaign.initiative.length - 1)]['id']
        : null;
    entry['value'] = value;
    campaign.initiative.sort((a, b) {
      final byValue =
          ((b['value'] ?? 0) as int).compareTo((a['value'] ?? 0) as int);
      if (byValue != 0) return byValue;
      return '${a['name'] ?? ''}'
          .toLowerCase()
          .compareTo('${b['name'] ?? ''}'.toLowerCase());
    });
    if (currentId != null) {
      final ix = campaign.initiative.indexWhere((e) => e['id'] == currentId);
      if (ix >= 0) campaign.currentTurnIndex = ix;
    }
    campaign
        .addSessionLog('Iniciativa de ${entry['name']} alterada para $value.');
    await context.read<AppState>().updateCampaign(campaign);
    await _syncCombat(campaign);
  }

  Future<void> _addInitiativeParticipant(
      BuildContext context, Campaign campaign) async {
    final state = context.read<AppState>();
    final options = <Map<String, String>>[];
    for (final id in campaign.characterIds) {
      final found = state.characters.where((c) => c.id == id);
      if (found.isNotEmpty && !campaign.initiative.any((e) => e['id'] == id)) {
        options.add({'id': id, 'name': found.first.name, 'type': 'player'});
      }
    }
    for (final linked in campaign.linkedCharacters) {
      final snapshot = linked['snapshot'];
      if (snapshot is Map) {
        final id = '${snapshot['id'] ?? linked['character_id'] ?? ''}';
        if (id.isNotEmpty && !campaign.initiative.any((e) => e['id'] == id)) {
          options.add({
            'id': id,
            'name': '${snapshot['name'] ?? 'Jogador'}',
            'type': 'player'
          });
        }
      }
    }
    for (final npc in campaign.npcSheets) {
      final id = 'npc:${npc['id']}';
      final raw = npc['sheet'];
      final name = raw is Map
          ? '${raw['name'] ?? npc['name'] ?? 'NPC'}'
          : '${npc['name'] ?? 'NPC'}';
      if (!campaign.initiative.any((e) => e['id'] == id)) {
        options.add({'id': id, 'name': name, 'type': 'npc'});
      }
    }
    for (var i = 0; i < campaign.npcs.length; i++) {
      final id = 'legacyNpc:$i';
      if (!campaign.initiative.any((e) => e['id'] == id)) {
        options.add({'id': id, 'name': campaign.npcs[i], 'type': 'npc'});
      }
    }
    options.add({
      'id': 'manual:${DateTime.now().microsecondsSinceEpoch}',
      'name': 'Outro',
      'type': 'manual'
    });
    String? chosen;
    final initiative = TextEditingController();
    final manualName = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
                  actionsOverflowDirection: VerticalDirection.up,
                  title: const Text('Adicionar participante'),
                  contentPadding: kKeyboardFormDialogPadding,
                  content: KeyboardFormContent(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    DropdownButtonFormField<String>(style: abyssFieldValueStyle(context), 
                      value: chosen,
                      hint: const Text('Participante'),
                      items: options
                          .map((o) => DropdownMenuItem(
                              value: o['id'], child: Text(o['name']!)))
                          .toList(),
                      onChanged: (v) => setDialogState(() => chosen = v),
                    ),
                    if (chosen != null && chosen!.startsWith('manual:'))
                      TextField(
                          controller: manualName,
                          decoration: const InputDecoration(labelText: 'Nome')),
                    TextField(
                        controller: initiative,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Iniciativa')),
                  ])),
                  actions: abyssDialogActions([
                    OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Cancelar')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text('Adicionar')),
                  ]),
                )));
    if (ok != true || chosen == null || !context.mounted) return;
    final value = int.tryParse(initiative.text.trim());
    final selected = options.firstWhere((o) => o['id'] == chosen);
    final name = chosen!.startsWith('manual:')
        ? manualName.text.trim()
        : selected['name']!;
    initiative.dispose();
    manualName.dispose();
    if (value == null || name.isEmpty) return;
    final currentId = campaign.initiative.isEmpty
        ? null
        : ([...campaign.initiative]..sort((a, b) => ((b['value'] ?? 0) as int)
                .compareTo((a['value'] ?? 0) as int)))[
            campaign.currentTurnIndex
                .clamp(0, campaign.initiative.length - 1)]['id'];
    campaign.initiative.add({
      'id': chosen,
      'name': name,
      'type': selected['type'],
      'value': value,
      'done': false
    });
    campaign.initiative.sort((a, b) {
      final byValue =
          ((b['value'] ?? 0) as int).compareTo((a['value'] ?? 0) as int);
      if (byValue != 0) return byValue;
      return '${a['name'] ?? ''}'
          .toLowerCase()
          .compareTo('${b['name'] ?? ''}'.toLowerCase());
    });
    if (currentId != null) {
      final ix = campaign.initiative.indexWhere((e) => e['id'] == currentId);
      if (ix >= 0) campaign.currentTurnIndex = ix;
    }
    campaign.addSessionLog('$name entrou no combate com iniciativa $value.');
    await context.read<AppState>().updateCampaign(campaign);
    await _syncCombat(campaign);
  }

  Future<void> _removeInitiative(BuildContext context, Campaign campaign,
      Map<String, dynamic> entry) async {
    if (!await confirmDelete(context,
        title: 'Remover do combate?',
        message:
            '"${entry['name'] ?? 'Participante'}" será removido da iniciativa.',
        confirmLabel: 'Remover')) {
      return;
    }
    if (!context.mounted) return;
    removeInitiativeParticipant(campaign, entry['id']);
    campaign.addSessionLog(
        '${entry['name'] ?? 'Participante'} removido do combate.');
    await context.read<AppState>().updateCampaign(campaign);
    await _syncCombat(campaign);
  }
}
