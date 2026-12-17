part of 'campaigns_screen.dart';

class MasterScreen extends StatefulWidget {
  const MasterScreen({super.key});
  @override
  State<MasterScreen> createState() => _MasterScreenState();
}

class _MasterScreenState extends State<MasterScreen>
    with TickerProviderStateMixin {
  /// Abas do celular e do tablet (as 5; ver master_layout.dart).
  late final TabController _tabs;
  /// 2.16.0: abas do painel direito no desktop e do terceiro painel no
  /// desktop largo.
  late final TabController _deskTabs;
  late final TabController _wideTabs;
  /// 2.16.0: aba aberta (id), guardada entre as faixas, e o número de
  /// painéis do último build.
  String _tabId = 'summary';
  int? _panes;
  bool _syncingTabs = false;
  /// 2.16.0: jogador mostrado na HUD, por campanha.
  final _hudIndex = <String, int>{};
  String? _campaignId;
  Timer? _syncTimer;
  bool _syncBusy = false;
  DateTime? _lastSync;
  int _syncFailures = 0;

  @override
  void initState() {
    super.initState();
    _tabs = _trackTabs(TabController(length: _masterTabIds.length, vsync: this), _masterTabIds);
    _deskTabs = _trackTabs(TabController(length: _deskTabIds.length, vsync: this), _deskTabIds);
    _wideTabs = _trackTabs(TabController(length: _wideTabIds.length, vsync: this), _wideTabIds);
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
    _deskTabs.dispose();
    _wideTabs.dispose();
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
    // 2.16.0: 1 painel (celular e tablet), 2 (desktop) ou 3 (desktop largo).
    final width = MediaQuery.sizeOf(context).width;
    final panes = masterPaneCount(width);
    _syncTabsFor(panes);
    final header = _campaignHeader(context, state, c);
    return Scaffold(
      appBar: AppBar(title: const Text('Mestre'), actions: [
        IconButton(
            tooltip: 'Nova campanha',
            onPressed: () => _createCampaign(context),
            icon: const Icon(Icons.add))
      ]),
      body: panes == 1
          ? CenteredContent(child: Column(children: [
              header,
              _tabBar(_tabs, _masterTabIds),
              const Divider(height: 1),
              Expanded(child: _tabView(context, state, c, _tabs, _masterTabIds, hudPageSize: playerHudPageSize(width))),
            ]))
          : _panesLayout(context, state, c, header, panes),
    );
  }
}
