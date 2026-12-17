part of 'campaigns_screen.dart';

class MasterToolsScreen extends StatelessWidget {
  final String campaignId;
  const MasterToolsScreen({super.key, required this.campaignId});

  @override
  Widget build(BuildContext context) {
    // 2.9.0: observa só os dados do app (ver app_state_select.dart).
    final state = context.watchAppData();
    final matches = state.campaigns.where((c) => c.id == campaignId);
    if (matches.isEmpty) {
      return const Scaffold(
          body: Center(child: Text('Campanha não encontrada.')));
    }
    final c = matches.first;
    return Scaffold(
      appBar: AppBar(title: Text('Painel do Mestre • ${c.name}')),
      body: CenteredContent(child: ListView(
          padding: const EdgeInsets.all(16),
          children: spacedCards([
            Card(
                child: ListTile(
              leading: AbyssArtIcon(abyssSectionArt('general')!),
              title: const Text('Cena atual'),
              subtitle: Text(c.masterScene.isEmpty
                  ? 'Nenhuma cena definida.'
                  : c.masterScene),
              trailing: const EditIcon(),
              onTap: () => _editScene(context, c),
            )),
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const AbyssArtIcon('assets/icons/action/item_map.webp'),
                            const SizedBox(width: 8),
                            Expanded(
                                child: AbyssTabTitle('Objetivos do mestre',
                                    compact: true)),
                            IconButton(
                                onPressed: () => _addObjective(context, c),
                                icon: const Icon(Icons.add))
                          ]),
                          if (c.masterObjectives.isEmpty)
                            const Padding(
                                padding: EdgeInsets.all(8),
                                child: Text('Nenhum objetivo registrado.')),
                          ...c.masterObjectives.asMap().entries.map((e) {
                            final done = e.value.startsWith('[x] ');
                            final label = e.value
                                .replaceFirst(RegExp(r'^\[(x| )\] '), '');
                            return CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: done,
                              title: Text(label),
                              onChanged: (_) => _toggleObjective(
                                  context, c, e.key, label, !done),
                              secondary: IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () =>
                                      _removeObjective(context, c, e.key)),
                            );
                          }),
                        ]))),
            Card(
                child: ExpansionTile(
              leading: AbyssArtIcon(abyssMasterArt('master_npcs')),
              title: Text('NPCs (${c.npcs.length + c.npcSheets.length})'),
              children: (c.npcs.isEmpty && c.npcSheets.isEmpty)
                  ? [const ListTile(title: Text('Nenhum NPC cadastrado.'))]
                  : [
                      ...c.npcSheets.map((npc) {
                        final raw = npc['sheet'];
                        final name = raw is Map
                            ? '${raw['name'] ?? npc['name'] ?? 'NPC'}'
                            : '${npc['name'] ?? 'NPC'}';
                        return ListTile(
                            dense: true,
                            leading: _npcArt(
                                context, '${npc['kind'] ?? 'NPC'}'),
                            title: Text(name),
                            subtitle: Text('${npc['kind'] ?? 'NPC'}'),
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => NpcSheetScreen(
                                        campaignId: c.id,
                                        npcId: '${npc['id']}'))));
                      }),
                      ...c.npcs.map((x) => ListTile(
                          dense: true,
                          leading: AbyssArtIcon(abyssMasterArt('master_npcs')),
                          title: Text(x),
                          subtitle: const Text('Formato simples antigo'))),
                    ],
            )),
            Card(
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
            Card(
                child: ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Notas privadas'),
              subtitle: Text(
                  c.masterNotes.isEmpty
                      ? 'Nenhuma nota privada.'
                      : c.masterNotes,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis),
              trailing: const EditIcon(),
              onTap: () => _editPrivateNotes(context, c),
            )),
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const AbyssArtIcon('assets/icons/action/item_scroll.webp'),
                            const SizedBox(width: 8),
                            Expanded(
                                child: AbyssTabTitle('Registro da sessão',
                                    compact: true)),
                            IconButton(
                                onPressed: () => _addLog(context, c),
                                icon: const Icon(Icons.add))
                          ]),
                          if (c.sessionLog.isEmpty)
                            const Padding(
                                padding: EdgeInsets.all(8),
                                child:
                                    Text('Nenhum acontecimento registrado.')),
                          ...c.sessionLog.reversed.take(20).map((x) => ListTile(
                              dense: true,
                              leading: const Icon(Icons.circle, size: 9),
                              title: Text(x))),
                          if (c.sessionLog.isNotEmpty)
                            Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                    onPressed: () => _clearLog(context, c),
                                    icon:
                                        const Icon(Icons.delete_sweep_outlined),
                                    label: const Text('Limpar registro'))),
                        ]))),
          ]))),
    );
  }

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

  Future<void> _editPrivateNotes(BuildContext context, Campaign c) async {
    final controller = TextEditingController(text: c.masterNotes);
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Notas privadas'),
                contentPadding: kKeyboardFormDialogPadding,
                content: KeyboardFormContent(child: TextField(
                    textCapitalization: TextCapitalization.sentences,
                    controller: controller,
                    minLines: 7,
                    maxLines: 14,
                    decoration: const InputDecoration(
                        hintText: 'Segredos, planos, pistas e lembretes...'))),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Salvar'))
                ])));
    if (ok == true && context.mounted) {
      c.masterNotes = controller.text;
      await context.read<AppState>().updateCampaign(c);
    }
  }

  Future<void> _addLog(BuildContext context, Campaign c) async {
    final controller = TextEditingController();
    final value = await showSurgeDialog<String>(
        context: context,
        builder: (_) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Registrar acontecimento'),
                contentPadding: kKeyboardFormDialogPadding,
                content: KeyboardFormContent(child: TextField(
                    textCapitalization: TextCapitalization.sentences,
                    controller: controller,
                    autofocus: true,
                    minLines: 3,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        hintText: 'O que aconteceu na sessão?'))),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () =>
                          Navigator.pop(context, controller.text.trim()),
                      child: const Text('Registrar'))
                ])));
    if (value != null && value.isNotEmpty && context.mounted) {
      c.addSessionLog(value);
      await context.read<AppState>().updateCampaign(c);
    }
  }

  Future<void> _clearLog(BuildContext context, Campaign c) async {
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Limpar registro?'),
                content: const Text(
                    'Os acontecimentos registrados serão removidos.'),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar')),
                  DangerButton(
                      onPressed: () => Navigator.pop(context, true),
                      label: 'Limpar')
                ])));
    if (ok == true && context.mounted) {
      c.sessionLog.clear();
      await context.read<AppState>().updateCampaign(c);
    }
  }
}
