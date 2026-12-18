import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../widgets/abyss_dropdown.dart';
import 'package:provider/provider.dart';

import '../../app/abyss_theme.dart';
import '../../app/branch_descriptions.dart';
import '../../app/theme.dart';
import '../../models/character.dart';
import '../../models/rpg_system.dart';
import '../../services/app_state.dart';
import '../../services/app_state_select.dart';
import '../../services/sheet_source.dart';
import '../../services/skill_tree_rules.dart';
import '../../services/skill_tree_templates.dart';
import '../../widgets/detail_panel.dart';
import '../../widgets/dispose_on_removed.dart';
import '../../widgets/text_growth.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/card_spacing.dart';
import '../../widgets/danger_button.dart';
import '../../widgets/codex.dart';
import '../../widgets/tarot_card.dart';
import '../../widgets/short_buttons.dart';
import '../../widgets/keyboard_form.dart';
import '../../utils/skill_silhouette.dart';
import '../../widgets/surge_dialog.dart';

part 'skill_tree_layout.dart';
part 'skill_tree_node_card.dart';
part 'skill_tree_editor.dart';
part 'skill_tree_dialogs.dart';
part 'skill_tree_branches.dart';
part 'skill_tree_branch_color.dart';
part 'skill_tree_codex.dart';
part 'skill_tree_node_actions.dart';

class SkillTreeScreen extends StatefulWidget {
  final String characterId;
  final bool embedded;

  /// 2.15.0: de onde a ficha vem (null = ficha do jogador [characterId]).
  final SheetSource? source;

  const SkillTreeScreen({super.key, required this.characterId, this.embedded = false, this.source});

  SheetSource get sheetSource => source ?? PlayerSheetSource(characterId);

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
      if (character != null && syncUnlockedTreeAbilities(character)) widget.sheetSource.save(state, character);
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

  Character? _character(AppState state) => widget.sheetSource.find(state);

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
    await widget.sheetSource.save(context.read<AppState>(), character);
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
    await widget.sheetSource.save(context.read<AppState>(), character);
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
    await widget.sheetSource.save(context.read<AppState>(), character);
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
  // estado, ramo), a largura do cartão ou a escala do texto (e o estilo)
  // mudam. Algumas entradas; a mais antiga sai primeiro.
  final List<(List<Object?>, Map<String, double>)> _growthCache = [];

  /// 2.0.2: crescimento de texto por cartão (chave: tudo o que a medição usa).
  static final Map<Object, double> _cardGrowthCache = {};
  static const _cardGrowthCacheMax = 2000;

  _NodeState _stateOf(Character character, Map<String, dynamic> node, [SkillTreeFeatures? features]) {
    if (nodeRank(node) > 0) return _NodeState.unlocked;
    if (nodeUsesExclusive(node, features ?? _features(character)) && nodeClosedBy(character, node) != null) return _NodeState.closed;
    return _isAvailable(character, node) ? _NodeState.available : _NodeState.locked;
  }

  /// 2.0.7: quanto cada cartão cresce pelo texto (id → altura a mais), na
  /// largura do cartão. 0 com texto 1.0 na maioria dos cartões.
  Map<String, double> _nodeTextGrowth(BuildContext context, Character character, List<Map<String, dynamic>> nodes, SkillTreeLayout layout, SkillTreeFeatures features, Map<String, String> branchLabels) {
    final labelSmall = Theme.of(context).textTheme.labelSmall;
    final key = <Object?>[
      layout.compact,
      layout.nodeWidth,
      MediaQuery.textScalerOf(context),
      labelSmall,
      features.ranks,
      features.tiers,
      features.exclusive,
      for (final node in nodes) ...[nodeId(node), node['name']?.toString(), node['description']?.toString(), (node['level'] as num?)?.toInt(), _stateOf(character, node, features), nodeRank(node), nodeMaxRank(node), nodeTier(node), nodeStatBonusLine(character, node), nodeUsesRanks(node, features), branchLabels[nodeId(node)]],
    ];
    for (final (cachedKey, value) in _growthCache) {
      if (listEquals(cachedKey, key)) return value;
    }
    // 2.0.2: cada cartão é medido uma vez por texto/largura/escala/estilo
    // ([_cardGrowthCache], que sobrevive à página montada de novo); só os
    // cartões cujo texto mudou (ex.: o desbloqueado) são medidos de novo.
    final scaler = MediaQuery.textScalerOf(context);
    var measured = false;
    final result = <String, double>{};
    for (final node in nodes) {
      final state = _stateOf(character, node, features);
      final usesRanks = nodeUsesRanks(node, features);
      final label = branchLabels[nodeId(node)];
      final cardKey = (
        layout.compact,
        layout.nodeWidth,
        scaler,
        labelSmall,
        DefaultTextStyle.of(context).style,
        node['name']?.toString() ?? 'Habilidade',
        usesRanks ? '${nodeTier(node)}\u0000${nodeMaxRank(node)}\u0000${skillTreeTierLabel(nodeRank(node))}' : null,
        state,
        '${skillNodeShortDescription(node)}\u0000${nodeStatBonusLine(character, node)}\u0000$label',
      );
      var growth = _cardGrowthCache[cardKey];
      if (growth == null) {
        measured = true;
        growth = _cardGrowth(context, character, node, state, layout, features, label);
        if (_cardGrowthCache.length >= _cardGrowthCacheMax) _cardGrowthCache.remove(_cardGrowthCache.keys.first);
        _cardGrowthCache[cardKey] = growth;
      }
      if (growth > 0) result[nodeId(node)] = growth;
    }
    if (measured) skillTreeTextGrowthComputations++;
    _growthCache.add((key, result));
    if (_growthCache.length > 4) _growthCache.removeAt(0);
    return result;
  }

  /// Quanto o cartão em linha precisa crescer além da altura base (2.0.7):
  /// filete, ícone, a coluna de textos (ramo + tipo, nome em até 2 linhas,
  /// marcadores, descrição, bônus) e, à direita, "+ Disponível" ou o cadeado.
  /// No compacto, uma linha só (ícone + nome).
  double _cardGrowth(BuildContext context, Character character, Map<String, dynamic> node, _NodeState state, SkillTreeLayout layout, SkillTreeFeatures features, String? branchLabel) {
    final smallStyle = Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 10);
    final scaler = MediaQuery.textScalerOf(context);
    final compact = layout.compact;
    final name = node['name']?.toString() ?? 'Habilidade';
    final usesRanks = nodeUsesRanks(node, features);
    final tier = usesRanks ? nodeTier(node) : 'talento';
    final pad = compact ? _skillNodeCompactPad : _skillNodePad;
    final padX = compact ? _skillNodeCompactPadX : _skillNodePadX;
    final icon = compact ? _skillNodeCompactIcon : _skillNodeIcon;
    double textWidth(String value, TextStyle? style) {
      final painter = TextPainter(text: TextSpan(text: value, style: DefaultTextStyle.of(context).style.merge(style)), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    final chipStyle = smallStyle?.copyWith(fontSize: _skillNodeChipFontSize, fontWeight: FontWeight.w700);
    final shut = state == _NodeState.closed || state == _NodeState.locked;
    final trailingWidth = state == _NodeState.available ? math.min(_skillNodeTrailingMax, textWidth('+ Disponível', chipStyle) + 12) : shut ? (compact ? 14.0 : 16.0) : null;
    final width = math.max(1.0, layout.nodeWidth - skillTreeStripeWidth - 2 * padX - icon - _skillNodeIconGap - (trailingWidth == null ? 0 : 6 + trailingWidth));
    double text(String value, TextStyle? style, {int? maxLines}) => measuredTextHeight(context, value, style, scaler: scaler, maxWidth: width, maxLines: maxLines);
    final trailingHeight = state == _NodeState.available ? text('+ Disponível', chipStyle, maxLines: 1) + 8 : 0.0;
    double texts;
    if (compact) {
      texts = text(name, _skillNodeNameStyle(true), maxLines: 1);
    } else {
      final label = branchLabel;
      final description = skillNodeShortDescription(node);
      final bonus = nodeStatBonusLine(character, node);
      final labelRow = math.max(
        label == null ? 0.0 : text(label.toUpperCase(), _skillNodeBranchStyle(smallStyle), maxLines: 1),
        tier == 'talento' ? 0.0 : text(skillTreeTierLabel(nodeRank(node)), smallStyle, maxLines: 1) + 4,
      );
      texts = (labelRow > 0 ? labelRow + 2 : 0) +
          text(name, _skillNodeNameStyle(false), maxLines: 2) +
          (usesRanks ? 4 + _skillNodeDot : 0) +
          (description == null ? 0 : 2 + text(description, smallStyle, maxLines: 1)) +
          (bonus == null ? 0 : 2 + text(bonus, smallStyle));
    }
    final needed = 2 * pad + math.max(texts, math.max(icon, trailingHeight));
    final base = compact ? skillTreeCompactCardHeight : skillTreeCardHeight;
    return math.max(0.0, (needed - base).ceilToDouble());
  }

  /// O desenho da árvore: cabeçalhos dos tiers e os cartões em linha (2.0.7:
  /// sem as linhas entre os nós).
  Widget _canvas(Character character, List<Map<String, dynamic>> nodes, SkillTreeLayout layout, Map<String, _NodeState> stateById, SkillTreeFeatures features, Map<String, String> branchLabels) {
    final branches = {for (final b in character.skillTreeBranches) b['id']?.toString() ?? '': b};
    // 2.0.6: tier liberado = algum nó dele desbloqueado ou disponível (e não
    // preso pelo nível do personagem).
    bool released(int tier) => nodes.any((n) {
          if (_tierOf(n) != tier || nodeLockedByLevel(character, n)) return false;
          final st = stateById[n['id']?.toString() ?? ''];
          return st == _NodeState.unlocked || st == _NodeState.available;
        });
    return SizedBox(
      width: layout.width,
      height: layout.height,
      child: Stack(
        children: [
          for (final header in layout.headers)
            Positioned.fromRect(
              rect: header.rect,
              child: _SkillTreeTierHeaderView(key: ValueKey('skill-tree-tier-${header.tier}'), tier: header.tier, released: released(header.tier)),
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
                // 2.14.0: silhueta pelo detector único do ActionArt.
                silhouette: skillSilhouettePath(node),
                compact: layout.compact,
                // 2.0.7: filete e rótulo na cor do ramo (sem ramo: a do tema).
                accent: features.branches && branches[nodeBranchId(node)] != null ? branchColor(branches[nodeBranchId(node)]!) : null,
                branchLabel: branchLabels[nodeId(node)],
                // 1.3.88: por nó (o Pirata usa os níveis mesmo sem Aprimoramento).
                tiers: nodeUsesRanks(node, features),
                ranks: nodeUsesRanks(node, features),
                bonusLine: nodeStatBonusLine(character, node),
                // 1.3.102: tier acima do nível do personagem (borrado).
                lockedLevel: nodeLockedByLevel(character, node) ? nodeClassTier(node) : null,
                onTap: () => _showNode(character, node),
                onToggle: () => _toggle(character, node),
              )),
            ),
        ],
      ),
    );
  }

  Widget _treeCanvas(Character character) {
    final compact = context.select<AppState, bool>((s) => s.compactMode);
    return LayoutBuilder(
      builder: (context, constraints) {
        final features = _features(character);
        final stateById = <String, _NodeState>{
          for (final node in character.skillTree) node['id']?.toString() ?? '': _stateOf(character, node, features),
        };
        // 2.0.7: o tier é o agrupamento principal; dentro dele, os ramos na
        // ordem da árvore e os nós na ordem atual.
        final nodes = skillTreeOrderedNodes(character, branches: features.branches);
        // Rótulo do ramo só quando a árvore tem ramos (ligados no sistema).
        final branches = {for (final b in character.skillTreeBranches) b['id']?.toString() ?? '': b};
        final branchLabels = <String, String>{
          if (features.branches)
            for (final node in nodes)
              if (branches[nodeBranchId(node)] != null) nodeId(node): branches[nodeBranchId(node)]!['name']?.toString() ?? 'Ramo',
        };
        // 2.0.6: o cabeçalho do tier cresce com o texto.
        final headerHeight = math.max(skillTreeTierHeaderHeight, MediaQuery.textScalerOf(context).scale(11) * 1.4 + 12).ceilToDouble();
        final base = _layoutFor(nodes, constraints.maxWidth, headerHeight: headerHeight, compact: compact);
        // Cada cartão cresce o que o seu texto pede, para nada estourar.
        final growth = _nodeTextGrowth(context, character, nodes, base, features, branchLabels);
        final layout = growth.isEmpty ? base : _layoutFor(nodes, constraints.maxWidth, extraHeightById: growth, headerHeight: headerHeight, compact: compact);
        return SingleChildScrollView(
          key: const ValueKey('skill-tree-scroll'),
          child: _canvas(character, nodes, layout, stateById, features, branchLabels),
        );
      },
    );
  }

  Future<void> _openBranches(Character character) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _SkillTreeBranchesScreen(source: widget.sheetSource)),
      );

  Widget _body(Character character) {
    final unlocked = character.skillTree.where((node) => node['unlocked'] == true).length;
    final themeId = context.select<AppState, String>((s) => s.themeId);
    final templateLabel = SkillTreeTemplates.templateLabelForClass(character.className);
    final features = _features(character);
    // Legenda do Aprimoramento (só com ele ligado no sistema).
    final usesTiers = features.ranks && character.skillTree.isNotEmpty;
    return Column(
      children: [
        Padding(
          // 1.3.93: margem direita igual à das outras abas (16) e ações
          // encostadas nela. Margem de cima 16, a mesma da aba Atributos.
          // 2.1.0: como em Atributos, a linha do título tem só o título e o
          // botão Códice (centralizado com o título, 12 px entre eles, como
          // no AbyssTitleRow); com tela estreita o título quebra linha e o
          // Códice continua ao lado. Embaixo, o contador à esquerda e os
          // botões Ramos e "+" à direita.
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                key: const ValueKey('skill-tree-title-row'),
                children: [
                  // Título da aba (1.3.80): Cinzel com ornamento, sem ícone.
                  const Expanded(child: _SkillTreeTitle('Árvore de Habilidades')),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    key: const ValueKey('skill-tree-codex-button'),
                    onPressed: () => _showCodex(character, usesTiers, features),
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: const Text('Codex'),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                key: const ValueKey('skill-tree-counter-row'),
                children: [
                  Expanded(
                    child: Text(
                      '$unlocked de ${character.skillTree.length} desbloqueada(s)',
                      key: const ValueKey('skill-tree-counter'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  if (features.branches)
                    AbyssTitleIconButton(
                      tooltip: 'Ramos',
                      onPressed: () => _openBranches(character),
                      icon: Icons.call_split,
                    ),
                  AbyssTitleIconButton(
                    tooltip: 'Nova habilidade',
                    onPressed: () => _openEditor(character),
                    icon: Icons.add,
                  ),
                ],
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
    // 2.9.0: observa só os dados do app (ver app_state_select.dart).
    final character = _character(context.watchAppData());
    if (character == null) return const Center(child: Text('Ficha não encontrada.'));
    if (widget.embedded) return _body(character);
    return Scaffold(
      appBar: AppBar(title: Text('Árvore • ${character.name}')),
      body: _body(character),
    );
  }
}

/// 2.1.0: título da árvore ao lado do Códice. Quebra linha entre as palavras;
/// se a palavra mais larga não cabe (tela estreita com texto grande), o
/// título encolhe em vez de partir a palavra, e o Códice fica na mesma linha.
class _SkillTreeTitle extends StatelessWidget {
  final String text;
  const _SkillTreeTitle(this.text);

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.titleLarge ?? const TextStyle();
    final style = base.copyWith(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700);
    final scaler = MediaQuery.textScalerOf(context);
    final title = AbyssTabTitle(text);
    return LayoutBuilder(builder: (context, box) {
      var widest = 0.0;
      for (final word in text.split(' ')) {
        final painter = TextPainter(text: TextSpan(text: word, style: style), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)..layout();
        widest = math.max(widest, painter.width);
        painter.dispose();
      }
      widest = widest.ceilToDouble() + 1;
      if (widest <= box.maxWidth) return title;
      // Fonte menor de verdade (o layout acompanha): a escala do texto cai na
      // proporção que falta para a palavra mais larga caber.
      final fontSize = style.fontSize ?? 22;
      final current = scaler.scale(fontSize) / fontSize;
      final factor = current * (box.maxWidth / widest) * 0.98;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(factor)),
        child: title,
      );
    });
  }
}
