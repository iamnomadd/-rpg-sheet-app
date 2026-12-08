import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/character.dart';
import '../../models/rpg_system.dart';
import '../../services/app_state.dart';
import '../../services/cloud_service.dart';
import '../../services/error_reporter.dart';
import 'skill_tree_screen.dart';
import 'player_turn_banner.dart';
import '../../services/rpg_file_service.dart';
import '../../app/abyss_resource_art.dart';
import '../../app/abyss_tab_art.dart';
import '../../app/abyss_skill_art.dart';
import '../../app/abyss_theme.dart';
import '../../app/wide_layout.dart';
import '../../app/theme.dart';
import '../../app/condition_presets.dart';
import '../../services/skill_tree_templates.dart';
import '../../services/skill_tree_rules.dart';
import '../../utils/resource_math.dart';
import '../../utils/action_art.dart';
import '../../utils/weapon_ammo.dart';
import 'character_sprites.dart';
import 'character_painted_breath.dart';
import 'resource_delta.dart';
import 'character_share_image.dart';
import 'resource_quick_adjust.dart';
import '../../widgets/confirm_delete_dialog.dart';
import 'skill_roll.dart';
import 'custom_sprite.dart';
import 'custom_sprite_sheet.dart';
import '../campaigns/initiative_tools.dart';
import '../../widgets/attribute_dice.dart';
import '../../widgets/tap_page_target.dart';
import '../../widgets/card_spacing.dart';
import '../../widgets/dispose_on_removed.dart';
import '../../widgets/text_growth.dart';
import '../../widgets/page_ticker_mode.dart';
import '../../widgets/detail_panel.dart';
import '../../widgets/grimorio_notice.dart';

part 'character_status_tab.dart';
part 'character_em_cena.dart';
part 'character_skills_sections_tab.dart';
part 'character_2d.dart';
part 'character_actions_tab.dart';
part 'character_item_details.dart';
part 'character_items_tab.dart';
part 'character_screen_split.dart';
part 'character_screen_actions.dart';
part 'character_screen_body.dart';


class CharacterScreen extends StatefulWidget {
  final String characterId;

  const CharacterScreen({super.key, required this.characterId});

  @override
  State<CharacterScreen> createState() => _CharacterScreenState();
}

/// 1.3.96 — a aba se aplica a esta ficha? Perícias: o sistema ou a ficha
/// têm perícias. Árvore: a ficha tem nós, a classe tem modelo de árvore ou o
/// sistema liga alguma opção de árvore. As outras abas sempre aparecem.
bool characterTabApplies(String id, Character c, RpgSystem system) => switch (id) {
      'skills' => system.skills.isNotEmpty || c.skills.isNotEmpty,
      'skillTree' => c.skillTree.isNotEmpty ||
          SkillTreeTemplates.templateKeyForClass(c.className) != null ||
          system.treeBranches ||
          system.treeRanks ||
          system.treeExclusive ||
          // 1.3.101: a ligação com habilidades vale sempre; treeAbilityLink
          // não conta mais.
          system.treeAttributeRequirement,
      _ => true,
    };

/// Preferências do modo dividido da ficha (1.3.103): só deste aparelho, fora
/// da ficha (não sincronizam nem vão no .rpg).
const kSheetSplitModeKey = 'sheet_split_mode';
const kSheetSplitRatioKey = 'sheet_split_ratio';
const kSheetSplitLeftTabKey = 'sheet_split_left_tab';
const double kSheetSplitDefaultRatio = 0.42;
const double kSheetSplitMinRatio = 0.30;
const double kSheetSplitMaxRatio = 0.60;

/// Proporção da coluna esquerda dentro dos limites (inválida volta ao padrão).
double clampSheetSplitRatio(double ratio) =>
    ratio.isFinite ? ratio.clamp(kSheetSplitMinRatio, kSheetSplitMaxRatio).toDouble() : kSheetSplitDefaultRatio;

class _CharacterScreenState extends _CharacterScreenStateBase with _CharacterScreenSplit, _CharacterScreenActions, _CharacterScreenTabLabel {
  @override
  void initState() {
    super.initState();
    _tabController = PageController(initialPage: tab);
    _tabIndex.addListener(_onTabChanged);
    _outerScroll.addListener(_onOuterScroll);
    _leftScroll.addListener(_onLeftScroll);
    _screenBeforeSheet = ErrorReporter.currentScreen;
    _loadSplitPrefs();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<AppState>();
      state.publishExistingShareCodes();
      // 1.3.101: correção dos nós já desbloqueados sem habilidade ligada.
      final c = _findCharacter(state);
      if (c != null && syncUnlockedTreeAbilities(c)) state.updateCharacter(c);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _tabIndex.dispose();
    _tabBarController.dispose();
    _outerScroll.dispose();
    _leftScroll.dispose();
    _showTitle.dispose();
    _resourceDeltas.dispose();
    // Ao fechar a ficha, a tela volta a ser a aba principal de antes.
    ErrorReporter.currentScreen = _screenBeforeSheet;
    super.dispose();
  }

  @override
  Character? _findCharacter(AppState state) {
    for (final c in state.characters) {
      if (c.id == widget.characterId) return c;
    }
    return null;
  }

  @override
  RpgSystem? _findSystem(AppState state, Character character) {
    for (final system in state.systems) {
      if (system.id == character.systemId) return system;
    }
    return state.systems.isNotEmpty ? state.systems.first : null;
  }

  /// O nome na AppBar só quando o cabeçalho saiu da tela (1.3.97).
  void _onOuterScroll() {
    if (_splitActive || !_outerScroll.hasClients) return;
    _updateShowTitle(_outerScroll.offset);
  }

  /// No modo dividido, o cabeçalho fica no painel esquerdo (1.3.103).
  void _onLeftScroll() {
    if (!_splitActive || !_leftScroll.hasClients) return;
    _updateShowTitle(_leftScroll.offset);
  }

  void _updateShowTitle(double offset) {
    final height = _headerKey.currentContext?.size?.height;
    final hidden = height != null && height > 0 && offset >= height - 1;
    if (hidden != _showTitle.value) _showTitle.value = hidden;
  }

  /// 2.0.1: a aba atual mudou (só o que depende dela escuta [_tabIndex]).
  void _onTabChanged() {
    final index = tab;
    if (index >= 0 && index < _visibleOrder.length) ErrorReporter.currentScreen = 'ficha/${_visibleOrder[index]}';
  }

  /// Rola a barra até a aba atual (uma vez por troca).
  void _followCurrentTab() {
    if (_followedTab == tab || tab < 0 || tab >= _visibleOrder.length) return;
    _followedTab = tab;
    _revealTab(_visibleOrder[tab], _reduceMotion);
  }

  /// Marca a aba [index] das visíveis (índice e id).
  void _selectTab(int index) {
    tab = index;
    if (index >= 0 && index < _visibleOrder.length) _tabId = _visibleOrder[index];
  }

  /// As abas visíveis mudaram (1.3.96): a aba aberta continua a mesma (ou,
  /// escondida, abre a primeira visível). O PageView é recriado com um
  /// controlador novo já na página certa; o antigo é liberado depois do
  /// quadro, e um toque em andamento é esquecido.
  void _applyVisibleOrder(List<String> order) {
    if (listEquals(order, _visibleOrder)) return;
    final firstBuild = _visibleOrder.isEmpty;
    _visibleOrder = order;
    var index = _tabId == null ? tab : order.indexOf(_tabId!);
    if (index < 0 || index >= order.length) index = 0;
    _selectTab(index);
    if (firstBuild) {
      if (index != _tabController.initialPage) {
        final old = _tabController;
        _tabController = PageController(initialPage: index);
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
      return;
    }
    _tapTarget.cancel();
    final old = _tabController;
    _tabController = PageController(initialPage: index);
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    _followedTab = null;
  }

  /// Toque numa aba: marca o destino na hora e anima até ele. Com "reduzir
  /// movimento", pula direto (como antes).
  Future<void> _goToTab(int index, bool reduceMotion) async {
    _userPickedTab = true;
    final previousTab = tab;
    // 2.0.1: sem setState na tela inteira (a barra escuta [_tabIndex]); a
    // barra rola até a aba junto com o toque.
    _selectTab(index);
    _followCurrentTab();
    if (reduceMotion) {
      _tapTarget.cancel();
      _tabController.jumpToPage(index);
      return;
    }
    // Tocar noutra aba durante a animação: o destino passa a ser a nova.
    final distance = (index - previousTab).abs();
    final last = await _tapTarget.animate(
      _tabController,
      index,
      duration: Duration(milliseconds: (380 + (distance - 1).clamp(0, 3) * 40).toInt()),
    );
    // Só o último toque sincroniza (um toque mais novo ou o arrasto assumiram).
    if (!mounted || !last) return;
    _syncTabWithPage();
  }

  /// Deixa a aba marcada igual à página realmente atual.
  void _syncTabWithPage() {
    if (!mounted || !_tabController.hasClients) return;
    final page = _tabController.page?.round();
    if (page != null && page != tab) {
      _selectTab(page);
      _followCurrentTab();
    }
  }

  /// Rola a barra de abas para a aba [id] ficar visível e o mais centralizada
  /// possível (nas pontas, só até o limite). Só a barra rola: a rolagem
  /// vertical da ficha não muda. Com "reduzir movimento", pula direto.
  void _revealTab(String id, bool reduceMotion) {
    final tabContext = _tabKeys[id]?.currentContext;
    if (tabContext == null || !_tabBarController.hasClients) return;
    final box = tabContext.findRenderObject();
    if (box == null || !box.attached) return;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) return;
    final position = _tabBarController.position;
    final target = viewport.getOffsetToReveal(box, 0.5).offset.clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
    if ((target - position.pixels).abs() < 0.5) return;
    if (reduceMotion) {
      _tabBarController.jumpTo(target);
    } else {
      _tabBarController.animateTo(target, duration: const Duration(milliseconds: 250), curve: Curves.easeOutCubic);
    }
  }

  static const _defaultTabOrder = ['general', 'attributesResources', 'abilities', 'skills', 'inventory', 'skillTree', 'sections'];

  List<String> _normalizedTabOrder(Character c) {
    final order = <String>[];
    for (final id in c.sheetTabOrder) {
      if (_defaultTabOrder.contains(id) && !order.contains(id)) order.add(id);
    }
    for (final id in _defaultTabOrder) {
      if (!order.contains(id)) order.add(id);
    }
    return order;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final c = _findCharacter(state);
    if (c == null) return const Scaffold(body: Center(child: Text('Ficha não encontrada.')));
    final system = _findSystem(state, c);
    if (system == null) return const Scaffold(body: Center(child: Text('Sistema não encontrado.')));
    final reduceMotion = state.reduceAnimations || MediaQuery.maybeOf(context)?.disableAnimations == true;
    _reduceMotion = reduceMotion;

    // Garante que fichas antigas recebam os campos do sistema atual.
    for (final attribute in system.attributes) { c.attributes.putIfAbsent(attribute, () => system.initialAttributeValue); }
    for (final resource in system.resources) {
      c.resourceValues.putIfAbsent(resource, () => 0);
      c.resourceMaxValues.putIfAbsent(resource, () => 0);
    }
    for (final section in system.sections) { c.sectionNotes.putIfAbsent(section, () => ''); }

    // 1.3.103: pela largura disponível. Até kContentMaxWidth nada muda; acima
    // disso o conteúdo fica centralizado; a partir de kWideBreakpoint a ficha
    // pode dividir a tela em duas colunas.
    return LayoutBuilder(builder: (context, constraints) {
    final width = constraints.maxWidth;
    final wide = isWideWidth(width);
    // 1.3.96: só as abas que se aplicam (a ordem salva não muda).
    final visible = _normalizedTabOrder(c).where((id) => characterTabApplies(id, c, system)).toList();
    _lastVisible = visible;
    _lastWide = wide;
    final split = wide && _splitMode && visible.length >= 2;
    if (split != _splitActive) {
      // A rolagem que esconde o cabeçalho mudou de lugar: o título volta a
      // seguir o cabeçalho depois do quadro.
      _splitActive = split;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _showTitle.value = false;
        if (split) { _onLeftScroll(); } else { _onOuterScroll(); }
      });
    }
    final leftId = split ? _splitLeftFor(visible) : null;
    final centered = split || width > kContentMaxWidth;

    // Canal do número flutuante dos recursos (só mudanças feitas nesta tela).
    return ResourceDeltaScope(events: _resourceDeltas, child: Scaffold(
      bottomNavigationBar: PlayerTurnBanner(character: c),
      appBar: AppBar(
        // 1.3.97: com o cabeçalho visível, sem título (o nome já está nele).
        title: ValueListenableBuilder<bool>(
          valueListenable: _showTitle,
          builder: (context, show, _) => AnimatedSwitcher(
            duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
            child: show ? Text(c.name, key: const ValueKey('appbar-name')) : const SizedBox.shrink(key: ValueKey('appbar-empty')),
          ),
        ),
        actions: [
          if (wide)
            IconButton(
              key: const ValueKey('sheet-split-toggle'),
              tooltip: split ? 'Tela única' : 'Dividir tela',
              isSelected: split,
              icon: const Icon(Icons.vertical_split_outlined),
              onPressed: _toggleSplitMode,
            ),
          IconButton(
            tooltip: 'Solicitações de Mestre',
            icon: const Icon(Icons.how_to_reg_outlined),
            onPressed: () => _manageMasterRequests(context),
          ),
          PopupMenuButton<String>(
            tooltip: 'Compartilhar',
            icon: const Icon(Icons.ios_share),
            onSelected: (value) async {
              try {
                if (value == 'master') {
                  final state = context.read<AppState>();
                  if (c.shareCode.isEmpty) {
                    final raw = c.id.replaceAll('-', '').toUpperCase();
                    c.shareCode = '${raw.substring(0, 4)}-${raw.substring(4, 8)}';
                    await state.updateCharacter(c);
                  }
                  final session = await CloudService.ensureSession();
                  await CloudService.publishCharacter(session, c.toJson(), c.shareCode);
                  if (!context.mounted) return;
                  await showDialog<void>(context: context, builder: (_) => AlertDialog(actionsOverflowDirection: VerticalDirection.up, title: const Text('Código da ficha'), content: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Passe este código ao Mestre. O vínculo só será concluído após sua aprovação.'), const SizedBox(height: 16), SelectableText(c.shareCode, style: Theme.of(context).textTheme.headlineMedium)]), actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))]));
                } else if (value == 'file') {
                  await RpgFileService.exportCharacter(c, system);
                } else if (value == 'summary') {
                  await RpgFileService.shareCharacterSummary(c, system);
                } else if (value == 'image') {
                  await Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => CharacterShareImageScreen(character: c, system: system)));
                }
              } catch (e) {
                debugPrint('Compartilhar ficha falhou: $e');
                if (!context.mounted) return;
                showGrimorioNotice(context, 'Não foi possível compartilhar a ficha. Verifique a conexão.', kind: GrimorioNoticeKind.error);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'master', child: ListTile(leading: Icon(Icons.link), title: Text('Compartilhar com Mestre'), subtitle: Text('Gera o código único desta ficha.'))),
              PopupMenuItem(
                value: 'file',
                child: ListTile(
                  leading: Icon(Icons.file_upload_outlined),
                  title: Text('Compartilhar ficha .rpg'),
                  subtitle: Text('Outra pessoa pode importar e editar uma cópia.'),
                ),
              ),
              PopupMenuItem(
                value: 'summary',
                child: ListTile(
                  leading: Icon(Icons.text_snippet_outlined),
                  title: Text('Compartilhar resumo'),
                  subtitle: Text('Envia uma versão em texto para consulta.'),
                ),
              ),
              PopupMenuItem(
                value: 'image',
                child: ListTile(
                  leading: Icon(Icons.image_outlined),
                  title: Text('Compartilhar como imagem'),
                  subtitle: Text('Cartão da ficha para enviar ou salvar.'),
                ),
              ),
            ],
          ),
          IconButton(onPressed: _editBasic, icon: const Icon(Icons.edit), tooltip: 'Editar dados'),
        ],
      ),
      // 2.0.5: as notificações aparecem logo abaixo da barra de abas.
      body: GrimorioNoticeAnchor(anchorKey: _noticeAnchor, child: Builder(
        builder: (context) => _sheetBody(context, c: c, system: system, state: state, visible: visible, leftId: leftId, centered: centered, reduceMotion: reduceMotion, width: width),
      )),
    ));
    });
  }
}


/// Campos do [_CharacterScreenState] (1.3.110: separados para os mixins dos
/// arquivos `part` usarem; nomes, tipos e valores iniciais iguais).
abstract class _CharacterScreenStateBase extends State<CharacterScreen> {
  /// Aba atual (2.0.1: ValueNotifier; trocar de aba só reconstrói quem
  /// escuta, como a barra de abas).
  final _tabIndex = ValueNotifier<int>(0);
  int get tab => _tabIndex.value;
  set tab(int value) => _tabIndex.value = value;
  /// "Reduzir movimento" do último build (para rolar a barra fora do build).
  bool _reduceMotion = false;
  /// Id da aba atual (1.3.96): com abas escondidas/voltando, o índice muda
  /// mas a aba aberta continua a mesma.
  String? _tabId;
  /// Abas visíveis no último build.
  List<String> _visibleOrder = const [];
  late PageController _tabController;
  // Barra de abas acompanha a página atual (1.3.81): rola até a aba
  // selecionada quando ela MUDA (não a cada pixel do arrasto das páginas).
  final _tabBarController = ScrollController();
  final _tabKeys = <String, GlobalKey>{};
  /// 2.0.5: barra de abas (as notificações aparecem logo abaixo dela).
  final _noticeAnchor = GlobalKey(debugLabel: 'notice-anchor');
  int? _followedTab;
  // Destino de um TOQUE na aba (1.3.82): enquanto a animação passa pelas
  // páginas do meio, a marcação fica fixa no destino e a barra rola uma vez.
  /// Destino do toque na barra de abas (1.3.93: lógica compartilhada com a
  /// barra da tela inicial).
  final _tapTarget = TapPageTarget();
  final _resourceDeltas = ResourceDeltaEvents();
  /// Rolagem do NestedScrollView (cabeçalho + barra de abas), 1.3.97.
  final _outerScroll = ScrollController();
  final _headerKey = GlobalKey(debugLabel: 'sheet-header');
  final _showTitle = ValueNotifier<bool>(false);
  /// Modo dividido (1.3.103, telas a partir de [kWideBreakpoint]): rolagem do
  /// painel esquerdo e preferências do aparelho.
  final _leftScroll = ScrollController();
  bool _splitMode = true;
  double _splitRatio = kSheetSplitDefaultRatio;
  String? _splitLeftTab;
  /// O último build mostrou as duas colunas.
  bool _splitActive = false;
  /// Abas visíveis (todas, antes do painel esquerdo) e se a tela era larga no
  /// último build (2.0.0: para saber se as preferências mudam as abas da direita).
  List<String> _lastVisible = const [];
  bool _lastWide = false;
  /// A pessoa já trocou de aba (toque ou deslizar) desde que a ficha abriu.
  bool _userPickedTab = false;
  /// Tela do monitoramento de erros antes de a ficha abrir.
  String? _screenBeforeSheet;

  // Métodos usados de um arquivo `part` em outro (implementados na classe ou nos mixins).
  Character? _findCharacter(AppState state);
  RpgSystem? _findSystem(AppState state, Character character);
  String _tabLabel(String id);
}
