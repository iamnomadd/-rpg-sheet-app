part of 'campaigns_screen.dart';

class MasterScreen extends StatefulWidget {
  const MasterScreen({super.key});
  @override
  State<MasterScreen> createState() => _MasterScreenState();
}

class _MasterScreenState extends State<MasterScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String? _campaignId;
  Timer? _syncTimer;
  bool _syncBusy = false;
  DateTime? _lastSync;
  int _syncFailures = 0;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
    _scheduleAutoSync(const Duration(seconds: 1));
  }

  void _scheduleAutoSync(Duration delay) {
    _syncTimer?.cancel();
    _syncTimer = Timer(delay, () {
      if (mounted) _autoSync();
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _autoSync() async {
    if (!mounted || _syncBusy || _campaignId == null) return;
    final state = context.read<AppState>();
    final found = state.campaigns.where((c) => c.id == _campaignId);
    if (found.isEmpty) return;
    _syncBusy = true;
    try {
      final synced =
          await _refreshRemotePlayers(context, found.first, quiet: true);
      if (synced) {
        _syncFailures = 0;
        if (mounted) setState(() => _lastSync = DateTime.now());
      } else {
        _syncFailures++;
      }
    } finally {
      _syncBusy = false;
      if (mounted) {
        final delay = _syncFailures == 0
            ? const Duration(seconds: 4)
            : Duration(
                seconds: (4 * (1 << _syncFailures.clamp(0, 2))).clamp(8, 20));
        _scheduleAutoSync(delay);
      }
    }
  }

  Future<void> _createCampaign(BuildContext context) async {
    final name = TextEditingController();
    final description = TextEditingController();
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
              actionsOverflowDirection: VerticalDirection.up,
              title: const Text('Nova campanha'),
              contentPadding: kKeyboardFormDialogPadding,
              content: KeyboardFormContent(child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: name,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    decoration:
                        const InputDecoration(labelText: 'Nome da campanha')),
                const SizedBox(height: 10),
                TextField(
                    controller: description,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(labelText: 'Descrição')),
              ])),
              actions: abyssDialogActions([
                OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Criar'))
              ]),
            ));
    if (ok != true || name.text.trim().isEmpty || !context.mounted) return;
    final campaign = Campaign(
        id: const Uuid().v4(),
        name: name.text.trim(),
        description: description.text.trim());
    await context.read<AppState>().addCampaign(campaign);
    if (mounted) setState(() => _campaignId = campaign.id);
  }

  Future<void> _selectCampaign(
      BuildContext context, List<Campaign> campaigns) async {
    final selected = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (_) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: AbyssArtIcon(abyssMasterArt('master_campaigns'),
                      size: abyssArtTitleSize),
                  title: const Text('Campanhas',
                      style: TextStyle(fontWeight: FontWeight.w700))),
              ...campaigns.map((c) => ListTile(
                  leading: Icon(c.id == _campaignId
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off),
                  title: Text(c.name),
                  subtitle: c.description.isEmpty
                      ? null
                      : Text(c.description,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.pop(context, c.id))),
              const Divider(height: 1),
              ListTile(
                  leading: const Icon(Icons.add),
                  title: const Text('Criar nova campanha'),
                  onTap: () => Navigator.pop(context, '__new__')),
            ])));
    if (!mounted || selected == null) return;
    if (selected == '__new__') return _createCampaign(context);
    setState(() => _campaignId = selected);
  }

  @override
  Widget build(BuildContext context) {
    // 2.9.0: observa só os dados do app (ver app_state_select.dart).
    final state = context.watchAppData();
    if (state.campaigns.isEmpty) {
      return Scaffold(
          appBar: AppBar(title: const Text('Mestre')),
          body: Center(
              child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    AbyssArtIcon(abyssMasterArt('master_campaigns'),
                        size: _emptyStateArtSize),
                    const SizedBox(height: 16),
                    Text('Crie sua primeira campanha',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    const Text(
                        'Cada campanha mantém jogadores, NPCs, sessão e notas separadamente.',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                        onPressed: () => _createCampaign(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Criar campanha')),
                  ]))));
    }
    final id = state.campaigns.any((c) => c.id == _campaignId)
        ? _campaignId!
        : state.campaigns.first.id;
    _campaignId = id;
    final c = state.campaigns.firstWhere((x) => x.id == id);
    return Scaffold(
      appBar: AppBar(title: const Text('Mestre'), actions: [
        IconButton(
            tooltip: 'Nova campanha',
            onPressed: () => _createCampaign(context),
            icon: const Icon(Icons.add))
      ]),
      body: CenteredContent(child: Column(children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _selectCampaign(context, state.campaigns),
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Row(children: [
                      const AbyssArtIcon('assets/icons/action/item_book.webp'),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(c.name,
                                style: Theme.of(context).textTheme.titleLarge),
                            Text('Trocar campanha',
                                style: Theme.of(context).textTheme.bodySmall)
                          ])),
                      const Icon(Icons.keyboard_arrow_down),
                    ])))),
        TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            // 1.3.86: ilustrações nas abas (regras das abas da ficha).
            tabs: [
              for (final (i, (label, path, id, icon)) in <(String, String, String, IconData)>[
                ('Resumo', abyssMasterArt('master_campaigns'), 'master_campaigns', Icons.dashboard_outlined),
                ('Jogadores', abyssMasterArt('master_players'), 'master_players', Icons.people_outline),
                ('NPCs', abyssMasterArt('master_npcs'), 'master_npcs', Icons.person_search_outlined),
                ('Sessão', abyssMasterArt('master_session'), 'master_session', Icons.sports_martial_arts_outlined),
                ('Notas', abyssSectionArt('sections')!, 'section_sections', Icons.notes_outlined),
              ].indexed)
                Tab(
                    icon: AbyssTabBarArt(
                        controller: _tabs,
                        index: i,
                        path: path,
                        id: id,
                        fallbackIcon: icon),
                    text: label),
            ]),
        const Divider(height: 1),
        Expanded(
            child: TabBarView(controller: _tabs, children: [
          _summary(context, state, c),
          _players(context, state, c),
          _npcs(context, c),
          _session(context, c),
          _notes(context, c)
        ])),
      ])),
    );
  }

  Widget _players(BuildContext context, AppState state, Campaign c) =>
      LazyListView(padding: const EdgeInsets.all(16), children: [
        Card(
            child: ListTile(
                leading: AbyssArtIcon(abyssMasterArt('master_players')),
                title: const Text('Vincular ficha por código'),
                subtitle: const Text(
                    'Solicite acesso seguro à ficha de outro jogador.'),
                trailing: Wrap(children: [
                  IconButton(
                      tooltip: 'Atualizar vínculos',
                      onPressed: () => _refreshRemotePlayers(context, c),
                      icon: const Icon(Icons.sync)),
                  const Icon(Icons.chevron_right)
                ]),
                onTap: () => _linkByCode(context, c))),
        if (c.linkedCharacters.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Row(children: [
            Expanded(child: AbyssTabTitle('Vínculos remotos', compact: true)),
          ]),
          LazyItems(c.linkedCharacters, (_, x) {
            final snap = Map<String, dynamic>.from(x['snapshot'] as Map? ?? {});
            final resources =
                Map<String, dynamic>.from(snap['resourceValues'] as Map? ?? {});
            final max = Map<String, dynamic>.from(
                snap['resourceMaxValues'] as Map? ?? {});
            final conditions = (snap['conditions'] as List? ?? [])
                .map((e) => e.toString())
                .toList();
            return Card(
                margin: cardSpacingMargin,
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 2),
                      leading: CircleAvatar(
                          child: Icon(x['status'] == 'approved'
                              ? Icons.person
                              : Icons.hourglass_top)),
                      title: Text(snap['name']?.toString() ?? 'Ficha vinculada',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(x['status'] == 'approved'
                                ? 'Ficha sincronizada'
                                : 'Aguardando aprovação'),
                            if (resources.isNotEmpty)
                              Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                      resources.entries
                                          .map((e) =>
                                              '${e.key} ${e.value}/${max[e.key] ?? e.value}')
                                          .take(3)
                                          .join('  •  '),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis)),
                          ]),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(x['status'] == 'approved'
                                      ? Icons.cloud_done_outlined
                                      : Icons.cloud_queue_outlined),
                                  if (conditions.isNotEmpty)
                                    Text('${conditions.length} status',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall)
                                ])),
                        PopupMenuButton<String>(
                            itemBuilder: (_) => const [
                                  PopupMenuItem(
                                      value: 'unlink',
                                      child: Text('Desvincular'))
                                ],
                            onSelected: (v) {
                              if (v == 'unlink') _unlinkRemote(context, c, x);
                            }),
                      ]),
                      onTap: x['status'] == 'approved'
                          ? () => _editRemoteCharacter(context, c, x)
                          : null,
                    )));
          })
        ],
        Row(children: [
          const Expanded(
              child: AbyssTabTitle('Jogadores locais', compact: true)),
          IconButton(
              tooltip: 'Selecionar fichas locais',
              onPressed: () => _pickLocalPlayers(context, state, c),
              icon: const Icon(Icons.person_add_alt_1))
        ]),
        if (c.characterIds.isEmpty)
          const Card(
              child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Nenhum jogador vinculado a esta campanha.'))),
        LazyItems(c.characterIds, (_, id) {
          final found = state.characters.where((x) => x.id == id);
          if (found.isEmpty) return const SizedBox.shrink();
          final ch = found.first;
          return Card(
              margin: cardSpacingMargin,
              child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  leading: AbyssArtIcon(abyssMasterArt('master_players')),
                  title: Text(ch.name),
                  subtitle: Text(ch.resourceValues.entries
                      .map((e) =>
                          '${e.key}: ${e.value}/${ch.resourceMaxValues[e.key] ?? e.value}')
                      .take(3)
                      .join(' • ')),
                  trailing: ch.conditions.isEmpty
                      ? null
                      : Text('${ch.conditions.length} status')));
        }),
      ]);

  Widget _npcs(BuildContext context, Campaign c) {
    final total = c.npcSheets.length + c.npcs.length;
    return LazyListView(padding: const EdgeInsets.all(16), children: [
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
      if (total == 0)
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
                if (v == 'open') {
                  await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => NpcSheetScreen(
                              campaignId: c.id, npcId: '${npc['id']}')));
                }
                if (v == 'duplicate') {
                  await _duplicateNpc(context, c, npc);
                }
                if (v == 'delete') {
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
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) =>
                      NpcSheetScreen(campaignId: c.id, npcId: '${npc['id']}'))),
        ));
      }, spaced: true),
      if (c.npcs.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text('NPCs antigos', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        LazyItems(c.npcs.asMap().entries, (_, e) => Card(
            child: ListTile(
                leading: AbyssArtIcon(abyssMasterArt('master_npcs')),
                title: Text(e.value),
                subtitle: const Text('Formato simples antigo'),
                trailing: PopupMenuButton<String>(
                    itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'convert',
                              child: Text('Converter em ficha')),
                          PopupMenuItem(value: 'delete', child: Text('Excluir'))
                        ],
                    onSelected: (v) async {
                      if (v == 'convert') {
                        await _convertLegacyNpc(context, c, e.key, e.value);
                      }
                      if (v == 'delete') {
                        if (!await confirmDelete(context,
                            title: 'Excluir NPC?',
                            message:
                                '"${e.value}" será removido da campanha.')) {
                          return;
                        }
                        if (!context.mounted) return;
                        c.npcs.removeAt(e.key);
                        await context.read<AppState>().updateCampaign(c);
                      }
                    }))), spaced: true),
      ],
    ]);
  }

  Future<void> _showCombatPlayer(BuildContext context, Campaign c,
      Map<String, dynamic> participant) async {
    final state = context.read<AppState>();
    Map<String, dynamic>? snap;
    final local =
        state.characters.where((ch) => ch.id == '${participant['id']}');
    if (local.isNotEmpty) snap = local.first.toJson();
    if (snap == null) {
      for (final link in c.linkedCharacters) {
        final raw = link['snapshot'];
        if (raw is Map && '${raw['id']}' == '${participant['id']}') {
          snap = Map<String, dynamic>.from(raw);
          break;
        }
      }
    }
    if (snap == null) {
      if (context.mounted) {
        showGrimorioNotice(context, 'Ficha vinculada ainda não foi sincronizada.', kind: GrimorioNoticeKind.warning);
      }
      return;
    }
    final resources =
        Map<String, dynamic>.from(snap['resourceValues'] as Map? ?? {});
    final max =
        Map<String, dynamic>.from(snap['resourceMaxValues'] as Map? ?? {});
    final conditions =
        (snap['conditions'] as List? ?? []).map((e) => e.toString()).toList();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
                child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.person_outline),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text('${snap!['name'] ?? participant['name']}',
                              style:
                                  Theme.of(sheetContext).textTheme.titleLarge))
                    ]),
                    const SizedBox(height: 16),
                    const AbyssTabTitle('Recursos', compact: true),
                    if (resources.isEmpty)
                      const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('Nenhum recurso registrado.')),
                    ...resources.entries.map((r) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: abyssResourceArt(r.key) == null
                            ? null
                            : AbyssArtIcon(abyssResourceArt(r.key)!),
                        title: Text(r.key),
                        trailing: Text('${r.value}/${max[r.key] ?? r.value}'))),
                    const SizedBox(height: 8),
                    Row(children: [
                      AbyssArtIcon(abyssMasterArt('master_conditions'),
                          size: abyssArtTitleSize),
                      const SizedBox(width: 8),
                      const Expanded(
                          child: AbyssTabTitle('Condições', compact: true)),
                    ]),
                    if (conditions.isEmpty)
                      const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('Nenhuma condição ativa.')),
                    if (conditions.isNotEmpty)
                      Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: conditions
                              .map((x) => Chip(
                                  avatar: conditionArtFor(x) == null
                                      ? null
                                      : ConditionIcon(x),
                                  label: Text(x)))
                              .toList()),
                  ]),
            )));
  }
}
