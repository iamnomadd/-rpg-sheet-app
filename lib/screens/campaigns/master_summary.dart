part of 'campaigns_screen.dart';

// Aba Resumo do Mestre.
// Movido de master_screen.dart na 1.3.106, sem mudança de comportamento.
extension _MasterSummary on _MasterScreenState {
  Widget _summary(BuildContext context, AppState state, Campaign c) =>
      ListView(padding: const EdgeInsets.all(16), children: [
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
                  '${c.npcs.length + c.npcSheets.length}')),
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
                  _tabs.animateTo(3);
                })),
        Card(
            margin: cardSpacingMargin,
            child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                leading: AbyssArtIcon(abyssSectionArt('general')!),
                title: const Text('Cena atual'),
                subtitle: Text(c.masterScene.isEmpty
                    ? 'Nenhuma cena definida.'
                    : c.masterScene),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => MasterToolsScreen(campaignId: c.id))))),
      ]);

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
