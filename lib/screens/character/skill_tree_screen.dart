import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/abyss_theme.dart';
import '../../app/theme.dart';
import '../../models/character.dart';
import '../../models/rpg_system.dart';
import '../../services/app_state.dart';
import '../../services/skill_tree_rules.dart';
import '../../services/skill_tree_templates.dart';
import '../../widgets/detail_panel.dart';
import '../../widgets/dispose_on_removed.dart';
import '../../utils/action_art.dart';
import '../../widgets/text_growth.dart';
import '../../widgets/grimorio_notice.dart';

part 'skill_tree_layout.dart';
part 'skill_tree_node_card.dart';
part 'skill_tree_editor.dart';
part 'skill_tree_dialogs.dart';
part 'skill_tree_branches.dart';

class SkillTreeScreen extends StatefulWidget {
  final String characterId;
  final bool embedded;

  const SkillTreeScreen({super.key, required this.characterId, this.embedded = false});

  @override
  State<SkillTreeScreen> createState() => _SkillTreeScreenState();
}

/// Quantas vezes o crescimento de texto dos cartões da árvore foi calculado
/// (só para testes do cache).
@visibleForTesting
int skillTreeTextGrowthComputations = 0;

class _SkillTreeScreenState extends State<SkillTreeScreen> {
  @override
  void initState() {
    super.initState();
    // 2.0.3: fontes carregadas: as medidas desta árvore são refeitas.
    _watchSystemFonts();
    PaintingBinding.instance.systemFonts.addListener(_onSystemFontsChanged);
    // 1.3.101: ao abrir a árvore, os nós já desbloqueados sem habilidade
    // ligada ganham a habilidade (uma vez; a manual com o mesmo nome fica).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<AppState>();
      final character = _character(state);
      if (character != null && syncUnlockedTreeAbilities(character)) state.updateCharacter(character);
    });
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_onSystemFontsChanged);
    super.dispose();
  }

  void _onSystemFontsChanged() {
    _growthCache.clear();
    if (mounted) setState(() {});
  }

  Character? _character(AppState state) {
    for (final character in state.characters) {
      if (character.id == widget.characterId) return character;
    }
    return null;
  }

  RpgSystem? _system(Character character) {
    for (final system in context.read<AppState>().systems) {
      if (system.id == character.systemId) return system;
    }
    return null;
  }

  Set<String> _descendantIds(Character character, String id) {
    final result = <String>{};
    void visit(String parent) {
      for (final node in character.skillTree) {
        if ((node['parentId'] ?? '').toString() == parent) {
          final childId = node['id']?.toString() ?? '';
          if (childId.isNotEmpty && result.add(childId)) visit(childId);
        }
      }
    }

    visit(id);
    return result;
  }

  bool _isAvailable(Character character, Map<String, dynamic> node) => nodeParentReady(character, node);

  /// Funções da árvore ligadas no sistema da ficha (sistema apagado: nenhuma).
  SkillTreeFeatures _features(Character character) => SkillTreeFeatures.of(_system(character));

  void _message(String text, {GrimorioNoticeKind kind = GrimorioNoticeKind.warning}) {
    if (!mounted) return;
    showGrimorioNotice(context, text, kind: kind);
  }

  Future<void> _save(Character character) async {
    await context.read<AppState>().updateCharacter(character);
    if (mounted) setState(() {});
  }

  Future<void> _generateTemplate(Character character) async {
    // Só com a árvore vazia (árvores já criadas não mudam).
    if (character.skillTree.isNotEmpty) return;
    final generated = SkillTreeTemplates.generate(
      character.className,
      resources: _system(character)?.resources ?? character.resourceValues.keys,
    );
    if (generated.nodes.isEmpty) return;
    character.skillTree = generated.nodes;
    // 1.3.79: o modelo também cria os seus ramos (os que a ficha já tem ficam).
    final existing = {for (final b in character.skillTreeBranches) b['id']?.toString() ?? ''};
    character.skillTreeBranches.addAll(generated.branches.where((b) => !existing.contains(b['id'])));
    // 1.3.101: o Início das 8 classes já nasce desbloqueado, com a habilidade.
    syncUnlockedTreeAbilities(character);
    await context.read<AppState>().updateCharacter(character);
    if (mounted) setState(() {});
  }

  /// Tiers do modelo que faltam na árvore das 8 classes (1.3.102).
  ({List<Map<String, dynamic>> nodes, List<Map<String, dynamic>> branches}) _missingTiers(Character character) =>
      SkillTreeTemplates.missingClassTiers(character.skillTree, character.skillTreeBranches, resources: _system(character)?.resources ?? character.resourceValues.keys);

  /// "Atualizar árvore": só ACRESCENTA os nós dos tiers que faltam (e os
  /// ramos); os existentes, o nível e as habilidades não mudam.
  Future<void> _updateTree(Character character) async {
    final missing = _missingTiers(character);
    if (missing.nodes.isEmpty) return;
    character.skillTree.addAll(missing.nodes);
    character.skillTreeBranches.addAll(missing.branches);
    await context.read<AppState>().updateCharacter(character);
    _message('Árvore atualizada: ${missing.nodes.length} habilidade(s) nova(s).', kind: GrimorioNoticeKind.success);
    if (mounted) setState(() {});
  }

  /// Desbloquear (0 → 1) ou aprimorar (+1).
  Future<void> _raise(Character character, Map<String, dynamic> node) async {
    final block = nodeRaiseBlock(_system(character), character, node);
    if (block != null) {
      _message(block);
      return;
    }
    final before = nodeRank(node);
    setNodeRank(node, before + 1);
    // 1.3.87: bônus no máximo do recurso (Pirata).
    syncNodeStatBonus(character, node);
    // Sem "Adicionar às Habilidades" no sistema, desbloquear não cria habilidade.
    if (_features(character).abilityLink && node['addToAbilities'] == true) {
      if (before == 0) {
        if (!syncNodeAbility(character, node)) _message('Já existe uma habilidade com esse nome; ela não foi alterada.');
      } else {
        refreshNodeAbilityDescription(character, node);
      }
    }
    await _save(character);
  }

  /// Botão do cartão: desbloqueia; com um nível só, bloqueia; com mais
  /// níveis, abre o detalhe (Aprimorar/Reduzir).
  Future<void> _toggle(Character character, Map<String, dynamic> node) async {
    if (nodeRank(node) == 0) return _raise(character, node);
    if (nodeMaxRankFor(node, _features(character)) == 1) return _lower(character, node);
    return _showNode(character, node);
  }

  // Cache do [_nodeTextGrowth]: só recalcula quando os cartões (nome, nível,
  // estado), a largura do cartão ou a escala do texto (e o estilo) mudam.
  // 1.3.88: algumas entradas (com ramos, a árvore inteira e as seções têm
  // larguras de cartão diferentes); a mais antiga sai primeiro.
  final List<(List<Object?>, double)> _growthCache = [];

  /// 2.0.2: crescimento de texto por cartão (chave: tudo o que a medição usa).
  static final Map<Object, double> _cardGrowthCache = {};
  static const _cardGrowthCacheMax = 2000;

  _NodeState _stateOf(Character character, Map<String, dynamic> node, [SkillTreeFeatures? features]) {
    if (nodeRank(node) > 0) return _NodeState.unlocked;
    if (nodeUsesExclusive(node, features ?? _features(character)) && nodeClosedBy(character, node) != null) return _NodeState.closed;
    return _isAvailable(character, node) ? _NodeState.available : _NodeState.locked;
  }

  /// Maior crescimento de texto entre os cartões (nas larguras do cartão).
  double _nodeTextGrowth(BuildContext context, Character character, SkillTreeLayout layout, SkillTreeFeatures features) {
    final labelSmall = Theme.of(context).textTheme.labelSmall;
    final key = <Object?>[
      layout.compact,
      layout.nodeWidth,
      MediaQuery.textScalerOf(context),
      labelSmall,
      features.ranks,
      features.tiers,
      features.exclusive,
      for (final node in character.skillTree) ...[node['name']?.toString(), (node['level'] as num?)?.toInt(), _stateOf(character, node, features), nodeRank(node), nodeMaxRank(node), nodeTier(node), nodeStatBonusLine(character, node), nodeUsesRanks(node, features)],
    ];
    for (final (cachedKey, value) in _growthCache) {
      if (listEquals(cachedKey, key)) return value;
    }
    // 2.0.2: cada cartão é medido uma vez por texto/largura/escala/estilo
    // ([_cardGrowthCache], que sobrevive à página montada de novo); só os
    // cartões cujo texto mudou (ex.: o desbloqueado) são medidos de novo.
    final scaler = MediaQuery.textScalerOf(context);
    var measured = false;
    var extra = 0.0;
    for (final node in character.skillTree) {
      final state = _stateOf(character, node, features);
      final usesRanks = nodeUsesRanks(node, features);
      final cardKey = (
        layout.compact,
        layout.nodeWidth,
        scaler,
        labelSmall,
        DefaultTextStyle.of(context).style,
        node['name']?.toString() ?? 'Habilidade',
        usesRanks,
        nodeTier(node),
        // 2.0.5: o estado entra porque fechada/bloqueada tem o cadeado.
        state,
        layout.compact
            ? '${skillNodeSealText(node)}\u0000${nodeStatBonusShort(node)}'
            : nodeStatBonusLine(character, node),
        skillTreeTierLabel(nodeRank(node)),
      );
      var growth = _cardGrowthCache[cardKey];
      if (growth == null) {
        measured = true;
        growth = _cardGrowth(context, character, node, state, layout, features);
        if (_cardGrowthCache.length >= _cardGrowthCacheMax) _cardGrowthCache.remove(_cardGrowthCache.keys.first);
        _cardGrowthCache[cardKey] = growth;
      }
      extra = math.max(extra, growth);
    }
    if (measured) skillTreeTextGrowthComputations++;
    _growthCache.add((key, extra));
    if (_growthCache.length > 4) _growthCache.removeAt(0);
    return extra;
  }

  /// Crescimento de texto de um cartão (medição; ver [_nodeTextGrowth]).
  double _cardGrowth(BuildContext context, Character character, Map<String, dynamic> node, _NodeState state, SkillTreeLayout layout, SkillTreeFeatures features) {
    final labelSmall = Theme.of(context).textTheme.labelSmall;
    final name = node['name']?.toString() ?? 'Habilidade';
    // 1.3.88: o visual por tipo vale por nó (Aprimoramento ou statBonus).
    final usesRanks = nodeUsesRanks(node, features);
    // Façanha/Lenda: a moldura dupla (margem 3 + borda 1 dos dois lados)
    // deixa o texto 8 px mais estreito (1.3.88).
    final frameInset = usesRanks && nodeTier(node) != 'talento' ? 8.0 : 0.0;
    double growth;
    final scaler = MediaQuery.textScalerOf(context);
    final seal = skillNodeSealText(node);
    final shut = state == _NodeState.closed || state == _NodeState.locked;
    // 2.0.5: marcadores do aprimoramento (●●○), com o espaço acima.
    final dots = usesRanks ? _skillNodeDot + 4 : 0.0;
    if (layout.compact) {
      final width = math.max(1.0, layout.nodeWidth - 10 - frameInset);
      final bonus = nodeStatBonusShort(node);
      const nameStyle = TextStyle(fontWeight: FontWeight.w700, fontSize: 11, height: 1.15);
      final smallStyle = labelSmall?.copyWith(fontSize: 10);
      final sealStyle = labelSmall?.copyWith(fontSize: 9, fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, height: 1.1);
      growth = textGrowth(context, name, nameStyle, maxWidth: width, maxLines: 3) +
          (seal == null ? 0 : textGrowth(context, seal, sealStyle, maxWidth: width)) +
          (bonus == null ? 0 : textGrowth(context, bonus, smallStyle, maxWidth: width));
      // O cartão cresce o que faltar para tudo caber (selo, medalhão, nome,
      // marcadores e bônus).
      final tier = usesRanks ? nodeTier(node) : 'talento';
      final badge = tier == 'talento' ? 0.0 : measuredTextHeight(context, skillTreeTierLabel(nodeRank(node)), smallStyle, scaler: scaler, maxWidth: math.max(1.0, width - 14)) + 4 + 2;
      final corner = seal == null && !shut ? 0.0 : math.max(12.0, seal == null ? 0.0 : measuredTextHeight(context, seal, sealStyle, scaler: scaler, maxWidth: width) + 4) + 2;
      final needed = 11 + badge + corner + _skillNodeCompactMedallion + 3 +
          measuredTextHeight(context, name, nameStyle, scaler: scaler, maxWidth: width, maxLines: 3) +
          (dots > 0 ? dots - 2 : 0) +
          (bonus == null ? 0 : 2 + measuredTextHeight(context, bonus, smallStyle, scaler: scaler, maxWidth: width)) +
          (tier == 'talento' ? 0 : 6);
      final available = skillTreeCompactCardHeight + (tier == 'lenda' ? skillTreeLendaExtra : tier == 'facanha' ? skillTreeFacanhaExtra : 0);
      growth = math.max(growth, (needed - available).ceilToDouble());
    } else {
      // Coluna do texto: cartão − padding (8 + 4) − medalhão − espaço (8) − botão (40).
      final width = math.max(1.0, layout.nodeWidth - 12 - _skillNodeMedallion - 8 - _skillNodeButton - frameInset);
      final line = nodeStatBonusLine(character, node);
      growth = textGrowth(context, name, const TextStyle(fontWeight: FontWeight.w700), maxWidth: width, maxLines: 2) +
          (line == null ? 0 : textGrowth(context, line, labelSmall, maxWidth: width));
      // Cartão normal estreito: o texto pode quebrar em mais linhas mesmo
      // com texto 1.0; a altura cresce o que faltar para caber.
      final needed = measuredTextHeight(context, name, const TextStyle(fontWeight: FontWeight.w700), scaler: scaler, maxWidth: width, maxLines: 2) +
          dots +
          (line == null ? 0 : 2 + measuredTextHeight(context, line, labelSmall, scaler: scaler, maxWidth: width));
      growth = math.max(growth, (needed - _normalCardTextHeight).ceilToDouble());
      // 1.3.88: Façanha/Lenda — o selo e a moldura também ocupam a coluna;
      // a altura a mais do tipo é o espaço que sobra para eles (nunca
      // diminui o crescimento de antes, só aumenta quando falta espaço).
      if (frameInset > 0) {
        final tier = nodeTier(node);
        // O selo tem padding 6 + borda 1 dos lados: pode quebrar em coluna estreita.
        final badge = measuredTextHeight(context, skillTreeTierLabel(nodeRank(node)), labelSmall?.copyWith(fontSize: 10), scaler: scaler, maxWidth: math.max(1.0, width - 14)) + 4 + 3;
        final available = _normalCardTextHeight + (tier == 'lenda' ? skillTreeLendaExtra : skillTreeFacanhaExtra) - frameInset;
        growth = math.max(growth, (needed + badge - available).ceilToDouble());
      }
    }
    // Selo do tipo (Façanha/Lenda): cresce com o texto também.
    if (usesRanks && nodeTier(node) != 'talento') {
      growth += textGrowth(context, skillTreeTierLabel(nodeRank(node)), labelSmall?.copyWith(fontSize: 10), maxWidth: math.max(1.0, layout.nodeWidth - 10));
    }
    return growth;
  }

  /// 2.0.5: a arte da habilidade ligada ao nó (a mesma de Em Cena e
  /// Habilidades), ou null para o ícone de sempre.
  String? _nodeArt(Character character, Map<String, dynamic> node) {
    if (nodeHasStatBonus(node)) return null;
    final ability = linkedAbilityName(character, node);
    if (ability == null) return null;
    final category = character.abilityDetails[ability]?['category']?.toString() ?? '';
    return ActionArtResolver.resolve(
      kind: category == 'Magia' ? ActionArtKind.spell : ActionArtKind.ability,
      name: ability,
      description: character.abilityDescriptions[ability] ?? '',
      category: category,
    );
  }

  /// Um desenho da árvore (todos os nós, ou os de um ramo).
  Widget _canvas(Character character, List<Map<String, dynamic>> nodes, SkillTreeLayout layout, Map<String, _NodeState> stateById, SkillTreeFeatures features, {Color? accent, required double minHeight}) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: layout.width,
      height: layout.height,
      child: Stack(
        children: [
          // 2.0.0: linhas e cada cartão em camadas próprias (RepaintBoundary).
          Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(
              painter: _SkillTreePainter(
                nodes: nodes,
                positions: layout.positions,
                heights: layout.nodeHeights,
                nodeWidth: layout.nodeWidth,
                nodeHeight: layout.nodeHeight,
                states: stateById,
                activeColor: accent ?? scheme.primary,
                availableColor: accent ?? scheme.secondary,
                lockedColor: scheme.outlineVariant,
                orColor: scheme.onSurfaceVariant,
                // 1.3.101: nas 8 classes a escolha vale mesmo com a opção desligada.
                showExclusive: features.exclusive || nodes.any(nodeIsClassTree),
              ),
            )),
          ),
          for (final node in nodes.where((candidate) => layout.positions.containsKey(candidate['id']?.toString() ?? '')))
            Positioned(
              left: layout.positions[node['id']?.toString() ?? '']!.dx,
              top: layout.positions[node['id']?.toString() ?? '']!.dy,
              width: layout.nodeWidth,
              height: layout.nodeHeights[node['id']?.toString() ?? ''] ?? layout.nodeHeight,
              child: RepaintBoundary(child: _SkillNodeCard(
                node: node,
                state: stateById[node['id']?.toString() ?? ''] ?? _NodeState.locked,
                icon: themedIcon(state.themeId, 'skillTree'),
                compact: layout.compact,
                accent: accent,
                // 1.3.88: por nó (o Pirata usa os níveis mesmo sem Aprimoramento).
                tiers: nodeUsesRanks(node, features),
                ranks: nodeUsesRanks(node, features),
                bonusLine: nodeStatBonusLine(character, node),
                // 1.3.102: tier acima do nível do personagem (borrado).
                lockedLevel: nodeLockedByLevel(character, node) ? nodeClassTier(node) : null,
                // 2.0.5: arte da habilidade ligada ao nó (Pirata: ícone do ramo).
                artPath: _nodeArt(character, node),
                themeId: state.themeId,
                onTap: () => _showNode(character, node),
                onToggle: () => _toggle(character, node),
              )),
            ),
        ],
      ),
    );
  }

  Widget _treeCanvas(Character character) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final features = _features(character);
        final stateById = <String, _NodeState>{
          for (final node in character.skillTree) node['id']?.toString() ?? '': _stateOf(character, node, features),
        };
        // Sem Tipos no sistema, todos os cartões no tamanho de sempre.
        // Altura a mais por tipo só nos nós com níveis (sistema ou statBonus).
        final extras = skillTreeTierExtraHeights(character.skillTree, features: features);
        final base = _layoutFor(character.skillTree, constraints.maxWidth, extraHeightById: extras);
        // 0 com texto 1.0 (a árvore fica igual); com texto maior, o cartão
        // cresce o mesmo que o seu texto, para nada estourar.
        final extra = _nodeTextGrowth(context, character, base, features);
        final sections = skillTreeSections(character, enabled: features.branches);
        // Um ramo só (ou nenhum): o desenho de sempre.
        if (sections.length <= 1) {
          final layout = extra > 0 ? _layoutFor(character.skillTree, constraints.maxWidth, extraNodeHeight: extra, extraHeightById: extras) : base;
          return SingleChildScrollView(
            key: const ValueKey('skill-tree-scroll'),
            child: _canvas(character, character.skillTree, layout, stateById, features, minHeight: 250),
          );
        }
        // Vários ramos: uma seção por ramo, de cima para baixo, com a cor do ramo.
        // 1.3.88: cada seção tem o seu layout (ex.: cartão normal numa coluna
        // enquanto a árvore inteira daria cartões compactos); o crescimento do
        // texto vale para o maior caso, para nenhum cartão estourar.
        var sectionExtra = extra;
        final measured = <(bool, double)>{(base.compact, base.nodeWidth)};
        for (final section in sections) {
          final sectionLayout = _layoutFor(section.nodes, constraints.maxWidth, extraHeightById: extras, minHeight: 0);
          if (measured.add((sectionLayout.compact, sectionLayout.nodeWidth))) {
            sectionExtra = math.max(sectionExtra, _nodeTextGrowth(context, character, sectionLayout, features));
          }
        }
        final scheme = Theme.of(context).colorScheme;
        return SingleChildScrollView(
          key: const ValueKey('skill-tree-scroll'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final section in sections) ...[
                Padding(
                  key: ValueKey('skill-tree-branch-${section.branch?['id'] ?? 'geral'}'),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  // 2.0.5: o nome usa só a largura dele (até 3/4 da linha) e uma
                  // linha fina na cor do ramo vai dele até a borda.
                  child: LayoutBuilder(builder: (context, box) {
                    final color = section.branch == null ? scheme.outline : branchColor(section.branch!);
                    return Row(children: [
                      Icon(Icons.circle, size: 12, color: color),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: math.max(0.0, (box.maxWidth - 20) * .75)),
                        child: Text(
                          section.branch == null ? 'Geral' : section.branch!['name']?.toString() ?? 'Ramo',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: section.branch == null ? null : color,
                              ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          key: ValueKey('skill-tree-branch-line-${section.branch?['id'] ?? 'geral'}'),
                          height: 1,
                          color: color.withValues(alpha: .5),
                        ),
                      ),
                    ]);
                  }),
                ),
                _canvas(
                  character,
                  section.nodes,
                  _layoutFor(section.nodes, constraints.maxWidth, extraNodeHeight: sectionExtra, extraHeightById: extras, minHeight: 0),
                  stateById,
                  features,
                  accent: section.branch == null ? null : branchColor(section.branch!),
                  minHeight: 0,
                ),
              ],
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openBranches(Character character) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _SkillTreeBranchesScreen(characterId: character.id)),
      );

  Widget _body(Character character) {
    final unlocked = character.skillTree.where((node) => node['unlocked'] == true).length;
    final themeId = context.watch<AppState>().themeId;
    final templateLabel = SkillTreeTemplates.templateLabelForClass(character.className);
    final features = _features(character);
    // Legenda do Aprimoramento (só com ele ligado no sistema).
    final usesTiers = features.ranks && character.skillTree.isNotEmpty;
    return Column(
      children: [
        Padding(
          // 1.3.93: margem direita igual à das outras abas (16) e ações
          // encostadas nela.
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Título da aba (1.3.80): Cinzel com ornamento, sem ícone.
                    const AbyssTabTitle('Árvore de Habilidades'),
                    const SizedBox(height: 2),
                    Text('$unlocked de ${character.skillTree.length} desbloqueada(s) • role para ver toda a árvore', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (features.branches)
              AbyssTitleIconButton(
                tooltip: 'Ramos',
                onPressed: () => _openBranches(character),
                icon: Icons.call_split,
              ),
              // 1.3.96: a legenda saiu do topo e fica num diálogo.
              AbyssTitleIconButton(
                tooltip: 'Legenda',
                onPressed: () => _showLegend(usesTiers),
                icon: Icons.help_outline,
              ),
              AbyssTitleIconButton(
                tooltip: 'Nova habilidade',
                onPressed: () => _openEditor(character),
                icon: Icons.add_circle_outline,
              ),
            ],
          ),
        ),
        // 1.3.102: árvore das 8 classes sem um tier que existe no modelo.
        if (_missingTiers(character).nodes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const ValueKey('skill-tree-update'),
                onPressed: () => _updateTree(character),
                icon: const Icon(Icons.update),
                label: const Text('Atualizar árvore'),
              ),
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: character.skillTree.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(themedIcon(themeId, 'skillTree'), size: 52),
                        const SizedBox(height: 12),
                        Text(
                          templateLabel == null
                              ? 'Sua árvore ainda está vazia.'
                              : 'Há uma árvore base disponível para a classe ${character.className}.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        if (templateLabel != null) ...[
                          FilledButton.icon(
                            onPressed: () => _generateTemplate(character),
                            icon: const Icon(Icons.account_tree_outlined),
                            label: Text('Gerar árvore de $templateLabel'),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => _openEditor(character),
                            icon: const Icon(Icons.add),
                            label: const Text('Criar manualmente'),
                          ),
                        ] else
                          FilledButton.icon(
                            onPressed: () => _openEditor(character),
                            icon: const Icon(Icons.add),
                            label: const Text('Criar primeira habilidade'),
                          ),
                      ],
                    ),
                  ),
                )
              : _treeCanvas(character),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final character = _character(context.watch<AppState>());
    if (character == null) return const Center(child: Text('Ficha não encontrada.'));
    if (widget.embedded) return _body(character);
    return Scaffold(
      appBar: AppBar(title: Text('Árvore • ${character.name}')),
      body: _body(character),
    );
  }
}
