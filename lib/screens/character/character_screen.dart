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

part 'character_status_tab.dart';
part 'character_em_cena.dart';
part 'character_skills_sections_tab.dart';
part 'character_2d.dart';
part 'character_actions_tab.dart';
part 'character_item_details.dart';
part 'character_items_tab.dart';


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

class _CharacterScreenState extends State<CharacterScreen> {
  int tab = 0;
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

  @override
  void initState() {
    super.initState();
    _tabController = PageController(initialPage: tab);
    _outerScroll.addListener(_onOuterScroll);
    _leftScroll.addListener(_onLeftScroll);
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
    _tabBarController.dispose();
    _outerScroll.dispose();
    _leftScroll.dispose();
    _showTitle.dispose();
    _resourceDeltas.dispose();
    super.dispose();
  }

  Character? _findCharacter(AppState state) {
    for (final c in state.characters) {
      if (c.id == widget.characterId) return c;
    }
    return null;
  }

  RpgSystem? _findSystem(AppState state, Character character) {
    for (final system in state.systems) {
      if (system.id == character.systemId) return system;
    }
    return state.systems.isNotEmpty ? state.systems.first : null;
  }

  /// Nível pelo brasão (1.3.97): grava como o editor de dados.
  Future<void> _editLevel() async {
    final state = context.read<AppState>();
    final c = _findCharacter(state);
    if (c == null) return;
    final level = await showDialog<int>(context: context, builder: (_) => _LevelDialog(initial: c.level));
    if (level == null || !mounted || level == c.level) return;
    c.level = level.clamp(1, 999);
    await state.updateCharacter(c);
    if (mounted) setState(() {});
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

  Future<void> _loadSplitPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final mode = prefs.getBool(kSheetSplitModeKey) ?? true;
      final ratio = clampSheetSplitRatio(prefs.getDouble(kSheetSplitRatioKey) ?? kSheetSplitDefaultRatio);
      final left = prefs.getString(kSheetSplitLeftTabKey);
      if (mode == _splitMode && ratio == _splitRatio && left == _splitLeftTab) return;
      setState(() {
        // Lido logo ao abrir: com outro modo, a ficha abre na primeira aba
        // como sempre (e não na que o primeiro quadro marcou).
        if (mode != _splitMode) {
          _tabId = null;
          tab = 0;
        }
        _splitMode = mode;
        _splitRatio = ratio;
        _splitLeftTab = left;
      });
    } catch (e) {
      debugPrint('Ler preferências do modo dividido falhou: $e');
    }
  }

  Future<void> _saveSplitPref(Future<bool> Function(SharedPreferences prefs) write) async {
    try {
      await write(await SharedPreferences.getInstance());
    } catch (e) {
      debugPrint('Salvar preferência do modo dividido falhou: $e');
    }
  }

  void _toggleSplitMode() {
    setState(() => _splitMode = !_splitMode);
    _saveSplitPref((p) => p.setBool(kSheetSplitModeKey, _splitMode));
  }

  void _setSplitLeftTab(String id) {
    if (id == _splitLeftTab) return;
    setState(() => _splitLeftTab = id);
    _saveSplitPref((p) => p.setString(kSheetSplitLeftTabKey, id));
  }

  void _setSplitRatio(double ratio, {bool save = false}) {
    final value = clampSheetSplitRatio(ratio);
    if (value != _splitRatio) setState(() => _splitRatio = value);
    if (save) _saveSplitPref((p) => p.setDouble(kSheetSplitRatioKey, _splitRatio));
  }

  /// Aba do painel esquerdo: a salva, se visível; senão Em Cena; senão a
  /// primeira visível.
  String _splitLeftFor(List<String> visible) {
    final saved = _splitLeftTab;
    if (saved != null && visible.contains(saved)) return saved;
    if (visible.contains('general')) return 'general';
    return visible.first;
  }

  Future<void> _editBasic() async {
    final state = context.read<AppState>();
    final c = _findCharacter(state);
    if (c == null) return;

    final name = TextEditingController(text: c.name);
    final player = TextEditingController(text: c.player);
    final originalClassName = c.className;
    final className = TextEditingController(text: c.className);
    final race = TextEditingController(text: c.race);
    final background = TextEditingController(text: c.background);
    final level = TextEditingController(text: c.level.toString());
    final movement = TextEditingController(text: c.movement == null ? '' : formatMeters(c.movement!));

    // 1.3.96: os campos são liberados só quando o diálogo sai de vez (a
    // animação de saída ainda redesenha os campos).
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => DisposeOnRemoved(
        onRemoved: () {
          name.dispose(); player.dispose(); className.dispose(); race.dispose(); background.dispose(); level.dispose(); movement.dispose();
        },
        child: AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Dados do personagem'),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(controller: name, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Nome')),
              const SizedBox(height: 10),
              TextField(controller: player, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Jogador')),
              const SizedBox(height: 10),
              TextField(controller: className, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Classe')),
              const SizedBox(height: 10),
              TextField(controller: race, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Raça')),
              const SizedBox(height: 10),
              TextField(controller: background, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Antecedente')),
              const SizedBox(height: 10),
              TextField(controller: level, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nível')),
              const SizedBox(height: 10),
              TextField(key: const ValueKey('character-movement'), controller: movement, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Deslocamento (m)')),
            ],
          ),
        ),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salvar')),
        ],
      ),
      ),
    );

    if (result == true) {
      c.name = name.text.trim().isEmpty ? c.name : name.text.trim();
      c.player = player.text.trim();
      c.className = className.text.trim();
      c.race = race.text.trim();
      c.background = background.text.trim();
      c.level = (int.tryParse(level.text) ?? c.level).clamp(1, 999);
      c.movement = parseMovementInput(movement.text, c.movement);
      final classChanged = originalClassName.trim().toLowerCase() != c.className.trim().toLowerCase();
      final hasTemplate = SkillTreeTemplates.hasTemplate(c.className);
      void generateTree() {
        // 1.3.79: o modelo grava os nós e os ramos (o custo usa os recursos do sistema).
        final systemResources = state.systems.where((s) => s.id == c.systemId).map((s) => s.resources).firstOrNull;
        final generated = SkillTreeTemplates.generate(c.className, resources: systemResources ?? c.resourceValues.keys);
        c.skillTree = generated.nodes;
        final existing = {for (final b in c.skillTreeBranches) b['id']?.toString() ?? ''};
        c.skillTreeBranches.addAll(generated.branches.where((b) => !existing.contains(b['id'])));
        // 1.3.101: o Início das 8 classes já nasce desbloqueado, com a habilidade.
        syncUnlockedTreeAbilities(c);
      }

      if (classChanged) {
        if (c.skillTree.isEmpty) {
          if (hasTemplate) generateTree();
        } else if (skillTreeIsUntouchedTemplate(c)) {
          // 1.3.90: árvore sem uso acompanha a classe, sem perguntar.
          clearSkillTree(c);
          if (hasTemplate) generateTree();
        } else if (mounted && await _confirmTreeChange(c.className, hasTemplate)) {
          // Árvore já usada: só troca/remove se o jogador confirmar.
          clearSkillTree(c);
          if (hasTemplate) generateTree();
        }
      }
      await state.updateCharacter(c);
      if (mounted) setState(() {});
    }
  }

  /// Pergunta se troca (classe com modelo) ou remove (sem modelo) a árvore já
  /// usada. Fechar o diálogo = manter a atual.
  Future<bool> _confirmTreeChange(String className, bool hasTemplate) async {
    final label = SkillTreeTemplates.templateLabelForClass(className) ?? className;
    final answer = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: Text(hasTemplate ? 'Trocar a árvore de habilidades?' : 'Remover a árvore de habilidades?'),
        content: Text(hasTemplate
            ? 'A árvore atual será substituída pela de $label. O progresso atual será perdido.'
            : '$className não tem árvore pronta. O progresso atual será perdido.'),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Manter a atual')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(hasTemplate ? 'Trocar árvore' : 'Remover árvore')),
        ],
      ),
    );
    return answer == true;
  }

  Future<void> _editResource(Character c, String name) async {
    final state = context.read<AppState>();
    final result = await showResourceQuickAdjust(
      context,
      name: name,
      current: c.resourceValues[name] ?? 0,
      max: c.resourceMaxValues[name] ?? 0,
    );
    if (result == null) return;
    final before = Map<String, int>.from(c.resourceValues);
    _applyResourceValues(c, name, result);
    _resourceDeltas.reportChanges(before, c.resourceValues);
    await state.updateCharacter(c);
    if (mounted) setState(() {});
  }

  Future<void> _changeResource(Character c, String name, int delta) async {
    final state = context.read<AppState>();
    final max = c.resourceMaxValues[name] ?? 0;
    final current = c.resourceValues[name] ?? 0;
    c.resourceValues[name] = applyResourceDelta(current: current, maximum: max, delta: delta);
    _resourceDeltas.report(name, c.resourceValues[name]! - current);
    if (name.toLowerCase() == 'vida') c.hp = c.resourceValues[name]!;
    if (name.toLowerCase() == 'energia') c.energy = c.resourceValues[name]!;
    await state.updateCharacter(c);
    if (mounted) setState(() {});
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
    final previousTab = tab;
    setState(() => _selectTab(index));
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
    if (page != null && page != tab) setState(() => _selectTab(page));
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

  Future<void> _editAttribute(Character c, String name) async {
    // 1.3.90: no modo dados, um seletor de pontos (0 ao máximo).
    final system = _findSystem(context.read<AppState>(), c);
    if (system != null && system.attributeDiceMode) {
      final others = attributePointsUsed(system, c.attributes) - attributeDicePoints(system, c.attributes[name] ?? 0);
      final points = await showAttributePointsPicker(context, system, name: name, current: c.attributes[name] ?? 0, otherPoints: others);
      if (points == null || !mounted) return;
      c.attributes[name] = points;
      await context.read<AppState>().updateCharacter(c);
      if (mounted) setState(() {});
      return;
    }
    final controller = TextEditingController(text: (c.attributes[name] ?? 0).toString());
    final result = await showDialog<int>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: Text('Editar $name'),
        content: TextField(controller: controller, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Valor')),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, int.tryParse(controller.text)), child: const Text('Salvar')),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    c.attributes[name] = result;
    await context.read<AppState>().updateCharacter(c);
    if (mounted) setState(() {});
  }

  Future<void> _editSection(Character c, String name) async {
    final controller = TextEditingController(text: c.sectionNotes[name] ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: Text(name),
        content: TextField(controller: controller, autofocus: true, textCapitalization: TextCapitalization.sentences, minLines: 5, maxLines: 12, decoration: const InputDecoration(hintText: 'Escreva aqui...')),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Salvar')),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    c.sectionNotes[name] = result;
    await context.read<AppState>().updateCharacter(c);
    if (mounted) setState(() {});
  }

  Future<void> _toggleSkill(Character c, String skill) async {
    if (c.skills.contains(skill)) { c.skills.remove(skill); } else { c.skills.add(skill); }
    await context.read<AppState>().updateCharacter(c);
    if (mounted) setState(() {});
  }

  /// Salva a ordem e os cards escondidos do Em Cena (Personalizar).
  Future<void> _saveGeneralLayout(Character c, List<String> order, List<String> hidden) async {
    c.generalOrder = List<String>.from(order);
    c.hiddenGeneralCards = List<String>.from(hidden);
    await context.read<AppState>().updateCharacter(c);
    if (mounted) setState(() {});
  }

  /// Âncoras do Em Cena (cards e cabeçalhos dos grupos), para as pílulas do
  /// card Sessão rolarem até o lugar certo.
  final _emCenaAnchors = _EmCenaAnchors();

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

  Widget _tabPage(String id, Character c, RpgSystem system) => switch (id) {
    'general' => _GeneralTab(character: c, system: system, anchors: _emCenaAnchors, onSaveLayout: _saveGeneralLayout, onChangeResource: _changeResource, onEditResource: _editResource, onEditAttribute: _editAttribute),
    'attributesResources' => _AttributesResourcesTab(character: c, system: system, onEditAttribute: _editAttribute, onChangeResource: _changeResource, onEditResource: _editResource),
    'abilities' => _CharacterItemsTab(character: c, items: c.abilities, descriptions: c.abilityDescriptions, details: c.abilityDetails, title: 'Habilidades', singular: 'habilidade', hint: 'Nome da habilidade', iconRole: 'abilities', isAbility: true),
    'skillTree' => SkillTreeScreen(characterId: c.id, embedded: true),
    'skills' => _SkillsTab(character: c, system: system, onToggle: _toggleSkill),
    'inventory' => _CharacterItemsTab(character: c, items: c.inventory, descriptions: c.inventoryDescriptions, details: c.inventoryDetails, title: 'Inventário', singular: 'item', hint: 'Nome do item', iconRole: 'inventory', isAbility: false),
    'sections' => _SectionsTab(character: c, system: system, onEdit: _editSection),
    _ => const SizedBox.shrink(),
  };

  Future<void> _manageMasterRequests(BuildContext context) async {
    try {
      final session = await CloudService.ensureSession();
      final requests = await CloudService.incomingLinkRequests(session);
      if (!context.mounted) return;
      await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Solicitações de Mestre'),
        content: SizedBox(width: double.maxFinite, child: requests.isEmpty
          ? const Text('Nenhuma solicitação pendente.')
          : ListView(shrinkWrap: true, children: requests.map((r) => ListTile(
              leading: const Icon(Icons.link),
              title: Text('Campanha ${r['campaign_id']}'),
              subtitle: Text('Código ${r['share_code']}'),
              trailing: Wrap(children: [
                IconButton(tooltip: 'Recusar', icon: const Icon(Icons.close), onPressed: () async { await CloudService.updateLinkStatus(session, '${r['id']}', 'rejected'); if (dialogContext.mounted) Navigator.pop(dialogContext); }),
                IconButton(tooltip: 'Aprovar', icon: const Icon(Icons.check), onPressed: () async { await CloudService.updateLinkStatus(session, '${r['id']}', 'approved'); if (dialogContext.mounted) Navigator.pop(dialogContext); }),
              ]),
            )).toList())),
        actions: [OutlinedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fechar'))],
      ));
    } catch (e) {
      debugPrint('Consultar solicitações falhou: $e');
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível consultar as solicitações. Verifique a conexão.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final c = _findCharacter(state);
    if (c == null) return const Scaffold(body: Center(child: Text('Ficha não encontrada.')));
    final system = _findSystem(state, c);
    if (system == null) return const Scaffold(body: Center(child: Text('Sistema não encontrado.')));
    final reduceMotion = state.reduceAnimations || MediaQuery.maybeOf(context)?.disableAnimations == true;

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
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Não foi possível compartilhar a ficha. Verifique a conexão.')),
                );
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
      body: Builder(
        builder: (context) {
          // No modo dividido, a barra mostra as abas visíveis menos a do painel.
          final order = leftId == null ? visible : visible.where((id) => id != leftId).toList();
          _applyVisibleOrder(order);
          if (tab >= order.length) _selectTab(0);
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
          // Em Cena no painel esquerdo não tem barra fixa por cima.
          _emCenaAnchors.pinnedHeight = leftId == 'general' ? 0 : tabsHeight;
          final tabsHeader = SliverPersistentHeader(
            pinned: true,
            delegate: _CharacterTabsHeader(
              height: tabsHeight,
              child: Material(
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
                      child: Row(children: order.asMap().entries.map((entry) {
                        final index = entry.key, id = entry.value, selected = tab == index;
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
                      }).toList()),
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
            child: PageView(
              // Recriado quando as abas visíveis mudam (controlador novo).
              key: ValueKey(order.join(',')),
              controller: _tabController,
              allowImplicitScrolling: true,
              // Durante a animação de um toque, as páginas do meio não mudam a
              // aba marcada (ela já está no destino).
              onPageChanged: (index) { if (mounted && _tapTarget.acceptsPageChange) setState(() => _selectTab(index)); },
              children: order.map((id) => RepaintBoundary(child: _centerIf(centered, _tabPage(id, c, system), id: id))).toList(),
            ),
          );
          final header = _Header(key: _headerKey, character: c, system: system, onEditLevel: _editLevel);
          if (leftId == null) {
            return NestedScrollView(
              controller: _outerScroll,
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                SliverToBoxAdapter(child: _centerIf(centered, header)),
                tabsHeader,
              ],
              body: pages,
            );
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
                child: NestedScrollView(
                  controller: _leftScroll,
                  headerSliverBuilder: (context, innerBoxIsScrolled) => [
                    SliverToBoxAdapter(child: CenteredContent(child: header)),
                    SliverToBoxAdapter(child: CenteredContent(child: _splitSelector(context, visible, leftId, state.themeId))),
                  ],
                  body: _centerIf(true, KeyedSubtree(key: ValueKey('sheet-split-left-$leftId'), child: _tabPage(leftId, c, system)), id: leftId),
                ),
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
        },
      ),
    ));
    });
  }

  /// Centraliza (largura máxima do conteúdo; a Árvore pode ir mais longe)
  /// só quando [enabled]. Sem isso, o widget fica exatamente como antes.
  Widget _centerIf(bool enabled, Widget child, {String? id}) =>
      enabled ? CenteredContent(maxWidth: id == 'skillTree' ? kTreeMaxWidth : kContentMaxWidth, child: child) : child;

  /// Seletor da aba do painel esquerdo (modo dividido).
  Widget _splitSelector(BuildContext context, List<String> visible, String leftId, String themeId) {
    final color = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: MenuAnchor(
          menuChildren: [
            for (final id in visible)
              MenuItemButton(
                key: ValueKey('split-left-option-$id'),
                leadingIcon: themedCharacterTabIcon(themeId, id, size: 20, color: color, selected: id == leftId),
                trailingIcon: id == leftId ? Icon(Icons.check, size: 18, color: color) : null,
                onPressed: () => _setSplitLeftTab(id),
                child: Text(_tabLabel(id)),
              ),
          ],
          builder: (context, controller, _) => Tooltip(
            message: 'Aba do painel',
            child: OutlinedButton(
              key: const ValueKey('split-left-selector'),
              onPressed: () => controller.isOpen ? controller.close() : controller.open(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  themedCharacterTabIcon(themeId, leftId, size: 20, color: color, selected: true),
                  const SizedBox(width: 8),
                  Flexible(child: Text(_tabLabel(leftId), overflow: TextOverflow.ellipsis)),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Divisória arrastável entre as colunas do modo dividido (1.3.103): área de
/// toque de [width] px, cursor de redimensionar, toque duplo volta ao padrão.
class _SplitDivider extends StatefulWidget {
  static const double width = 12;
  final ValueChanged<double> onDrag;
  final VoidCallback onDragEnd;
  final VoidCallback onReset;

  const _SplitDivider({super.key, required this.onDrag, required this.onDragEnd, required this.onReset});

  @override
  State<_SplitDivider> createState() => _SplitDividerState();
}

class _SplitDividerState extends State<_SplitDivider> {
  bool _hover = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final line = AbyssPalette.of(context).goldLine;
    final active = _hover || _dragging;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Semantics(
        label: 'Divisória das colunas',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => setState(() => _dragging = true),
          onHorizontalDragUpdate: (details) => widget.onDrag(details.delta.dx),
          onHorizontalDragEnd: (_) {
            setState(() => _dragging = false);
            widget.onDragEnd();
          },
          onHorizontalDragCancel: () => setState(() => _dragging = false),
          onDoubleTap: widget.onReset,
          child: SizedBox(
            width: _SplitDivider.width,
            child: Center(
              child: Container(
                width: active ? 2 : 1,
                color: line.withValues(alpha: active ? .85 : .28),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CharacterTabsHeader extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;
  const _CharacterTabsHeader({required this.height, required this.child});

  @override double get minExtent => height;
  @override double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return child;
  }

  @override
  bool shouldRebuild(covariant _CharacterTabsHeader oldDelegate) =>
      oldDelegate.height != height || oldDelegate.child != child;
}

