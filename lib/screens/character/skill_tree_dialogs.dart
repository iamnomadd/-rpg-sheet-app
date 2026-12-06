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
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Remover')),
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
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(unlocked ? Icons.lock_open_rounded : available && closer == null ? Icons.radio_button_unchecked : Icons.lock_outline),
                  const SizedBox(width: 10),
                  Expanded(child: Text(node['name']?.toString() ?? 'Habilidade', style: Theme.of(context).textTheme.titleLarge)),
                ],
              ),
              const SizedBox(height: 10),
              if (node['level'] != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('Nível ${node['level']}', style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 10),
              ],
              if (summary.isNotEmpty) Text(summary, key: const ValueKey('node-summary'), style: Theme.of(context).textTheme.labelLarge),
              if (branch != null) ...[
                const SizedBox(height: 4),
                Text('Ramo: ${branch['name'] ?? 'Ramo'}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: branchColor(branch))),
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
                Text(bonusLine, key: const ValueKey('node-bonus-line'), style: Theme.of(context).textTheme.labelLarge),
              ],
              const SizedBox(height: 10),
              Text(description.isEmpty ? 'Sem descrição.' : description),
              if (rankText.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('Agora: $rankText'),
              ],
              if (nextText.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('Próximo nível: $nextText', style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Tooltip(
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
                    ),
                  ),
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
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Excluir',
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _delete(character, node);
                    },
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Legenda da árvore (1.3.96): progressão, as três cores e, com o
  /// Aprimoramento, "Talento → Façanha → Lenda" e a explicação.
  Future<void> _showLegend(bool usesTiers) {
    final scheme = Theme.of(context).colorScheme;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Legenda'),
        content: SingleChildScrollView(
          key: const ValueKey('skill-tree-legend'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Progressão: cima → baixo', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _TreeLegendDot(color: scheme.primary, label: 'Desbloqueada'),
                  _TreeLegendDot(color: scheme.secondary, label: 'Disponível'),
                  _TreeLegendDot(color: scheme.outlineVariant, label: 'Bloqueada'),
                ],
              ),
              if (usesTiers) ...[
                const SizedBox(height: 14),
                Text('Talento → Façanha → Lenda', style: Theme.of(dialogContext).textTheme.labelMedium),
                const SizedBox(height: 4),
                Text(skillTreeRanksLegend, style: Theme.of(dialogContext).textTheme.bodySmall),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fechar')),
        ],
      ),
    );
  }
}

class _TreeLegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _TreeLegendDot({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 5),
    // 1.3.96: no diálogo "Legenda", com texto grande, o rótulo quebra em vez
    // de estourar.
    Flexible(child: Text(label, style: Theme.of(context).textTheme.labelSmall)),
  ]);
}
