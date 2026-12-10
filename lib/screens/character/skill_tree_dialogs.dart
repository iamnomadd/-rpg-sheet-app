part of 'skill_tree_screen.dart';

// Diálogos da árvore: reduzir (confirmação), detalhe do nó e legenda "?".
// Movido de skill_tree_screen.dart na 1.3.104, sem mudança de comportamento.

extension _SkillTreeDialogs on _SkillTreeScreenState {
  /// Reduzir (−1). No nível 0 volta a ficar bloqueada; se a habilidade veio da
  /// árvore, pergunta se remove também.
  Future<void> _lower(Character character, Map<String, dynamic> node) async {
    final system = _system(character);
    final features = SkillTreeFeatures.of(system);
    final block = nodeLowerBlock(character, node, system: system);
    if (block != null) {
      _message(block);
      return;
    }
    // Sem Aprimoramento, reduzir é bloquear (vai a 0); o nível salvo some só aí.
    final next = nodeLoweredRank(node, system);
    var removeAbility = false;
    // 1.3.101: nas 8 classes, voltar a 0 tira a habilidade (sem perguntar).
    if (next == 0 && nodeIsClassTree(node)) {
      removeAbility = linkedAbilityName(character, node) != null;
    } else if (next == 0 && features.abilityLink) {
      final linked = linkedAbilityName(character, node);
      if (linked != null) {
        final answer = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            actionsOverflowDirection: VerticalDirection.up,
            title: const Text('Remover a habilidade?'),
            content: Text('Remover também a habilidade $linked das Habilidades?'),
            actions: [
              OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Manter')),
              DangerButton(onPressed: () => Navigator.pop(dialogContext, true), label: 'Remover'),
            ],
          ),
        );
        if (answer == null || !mounted) return;
        removeAbility = answer;
      }
    }
    setNodeRank(node, next);
    syncNodeStatBonus(character, node);
    if (removeAbility) {
      removeNodeAbility(character, node);
    } else if (next > 0 && features.abilityLink) {
      refreshNodeAbilityDescription(character, node);
    }
    await _save(character);
  }

  Future<void> _showNode(Character character, Map<String, dynamic> node) async {
    // 1.3.102: tier acima do nível do personagem: o detalhe não abre.
    if (nodeLockedByLevel(character, node)) {
      _message('${nodeLevelLockText(node)}.');
      return;
    }
    final description = node['description']?.toString().trim() ?? '';
    final system = _system(character);
    final features = SkillTreeFeatures.of(system);
    final rank = nodeRank(node);
    // Sem Aprimoramento: só Desbloquear/Bloquear (o nível salvo fica guardado);
    // nós com bônus de recurso (Pirata, 1.3.87) sobem até 3 mesmo assim.
    final ranks = nodeUsesRanks(node, features);
    final maxRank = nodeMaxRankFor(node, features);
    final bonusLine = nodeStatBonusLine(character, node);
    final unlocked = rank > 0;
    final available = _isAvailable(character, node);
    final closer = nodeUsesExclusive(node, features) ? nodeClosedBy(character, node) : null;
    final requirement = nodeRequirement(system, character, node);
    final block = nodeRaiseBlock(system, character, node);
    final children = nodeChildren(character, node).map(nodeName).toList();
    final branch = features.branches ? nodeBranch(character, node) : null;
    // 1.3.78: "Talento • próximo: Façanha", "Façanha • próximo: Lenda",
    // "Lenda • nível máximo" (o tipo é o nível atual).
    final summary = [
      if (ranks && rank > 0) skillTreeTierLabel(rank),
      if (ranks && rank > 0) rank < maxRank ? 'próximo: ${skillTreeTierLabel(rank + 1)}' : 'nível máximo',
      if (children.isNotEmpty) 'Desbloqueia: ${children.join(', ')}',
    ].join(' • ');
    final rankText = ranks ? nodeRankText(node, rank) : '';
    final nextText = ranks && rank < maxRank ? nodeRankText(node, rank + 1) : '';
    final canRaise = rank < maxRank;
    // 1.3.101: o ramo "Início" das 8 classes não pode ser bloqueado.
    final locked = !canRaise && nodeIsStartUnlocked(node);
    final primaryLabel = canRaise ? (rank == 0 ? 'Desbloquear' : 'Aprimorar para ${skillTreeTierLabel(rank + 1)}') : (maxRank == 1 ? 'Bloquear' : 'Reduzir');
    final error = Theme.of(context).colorScheme.error;
    final palette = AbyssPalette.of(context);
    final accent = branch == null ? palette.gold : branchColor(branch);
    final textTheme = Theme.of(context).textTheme;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      // 2.0.4: em tela larga, a largura máxima dos diálogos.
      constraints: detailPanelConstraints,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey('node-details'),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 2.0.4: nome em Cinzel, o ramo logo abaixo e o cadeado à direita.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      DetailPanelTitle(node['name']?.toString() ?? 'Habilidade'),
                      if (branch != null) ...[
                        const SizedBox(height: 2),
                        Text('Ramo: ${branch['name'] ?? 'Ramo'}', style: textTheme.bodySmall?.copyWith(color: branchColor(branch))),
                      ],
                    ]),
                  ),
                  const SizedBox(width: 10),
                  // 2.5.0: círculo de estado, selo de nível e faixa da descrição
                  // na cor do ramo (sem ramo, a do tema).
                  Icon(unlocked ? Icons.lock_open_rounded : available && closer == null ? Icons.radio_button_unchecked : Icons.lock_outline, key: const ValueKey('node-state-icon'), color: accent),
                ],
              ),
              if (node['level'] != null) ...[
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerLeft, child: DetailChip('Nível ${node['level']}', key: const ValueKey('node-level-chip'), color: branch == null ? null : accent)),
              ],
              if (ranks) ...[
                const SizedBox(height: 12),
                _NodeRankTrack(rank: rank, maxRank: maxRank),
              ],
              if (summary.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(summary, key: const ValueKey('node-summary'), style: textTheme.labelLarge),
              ],
              if (closer != null) ...[
                const SizedBox(height: 6),
                Text('Fechado porque você escolheu: ${nodeName(closer)}', style: TextStyle(color: error)),
              ],
              if (requirement != null) ...[
                const SizedBox(height: 6),
                Text(requirementText(requirement), style: requirement.have < requirement.need ? TextStyle(color: error) : null),
              ],
              if (canRaise && closer == null && !available) ...[
                const SizedBox(height: 6),
                Text(block ?? '', style: TextStyle(color: error)),
              ],
              if (bonusLine != null) ...[
                const SizedBox(height: 6),
                Text(bonusLine, key: const ValueKey('node-bonus-line'), style: textTheme.labelLarge),
              ],
              const SizedBox(height: 12),
              DetailDescription(key: const ValueKey('node-description'), color: branch == null ? null : accent, child: Text(description.isEmpty ? 'Sem descrição.' : description, style: TextStyle(color: description.isEmpty ? palette.creamMuted : palette.cream))),
              // 2.0.4: "Agora" e "Próximo nível" lado a lado (no nível máximo, só "Agora").
              if (rankText.isNotEmpty || nextText.isNotEmpty) ...[
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (rankText.isNotEmpty) Expanded(child: _NodeRankBlock(key: const ValueKey('node-now'), label: 'Agora', text: rankText)),
                      if (rankText.isNotEmpty && nextText.isNotEmpty) const SizedBox(width: 8),
                      if (nextText.isNotEmpty) Expanded(child: _NodeRankBlock(key: const ValueKey('node-next'), label: 'Próximo nível', text: nextText, next: true)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              // 2.0.4: em tela estreita, o botão principal fica numa linha só e
              // os outros embaixo, à direita (em 320 px não cabiam numa linha).
              LayoutBuilder(builder: (_, constraints) {
                final primary = Tooltip(
                      message: locked ? skillTreeStartNodeHint : '',
                      child: FilledButton.icon(
                      key: const ValueKey('node-primary-action'),
                      onPressed: locked
                          ? null
                          : canRaise
                          ? (block == null
                              ? () {
                                  Navigator.pop(sheetContext);
                                  _raise(character, node);
                                }
                              : null)
                          : () {
                              Navigator.pop(sheetContext);
                              _lower(character, node);
                            },
                      icon: Icon(canRaise ? (rank == 0 ? Icons.lock_open_outlined : Icons.arrow_upward) : (maxRank == 1 ? Icons.lock_outline : Icons.arrow_downward)),
                      label: Text(primaryLabel),
                    ),
                    );
                final others = <Widget>[
                  if (canRaise && rank > 0) ...[
                    const SizedBox(width: 6),
                    OutlinedButton(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _lower(character, node);
                      },
                      child: const Text('Reduzir'),
                    ),
                  ],
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Editar',
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _openEditor(character, node: node);
                    },
                    icon: const EditIcon(),
                  ),
                  IconButton(
                    tooltip: 'Excluir',
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _delete(character, node);
                    },
                    icon: const DeleteIcon(),
                  ),
                ];
                if (constraints.maxWidth >= 380) return Row(children: [Expanded(child: primary), ...others]);
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  primary,
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: others),
                ]);
              }),
            ],
          ),
        ),
      ),
    );
  }

  /// 2.5.0: Codex da árvore em 3 caixas (Ramos, Estados e Aprimoramento);
  /// ver [_showSkillTreeCodex].
  Future<void> _showCodex(Character character, bool usesTiers, SkillTreeFeatures features) => _showSkillTreeCodex(
        context,
        branches: features.branches ? character.skillTreeBranches : const <Map<String, dynamic>>[],
        ranks: usesTiers,
      );
}

/// 2.0.4: trilha dos níveis do nó (Talento → Façanha → Lenda): os já
/// alcançados em destaque, o atual marcado e os seguintes apagados.
class _NodeRankTrack extends StatelessWidget {
  final int rank;
  final int maxRank;

  const _NodeRankTrack({required this.rank, required this.maxRank});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final style = Theme.of(context).textTheme.labelMedium;
    return Wrap(
      key: const ValueKey('node-rank-track'),
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: [
        for (var level = 1; level <= maxRank; level++) ...[
          if (level > 1) Icon(Icons.chevron_right, size: 16, color: level <= rank ? palette.goldLine : palette.goldDim),
          Container(
            key: ValueKey('node-rank-step-$level'),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: level == rank ? palette.gold.withValues(alpha: .22) : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: level <= rank ? palette.goldLine : palette.goldDim.withValues(alpha: .6), width: level == rank ? 1.5 : 1),
            ),
            child: Text(
              skillTreeTierLabel(level),
              style: style?.copyWith(
                fontWeight: level == rank ? FontWeight.w800 : FontWeight.w600,
                color: level <= rank ? palette.goldLight : palette.creamMuted.withValues(alpha: .55),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 2.0.4: bloco "Agora" / "Próximo nível" (o próximo, mais apagado). O texto
/// continua "Agora: …" / "Próximo nível: …".
class _NodeRankBlock extends StatelessWidget {
  final String label;
  final String text;
  final bool next;

  const _NodeRankBlock({super.key, required this.label, required this.text, this.next = false});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
      decoration: BoxDecoration(
        color: next ? Colors.transparent : palette.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: next ? palette.goldDim.withValues(alpha: .7) : palette.goldLine.withValues(alpha: .7)),
      ),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: '$label: ', style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800, color: next ? palette.creamMuted : palette.goldLight)),
          TextSpan(text: text),
        ]),
        style: (next ? textTheme.bodySmall : textTheme.bodyMedium)?.copyWith(color: next ? palette.creamMuted : palette.cream),
      ),
    );
  }
}
