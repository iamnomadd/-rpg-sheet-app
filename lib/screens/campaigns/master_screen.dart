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
          _session(context, state, c),
          _notes(context, c)
        ])),
      ])),
    );
  }
}
