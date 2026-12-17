part of 'campaigns_screen.dart';

// 2.16.0 — layout do Mestre por faixa (faixas em wide_layout.dart):
// - celular e tablet: as 5 abas no topo, como sempre (no tablet, a HUD
//   mostra 2 jogadores por vez);
// - desktop (≥ 1100): 2 painéis — Jogadores (HUD com todos empilhados) |
//   Sessão, com Resumo, NPCs e Notas como abas ao lado dela;
// - desktop largo (≥ 1400): 3 painéis — Jogadores | Sessão | abas Resumo,
//   NPCs e Notas.
// Cada coisa aparece num painel só. A aba aberta fica guardada por id
// ([_MasterScreenState._tabId]) e volta ao trocar de faixa; o jogador da
// HUD fica em [_MasterScreenState._hudIndex].

/// Abas de cada layout, por id.
const _masterTabIds = ['summary', 'players', 'npcs', 'session', 'notes'];
const _deskTabIds = ['session', 'summary', 'npcs', 'notes'];
const _wideTabIds = ['summary', 'npcs', 'notes'];

/// Rótulo, arte, id da arte e ícone de reserva de cada aba.
(String, String, String, IconData) _masterTabSpec(String id) => switch (id) {
      'summary' => ('Resumo', abyssMasterArt('master_campaigns'), 'master_campaigns', Icons.dashboard_outlined),
      'players' => ('Jogadores', abyssMasterArt('master_players'), 'master_players', Icons.people_outline),
      'npcs' => ('NPCs', abyssMasterArt('master_npcs'), 'master_npcs', Icons.person_search_outlined),
      'session' => ('Sessão', abyssMasterArt('master_session'), 'master_session', Icons.sports_martial_arts_outlined),
      _ => ('Notas', abyssSectionArt('sections')!, 'section_sections', Icons.notes_outlined),
    };

extension _MasterLayout on _MasterScreenState {
  /// Guarda a aba escolhida pelo usuário (id), para voltar a ela em outra faixa.
  TabController _trackTabs(TabController controller, List<String> ids) {
    controller.addListener(() {
      if (!_syncingTabs) _tabId = ids[controller.index];
    });
    return controller;
  }

  /// Ao mudar o número de painéis, as abas do layout novo abrem na aba
  /// guardada (quando ela existe nele). Os controles do layout novo ainda
  /// não estão na tela, então isso não reconstrói nada no meio do build.
  void _syncTabsFor(int panes) {
    if (panes == _panes) return;
    _panes = panes;
    final (controller, ids) = switch (panes) {
      1 => (_tabs, _masterTabIds),
      2 => (_deskTabs, _deskTabIds),
      _ => (_wideTabs, _wideTabIds),
    };
    final i = ids.indexOf(_tabId);
    if (i < 0 || controller.index == i) return;
    _syncingTabs = true;
    controller.index = i;
    _syncingTabs = false;
  }

  /// Mostra a aba [id] no layout atual (no desktop largo a Sessão já está à
  /// vista).
  void _showTab(String id) {
    final (controller, ids) = switch (_panes ?? 1) {
      1 => (_tabs, _masterTabIds),
      2 => (_deskTabs, _deskTabIds),
      _ => (_wideTabs, _wideTabIds),
    };
    final i = ids.indexOf(id);
    if (i >= 0) controller.animateTo(i);
  }

  Widget _campaignHeader(BuildContext context, AppState state, Campaign c) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _selectCampaign(context, state.campaigns),
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                const AbyssArtIcon('assets/icons/action/item_book.webp'),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.name, style: Theme.of(context).textTheme.titleLarge),
                  Text('Trocar campanha', style: Theme.of(context).textTheme.bodySmall)
                ])),
                const Icon(Icons.keyboard_arrow_down),
              ]))));

  // 1.3.86: ilustrações nas abas (regras das abas da ficha).
  Widget _tabBar(TabController controller, List<String> ids) => TabBar(
      controller: controller,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      tabs: [
        for (final (i, id) in ids.indexed)
          if (_masterTabSpec(id) case (final label, final path, final artId, final icon))
            Tab(icon: AbyssTabBarArt(controller: controller, index: i, path: path, id: artId, fallbackIcon: icon), text: label),
      ]);

  Widget _tabPage(BuildContext context, AppState state, Campaign c, String id, {int hudPageSize = 1, bool hudShowAll = false}) => switch (id) {
        'summary' => _summary(context, state, c),
        'players' => _players(context, state, c, hudPageSize: hudPageSize, hudShowAll: hudShowAll),
        'npcs' => _npcs(context, c),
        'session' => _session(context, state, c),
        _ => _notes(context, c),
      };

  Widget _tabView(BuildContext context, AppState state, Campaign c, TabController controller, List<String> ids, {int hudPageSize = 1}) =>
      TabBarView(controller: controller, children: [for (final id in ids) _tabPage(context, state, c, id, hudPageSize: hudPageSize)]);

  /// Painel com abas (Sessão/Resumo/NPCs/Notas no desktop; Resumo/NPCs/Notas
  /// no desktop largo).
  Widget _tabsPane(BuildContext context, AppState state, Campaign c, TabController controller, List<String> ids) => Column(children: [
        _tabBar(controller, ids),
        const Divider(height: 1),
        Expanded(child: _tabView(context, state, c, controller, ids)),
      ]);

  Widget _panesLayout(BuildContext context, AppState state, Campaign c, Widget header, int panes) {
    final divider = VerticalDivider(width: 1, color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .4));
    return Column(children: [
      header,
      const Divider(height: 1),
      Expanded(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            key: const ValueKey('master-pane-players'),
            width: kMasterPlayersPaneWidth,
            child: _tabPage(context, state, c, 'players', hudShowAll: true),
          ),
          divider,
          if (panes >= 3) ...[
            Expanded(key: const ValueKey('master-pane-session'), child: _session(context, state, c)),
            divider,
            Expanded(key: const ValueKey('master-pane-tabs'), child: _tabsPane(context, state, c, _wideTabs, _wideTabIds)),
          ] else
            Expanded(key: const ValueKey('master-pane-tabs'), child: _tabsPane(context, state, c, _deskTabs, _deskTabIds)),
        ]),
      ),
    ]);
  }
}
