part of 'campaigns_screen.dart';

// Abas Sessão e Notas do Mestre.
// Movido de master_screen.dart na 1.3.106, sem mudança de comportamento.
extension _MasterSession on _MasterScreenState {
  Widget _session(BuildContext context, Campaign c) {
    final ordered = [...c.initiative]..sort((a, b) =>
        ((b['value'] ?? 0) as int).compareTo((a['value'] ?? 0) as int));
    final ix =
        ordered.isEmpty ? 0 : c.currentTurnIndex.clamp(0, ordered.length - 1);
    final current = c.combatActive && ordered.isNotEmpty ? ordered[ix] : null;
    final done = ordered.where((e) => e['done'] == true).length;
    final currentConditions = current == null
        ? <String>[]
        : _participantConditions(context.read<AppState>(), c, current);
    return ListView(padding: const EdgeInsets.all(16), children: [
      ...spacedCards([
        Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        _sessionArt(c.combatActive),
                        const SizedBox(width: 10),
                        Expanded(
                            child: AbyssTabTitle(c.combatActive
                                ? 'Combate ativo'
                                : 'Sem combate ativo')),
                        Text('Rodada ${c.sessionRound}')
                      ]),
                      if (current != null) ...[
                        const SizedBox(height: 12),
                        Text('TURNO ATUAL',
                            style: Theme.of(context).textTheme.labelMedium),
                        const SizedBox(height: 4),
                        Text('${current['name']}',
                            style: Theme.of(context).textTheme.headlineSmall),
                        Text(
                            'Iniciativa ${current['value']} • $done/${ordered.length} concluídos'),
                        if (currentConditions.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: currentConditions
                                  .map((condition) => Chip(
                                      label: Text(condition),
                                      visualDensity: VisualDensity.compact))
                                  .toList())
                        ]
                      ],
                    ]))),
        if (ordered.isNotEmpty)
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          AbyssArtIcon(abyssSkillArt('Iniciativa'),
                              size: abyssArtTitleSize),
                          const SizedBox(width: 8),
                          const Expanded(
                              child: AbyssTabTitle('Ordem de iniciativa',
                                  compact: true)),
                        ]),
                        ...ordered.asMap().entries.map((e) {
                          final active = c.combatActive && e.key == ix;
                          final finished = e.value['done'] == true;
                          final isPlayer = e.value['type'] == 'player';
                          final isNpc = e.value['type'] == 'npc' &&
                              '${e.value['id']}'.startsWith('npc:');
                          return ListTile(
                            dense: true,
                            leading: Icon(finished
                                ? Icons.check_circle
                                : active
                                    ? Icons.play_circle_fill
                                    : Icons.radio_button_unchecked),
                            title: Text('${e.value['name']}'),
                            subtitle: Text(active
                                ? 'Jogando agora'
                                : isPlayer
                                    ? 'Toque para ver ficha rápida'
                                    : isNpc
                                        ? 'Toque para controlar a ficha'
                                        : 'NPC / participante'),
                            trailing:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              Text('${e.value['value']}'),
                              if (isPlayer || isNpc)
                                const Padding(
                                    padding: EdgeInsets.only(left: 8),
                                    child: Icon(Icons.chevron_right))
                            ]),
                            onTap: isPlayer
                                ? () => _showCombatPlayer(context, c, e.value)
                                : isNpc
                                    ? () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) => NpcSheetScreen(
                                                campaignId: c.id,
                                                npcId: '${e.value['id']}'
                                                    .substring(4))))
                                    : null,
                          );
                        }),
                      ]))),
        FilledButton.icon(
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => SessionToolsScreen(campaignId: c.id))),
            icon: const Icon(Icons.open_in_new),
            label: Text(c.combatActive
                ? 'Abrir controle da sessão'
                : 'Preparar sessão')),
      ]),
      if (c.sessionLog.isNotEmpty) ...[
        const SizedBox(height: 16),
        const AbyssTabTitle('Histórico recente', compact: true),
        ...c.sessionLog.reversed.take(5).map((e) => ListTile(
            dense: true,
            leading: const AbyssArtIcon('assets/icons/action/item_scroll.webp'),
            title: Text(e)))
      ],
    ]);
  }

  Widget _notes(BuildContext context, Campaign c) =>
      ListView(padding: const EdgeInsets.all(16), children: [
        Card(
            margin: cardSpacingMargin,
            child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                leading: const Icon(Icons.lock_outline),
                title: const Text('Notas privadas do Mestre'),
                subtitle: Text(
                    c.masterNotes.isEmpty
                        ? 'Nenhuma nota privada.'
                        : c.masterNotes,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis),
                trailing: const EditIcon(),
                onTap: () => _editNotes(context, c, true))),
        Card(
            margin: cardSpacingMargin,
            child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                leading: AbyssArtIcon(abyssSectionArt('sections')!),
                title: const Text('Notas da campanha'),
                subtitle: Text(c.notes.isEmpty ? 'Nenhuma nota.' : c.notes,
                    maxLines: 4, overflow: TextOverflow.ellipsis),
                trailing: const EditIcon(),
                onTap: () => _editNotes(context, c, false))),
      ]);
  Future<void> _editNotes(
      BuildContext context, Campaign c, bool private) async {
    final ctrl = TextEditingController(text: private ? c.masterNotes : c.notes);
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: Text(
                    private ? 'Notas privadas do Mestre' : 'Notas da campanha'),
                contentPadding: kKeyboardFormDialogPadding,
                content: KeyboardFormContent(child: TextField(controller: ctrl, minLines: 6, maxLines: 12)),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Salvar'))
                ])));
    if (ok == true && context.mounted) {
      if (private) {
        c.masterNotes = ctrl.text;
      } else {
        c.notes = ctrl.text;
      }
      await context.read<AppState>().updateCampaign(c);
    }
  }
}
