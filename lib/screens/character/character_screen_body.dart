part of 'character_screen.dart';

// Corpo da ficha (barra de abas, páginas e modo dividido), rótulos e páginas
// das abas. Movido de character_screen.dart na 2.0.7, sem mudança de
// comportamento.

mixin _CharacterScreenTabLabel on _CharacterScreenStateBase {
  @override
  String _tabLabel(String id) => switch (id) {
    'general' => 'Em Cena',
    'attributesResources' => 'Status',
    'abilities' => 'Habilidades',
    'actions' => 'Ações',
    'skillTree' => 'Árvore',
    'skills' => 'Perícias',
    'inventory' => 'Inventário',
    'sections' => 'Seções',
    _ => id,
  };
}

extension _CharacterScreenBody on _CharacterScreenState {
  Widget _tabPage(String id, Character c, RpgSystem system) => switch (id) {
    'general' => _GeneralTab(character: c, system: system, onSaveLayout: _saveGeneralLayout, onChangeResource: _changeResource, onEditResource: _editResource, onEditAttribute: _editAttribute),
    'attributesResources' => _AttributesResourcesTab(character: c, system: system, onEditAttribute: _editAttribute, onChangeResource: _changeResource, onEditResource: _editResource),
    'abilities' => _CharacterItemsTab(character: c, items: c.abilities, descriptions: c.abilityDescriptions, details: c.abilityDetails, title: 'Habilidades', singular: 'habilidade', hint: 'Nome da habilidade', iconRole: 'abilities', isAbility: true, system: system),
    'skillTree' => SkillTreeScreen(characterId: c.id, embedded: true, source: widget.sheetSource),
    'skills' => _SkillsTab(character: c, system: system, onToggle: _toggleSkill),
    'inventory' => _CharacterItemsTab(character: c, items: c.inventory, descriptions: c.inventoryDescriptions, details: c.inventoryDetails, title: 'Inventário', singular: 'item', hint: 'Nome do item', iconRole: 'inventory', isAbility: false, system: system),
    'sections' => _SectionsTab(character: c, system: system, onEdit: _editSection),
    _ => const SizedBox.shrink(),
  };

  /// O corpo da ficha (o `Builder` do build; 2.4.0: [wide] e [split] para
  /// as ações do cabeçalho).
  Widget _sheetBody(
    BuildContext context, {
    required Character c,
    required RpgSystem system,
    required AppState state,
    required List<String> visible,
    required String? leftId,
    required bool centered,
    required bool reduceMotion,
    required double width,
    required bool wide,
    required bool split,
  }) {
    // No modo dividido, a barra mostra as abas visíveis menos a do painel.
    final order = leftId == null ? visible : visible.where((id) => id != leftId).toList();
    _applyVisibleOrder(order);
    if (tab >= order.length) _selectTab(0);
    // 2.0.0: tela atual para o monitoramento de erros (só o id da aba).
    ErrorReporter.currentScreen = 'ficha/${order[tab]}';
    // A aba atual mudou (deslizar, tocar ou abrir): a barra acompanha
    // depois do frame.
    if (_followedTab != tab) {
      _followedTab = tab;
      final id = order[tab];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _revealTab(id, reduceMotion);
      });
    }
    // 72 com texto 1.0; com texto maior, cresce o mesmo que o rótulo.
    final tabsHeight = 72 + textGrowth(context, 'Ág', Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800));
    final tabsHeader = SliverPersistentHeader(
      pinned: true,
      delegate: _CharacterTabsHeader(
        height: tabsHeight,
        child: Material(
          key: _noticeAnchor,
          color: AbyssPalette.of(context).bar,
          child: Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant.withOpacity(.32),
              )),
            ),
            child: SizedBox(
              height: tabsHeight,
              child: _centerIf(centered, SingleChildScrollView(
                controller: _tabBarController,
                scrollDirection: Axis.horizontal,
                // 2.0.1: só a barra reconstrói ao trocar de aba.
                child: ValueListenableBuilder<int>(valueListenable: _tabIndex, builder: (context, current, _) => Row(children: order.asMap().entries.map((entry) {
                  final index = entry.key, id = entry.value, selected = current == index;
                  return InkWell(
                    key: _tabKeys.putIfAbsent(id, () => GlobalKey(debugLabel: 'tab-$id')),
                    onTap: () => _goToTab(index, reduceMotion),
                    child: AbyssTabCell(
                      selected: selected,
                      reduceMotion: reduceMotion,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                      icon: (color, selected) => themedCharacterTabIcon(state.themeId, id, size: 22, color: color, selected: selected),
                      label: _tabLabel(id),
                      labelStyle: Theme.of(context).textTheme.labelMedium,
                    ),
                  );
                }).toList())),
              )),
            ),
          ),
        ),
      ),
    );
    // O arrasto do usuário manda: se ele pegar as páginas no meio da
    // animação de um toque, a marcação volta a seguir a página.
    final pages = NotificationListener<ScrollStartNotification>(
      onNotification: (notification) => _tapTarget.handleScrollStart(notification, _syncTabWithPage),
      // 2.0.1: no arrasto, a barra rola até a aba só depois que a
      // página assenta.
      child: NotificationListener<ScrollEndNotification>(
        onNotification: (notification) {
          if (notification.depth == 0 && notification.metrics.axis == Axis.horizontal) _followCurrentTab();
          return false;
        },
        child: PageView(
        // Recriado quando as abas visíveis mudam (controlador novo).
        key: ValueKey(order.join(',')),
        controller: _tabController,
        allowImplicitScrolling: true,
        // Durante a animação de um toque, as páginas do meio não mudam a
        // aba marcada (ela já está no destino).
        // 2.0.1: sem setState na tela inteira (a barra escuta [_tabIndex]).
        onPageChanged: (index) { if (mounted && _tapTarget.acceptsPageChange) { _userPickedTab = true; _selectTab(index); } },
        // 2.0.0: páginas fora da tela com as animações pausadas.
        children: [
          for (var i = 0; i < order.length; i++)
            PageTickerMode(controller: _tabController, index: i, child: RepaintBoundary(child: _centerIf(centered, _tabPage(order[i], c, system), id: order[i]))),
        ],
      ),
      ),
    );
    final header = _Header(
      key: _headerKey,
      character: c,
      system: system,
      onEditLevel: _editLevel,
      onEdit: _editBasic,
      actions: _SheetHeaderActions(character: c, system: system, wide: wide, split: split, onToggleSplit: _toggleSplitMode, onMasterRequests: _manageMasterRequests),
    );
    // 2.5.0: barra compacta por cima do topo (character_compact_bar.dart).
    final compactBar = _SheetCompactBar(show: _showTitle, name: c.name, reduceMotion: reduceMotion);
    if (leftId == null) {
      return Stack(children: [
        NestedScrollView(
          controller: _outerScroll,
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            _PinnedTailSliver(pinExtent: sheetCompactBarHeight, child: _centerIf(centered, header)),
            tabsHeader,
          ],
          body: pages,
        ),
        compactBar,
      ]);
    }
    // Modo dividido: painel esquerdo (cabeçalho + seletor + aba
    // escolhida, tudo rola junto), divisória e a coluna direita com a
    // barra de abas e as páginas.
    const dividerWidth = _SplitDivider.width;
    final available = width - dividerWidth;
    final leftWidth = (available * _splitRatio).floorToDouble();
    return Row(
      key: const ValueKey('sheet-split'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          key: const ValueKey('sheet-split-left'),
          width: leftWidth,
          child: Stack(children: [
            NestedScrollView(
              controller: _leftScroll,
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                _PinnedTailSliver(pinExtent: sheetCompactBarHeight, child: CenteredContent(child: header)),
                SliverToBoxAdapter(child: CenteredContent(child: _splitSelector(context, visible, leftId, state.themeId))),
              ],
              body: _centerIf(true, KeyedSubtree(key: ValueKey('sheet-split-left-$leftId'), child: _tabPage(leftId, c, system)), id: leftId),
            ),
            compactBar,
          ]),
        ),
        _SplitDivider(
          key: const ValueKey('sheet-split-divider'),
          onDrag: (dx) => _setSplitRatio(_splitRatio + dx / available),
          onDragEnd: () => _setSplitRatio(_splitRatio, save: true),
          onReset: () => _setSplitRatio(kSheetSplitDefaultRatio, save: true),
        ),
        Expanded(
          child: KeyedSubtree(
            key: const ValueKey('sheet-split-right'),
            child: NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [tabsHeader],
              body: pages,
            ),
          ),
        ),
      ],
    );
  }
}
