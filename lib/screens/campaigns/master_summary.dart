part of 'campaigns_screen.dart';

// Aba Resumo do Mestre.
// Movido de master_screen.dart na 1.3.106. 2.15.0: cena atual, objetivos e
// locais vieram do antigo Painel do Mestre (MasterToolsScreen, apagado).
extension _MasterSummary on _MasterScreenState {
  Widget _summary(BuildContext context, AppState state, Campaign c) =>
      ListView(key: const PageStorageKey('master-summary'), padding: const EdgeInsets.all(16), children: [
        _masterStatusCard(context, c),
        if (c.description.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(c.description,
                  style: Theme.of(context).textTheme.bodyMedium)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: _metricCard(context, Icons.people_outline, 'Jogadores',
                  '${c.characterIds.length + c.linkedCharacters.where((x) => x['status'] == 'approved').length}')),
          const SizedBox(width: 8),
          Expanded(
              child: _metricCard(context, Icons.person_search_outlined, 'NPCs',
                  '${c.npcSheets.length}')),
          const SizedBox(width: 8),
          Expanded(
              child: _metricCard(context, Icons.sports_martial_arts_outlined,
                  'Rodada', '${c.sessionRound}')),
        ]),
        const SizedBox(height: 8),
        Card(
            margin: cardSpacingMargin,
            child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                leading: _sessionArt(c.combatActive),
                title: Text(c.combatActive
                    ? 'Sessão em andamento'
                    : 'Sessão preparada'),
                subtitle: Text(
                    '${c.initiative.length} na iniciativa • ${c.conditions.length} condições'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  _showTab('session');
                })),
        Card(
            key: const ValueKey('summary-scene'),
            margin: cardSpacingMargin,
            child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                leading: AbyssArtIcon(abyssSectionArt('general')!),
                title: const Text('Cena atual'),
                subtitle: Text(c.masterScene.isEmpty
                    ? 'Nenhuma cena definida.'
                    : c.masterScene),
                trailing: const EditIcon(),
                onTap: () => _editScene(context, c))),
        Card(
            key: const ValueKey('summary-objectives'),
            margin: cardSpacingMargin,
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const AbyssArtIcon('assets/icons/action/item_map.webp'),
                        const SizedBox(width: 8),
                        const Expanded(
                            child: AbyssTabTitle('Objetivos do mestre',
                                compact: true)),
                        IconButton(
                            tooltip: 'Novo objetivo',
                            onPressed: () => _addObjective(context, c),
                            icon: const Icon(Icons.add))
                      ]),
                      if (c.masterObjectives.isEmpty)
                        const Padding(
                            padding: EdgeInsets.all(8),
                            child: Text('Nenhum objetivo registrado.')),
                      ...c.masterObjectives.asMap().entries.map((e) {
                        final done = e.value.startsWith('[x] ');
                        final label =
                            e.value.replaceFirst(RegExp(r'^\[(x| )\] '), '');
                        return CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: done,
                          title: Text(label),
                          onChanged: (_) =>
                              _toggleObjective(context, c, e.key, label, !done),
                          secondary: IconButton(
                              tooltip: 'Remover objetivo',
                              icon: const Icon(Icons.close),
                              onPressed: () =>
                                  _removeObjective(context, c, e.key)),
                        );
                      }),
                    ]))),
        Card(
            key: const ValueKey('summary-locations'),
            margin: cardSpacingMargin,
            child: ExpansionTile(
              leading: const AbyssArtIcon('assets/icons/action/item_map.webp'),
              title: Text('Locais (${c.locations.length})'),
              children: c.locations.isEmpty
                  ? [const ListTile(title: Text('Nenhum local cadastrado.'))]
                  : c.locations
                      .map((x) => ListTile(
                          dense: true,
                          leading: const AbyssArtIcon('assets/icons/action/item_map.webp'),
                          title: Text(x)))
                      .toList(),
            )),
      ]);

  Future<void> _editScene(BuildContext context, Campaign c) async {
    final controller = TextEditingController(text: c.masterScene);
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Cena atual'),
                contentPadding: kKeyboardFormDialogPadding,
                content: KeyboardFormContent(child: TextField(
                    textCapitalization: TextCapitalization.sentences,
                    controller: controller,
                    autofocus: true,
                    minLines: 3,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        hintText: 'Ex.: Salão do castelo durante o banquete'))),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Salvar'))
                ])));
    if (ok == true && context.mounted) {
      c.masterScene = controller.text.trim();
      await context.read<AppState>().updateCampaign(c);
    }
  }

  Future<void> _addObjective(BuildContext context, Campaign c) async {
    final controller = TextEditingController();
    final value = await showSurgeDialog<String>(
        context: context,
        builder: (_) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Novo objetivo'),
                contentPadding: kKeyboardFormDialogPadding,
                content: KeyboardFormContent(child: TextField(
                    textCapitalization: TextCapitalization.sentences,
                    controller: controller,
                    autofocus: true,
                    decoration: const InputDecoration(
                        hintText: 'Ex.: Revelar a pista do medalhão'))),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () =>
                          Navigator.pop(context, controller.text.trim()),
                      child: const Text('Adicionar'))
                ])));
    if (value != null && value.isNotEmpty && context.mounted) {
      c.masterObjectives.add('[ ] $value');
      await context.read<AppState>().updateCampaign(c);
    }
  }

  Future<void> _toggleObjective(BuildContext context, Campaign c, int index,
      String label, bool done) async {
    c.masterObjectives[index] = '${done ? '[x]' : '[ ]'} $label';
    await context.read<AppState>().updateCampaign(c);
  }

  Future<void> _removeObjective(
      BuildContext context, Campaign c, int index) async {
    c.masterObjectives.removeAt(index);
    await context.read<AppState>().updateCampaign(c);
  }

  Widget _masterStatusCard(BuildContext context, Campaign c) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withOpacity(.28)),
          color: accent.withOpacity(.07)),
      child: Row(children: [
        Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: accent.withOpacity(.16)),
            alignment: Alignment.center,
            child: AbyssArtIcon(abyssMasterArt(
                c.combatActive ? 'master_session' : 'master_campaigns'))),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AbyssTabTitle(c.combatActive ? 'Combate ativo' : 'Painel do Mestre',
              compact: true),
          const SizedBox(height: 2),
          Text(
              _syncBusy
                  ? 'Sincronizando jogadores...'
                  : _lastSync == null
                      ? 'Sincronização automática ativa'
                      : 'Sincronizado • ${TimeOfDay.fromDateTime(_lastSync!).format(context)}',
              style: Theme.of(context).textTheme.bodySmall),
        ])),
        IconButton(
            tooltip: 'Sincronizar agora',
            onPressed: _syncBusy ? null : _autoSync,
            icon: Icon(_syncBusy ? Icons.sync : Icons.cloud_done_outlined)),
      ]),
    );
  }

  Widget _metricCard(
          BuildContext context, IconData icon, String label, String value) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withOpacity(.45)),
        child: Column(children: [
          Icon(icon, size: 20),
          const SizedBox(height: 6),
          Text(value,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700)),
          Text(label,
              style: Theme.of(context).textTheme.labelSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis)
        ]),
      );
}
