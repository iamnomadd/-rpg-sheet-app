part of 'skill_tree_screen.dart';

// Cartões dos nós (inclusive o borrado de tier bloqueado), linhas da árvore e
// NoWordBreak. Movido de skill_tree_screen.dart na 1.3.104, sem mudança de
// comportamento.

class _SkillNodeCard extends StatelessWidget {
  final Map<String, dynamic> node;
  final _NodeState state;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final bool compact;

  /// Cor do ramo (vários ramos); null = cores de sempre.
  final Color? accent;

  /// Funções ligadas no sistema: o Aprimoramento traz o visual por tipo
  /// (selo e tamanho pelo nível atual).
  final bool tiers;
  final bool ranks;

  /// Linha do bônus de recurso (Pirata, 1.3.87); só no cartão normal.
  final String? bonusLine;

  /// 1.3.102: tier acima do nível do personagem (8 classes): o cartão fica
  /// borrado, com "Libera no nível N" por cima; null = liberado.
  final int? lockedLevel;

  const _SkillNodeCard({
    required this.node,
    required this.state,
    required this.icon,
    required this.onTap,
    required this.onToggle,
    this.compact = false,
    this.accent,
    this.tiers = true,
    this.ranks = true,
    this.bonusLine,
    this.lockedLevel,
  });

  @override
  Widget build(BuildContext context) {
    final card = _card(context);
    final level = lockedLevel;
    if (level == null) return card;
    // Borrado (nome e textos ilegíveis), sem toque no que está embaixo; por
    // cima, nítido, o cadeado e "Libera no nível N". Tocar só avisa.
    final color = AbyssPalette.of(context).goldLight;
    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: 'Habilidade bloqueada. Libera no nível $level',
      onTap: onTap,
      child: GestureDetector(
        key: ValueKey('skill-node-level-lock-${nodeId(node)}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(children: [
          Positioned.fill(
            child: IgnorePointer(
              // 2.0.0: o borrado fica numa camada própria.
              child: RepaintBoundary(
                child: ImageFiltered(
                  key: ValueKey('skill-node-blur-${nodeId(node)}'),
                  imageFilter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                  child: card,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.lock_outline, size: compact ? 14 : 18, color: color),
                    const SizedBox(width: 4),
                    Text('Libera no nível $level', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unlocked = state == _NodeState.unlocked;
    final available = state == _NodeState.available;
    final closed = state == _NodeState.closed;
    final borderColor = unlocked ? (accent ?? scheme.primary) : available ? (accent ?? scheme.secondary) : scheme.outlineVariant;
    final stateLabel = unlocked ? 'Desbloqueada' : available ? 'Disponível' : closed ? 'Fechada' : 'Bloqueada';
    final level = nodeShownLevel(node);
    final label = skillNodeCardLabel(node, state, ranks: ranks, bonusLine: bonusLine);
    final name = node['name']?.toString() ?? 'Habilidade';
    final tier = tiers ? nodeTier(node) : 'talento';
    final badge = tier == 'talento'
        ? null
        : Container(
            key: ValueKey('skill-node-tier-${nodeId(node)}'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(border: Border.all(color: borderColor.withValues(alpha: .8)), borderRadius: BorderRadius.circular(6)),
            child: Text(skillTreeTierLabel(nodeRank(node)), style: Theme.of(context).textTheme.labelSmall?.copyWith(color: borderColor, fontSize: 10)),
          );

    Widget frame(Widget content, double radius) {
      // Talento: o cartão de sempre. Façanha: borda dupla. Lenda: borda dupla
      // na cor dourada da paleta e brilho suave estático (sem animação).
      final outerWidth = tier == 'lenda' ? 2.5 : (unlocked ? 2.0 : 1.0);
      Widget card = Material(
        color: Theme.of(context).cardTheme.color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: borderColor.withValues(alpha: unlocked ? .9 : .55), width: outerWidth),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: tier == 'talento'
              ? content
              : Container(
                  margin: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius - 3),
                    border: Border.all(
                      color: (tier == 'lenda' ? AbyssPalette.of(context).goldLight : borderColor).withValues(alpha: unlocked ? .75 : .4),
                    ),
                  ),
                  child: content,
                ),
        ),
      );
      if (tier == 'lenda') {
        card = DecoratedBox(
          key: ValueKey('skill-node-lenda-${nodeId(node)}'),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [BoxShadow(color: (accent ?? AbyssPalette.of(context).gold).withValues(alpha: unlocked ? .35 : .15), blurRadius: 12)],
          ),
          child: card,
        );
      }
      // Fechada pela escolha: aparência apagada.
      return closed ? Opacity(opacity: .5, child: card) : card;
    }

    if (compact) {
      // Cartão estreito (várias colunas): sem cadeado; desbloquear/bloquear
      // fica na folha de detalhes que abre ao tocar.
      final small = skillNodeCompactLabel(node, ranks: ranks);
      // 1.3.88: linha curta do bônus (o cálculo de altura garante o espaço).
      final bonusShort = nodeStatBonusShort(node);
      return Semantics(
        container: true,
        button: true,
        excludeSemantics: true,
        label: level == null ? '$name, $stateLabel' : '$name, nível $level, $stateLabel',
        onTap: onTap,
        child: frame(
          Padding(
            padding: const EdgeInsets.fromLTRB(5, 6, 5, 5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (badge != null) ...[badge, const SizedBox(height: 2)],
                Icon(skillNodeIcon(node, icon), color: borderColor, size: 18),
                const SizedBox(height: 3),
                Flexible(
                  child: NoWordBreak(
                    text: name,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11, height: 1.15),
                    builder: (style) => Text(name, maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: style),
                  ),
                ),
                if (small != null) ...[
                  const SizedBox(height: 2),
                  NoWordBreak(
                    text: small,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: borderColor, fontSize: 10),
                    builder: (style) => Text(small, style: style),
                  ),
                ],
                if (bonusShort != null) ...[
                  const SizedBox(height: 2),
                  NoWordBreak(
                    text: bonusShort,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: borderColor, fontSize: 10),
                    builder: (style) => Text(bonusShort, key: ValueKey('skill-node-bonus-${nodeId(node)}'), textAlign: TextAlign.center, style: style),
                  ),
                ],
              ],
            ),
          ),
          14,
        ),
      );
    }

    return frame(
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 7),
        child: Row(
          children: [
            Icon(skillNodeIcon(node, icon), color: borderColor, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (badge != null) ...[badge, const SizedBox(height: 3)],
                  Flexible(
                    child: NoWordBreak(
                      text: name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      builder: (style) => Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: style),
                    ),
                  ),
                  const SizedBox(height: 2),
                  NoWordBreak(
                    text: label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: borderColor),
                    builder: (style) => Text(label, style: style),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              // 1.3.101: o ramo "Início" das 8 classes não pode ser bloqueado.
              tooltip: lockedLevel != null ? 'Libera no nível $lockedLevel' : unlocked && nodeIsStartUnlocked(node) ? skillTreeStartNodeHint : unlocked ? (ranks && nodeMaxRank(node) > 1 ? 'Aprimorar ou reduzir' : 'Bloquear') : available ? 'Desbloquear' : closed ? 'Fechada pela escolha' : 'Requer pré-requisito',
              // 1.3.102: bloqueado pelo nível: aumentar desabilitado.
              onPressed: lockedLevel != null || (unlocked && nodeIsStartUnlocked(node)) ? null : unlocked || available ? onToggle : (closed ? onTap : null),
              icon: Icon(unlocked ? Icons.lock_open_rounded : Icons.lock_outline, size: 18),
            ),
          ],
        ),
      ),
      16,
    );
  }
}

class _SkillTreePainter extends CustomPainter {
  final List<Map<String, dynamic>> nodes;
  final Map<String, Offset> positions;
  final Map<String, double> heights;
  final Map<String, _NodeState> states;
  final double nodeWidth;
  final double nodeHeight;
  final Color activeColor;
  final Color availableColor;
  final Color lockedColor;
  final Color orColor;
  final bool showExclusive;

  /// Cópia do que o desenho usa, tirada ao criar o pintor (2.0.0): os nós
  /// podem ser alterados no lugar depois, então a comparação não depende
  /// deles.
  final List<String> _nodeLines;
  final Map<String, Offset> _positionsAt;
  final Map<String, double> _heightsAt;
  final Map<String, _NodeState> _statesAt;

  _SkillTreePainter({
    required this.nodes,
    required this.positions,
    required this.heights,
    required this.states,
    required this.nodeWidth,
    required this.nodeHeight,
    required this.activeColor,
    required this.availableColor,
    required this.lockedColor,
    required this.orColor,
    this.showExclusive = true,
  })  : _nodeLines = [for (final node in nodes) '${nodeId(node)}\u0000${node['parentId'] ?? ''}\u0000${nodeGroup(node)}'],
        _positionsAt = Map.of(positions),
        _heightsAt = Map.of(heights),
        _statesAt = Map.of(states);

  double _height(String id) => heights[id] ?? nodeHeight;

  @override
  void paint(Canvas canvas, Size size) {
    for (final node in nodes) {
      final id = node['id']?.toString() ?? '';
      final parentId = (node['parentId'] ?? '').toString();
      if (parentId.isEmpty) continue;
      final parent = positions[parentId];
      final child = positions[id];
      if (parent == null || child == null) continue;

      final state = states[id] ?? _NodeState.locked;
      final color = state == _NodeState.unlocked
          ? activeColor
          : state == _NodeState.available
              ? availableColor
              : lockedColor;
      final paint = Paint()
        ..color = color.withValues(alpha: state == _NodeState.locked || state == _NodeState.closed ? .38 : .75)
        ..strokeWidth = state == _NodeState.unlocked ? 3 : 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      final start = Offset(parent.dx + nodeWidth / 2, parent.dy + _height(parentId));
      final end = Offset(child.dx + nodeWidth / 2, child.dy);
      final middleY = (start.dy + end.dy) / 2;
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(start.dx, middleY, end.dx, middleY, end.dx, end.dy);
      canvas.drawPath(path, paint);
    }

    // Escolha exclusiva: um "OU" discreto entre os nós do mesmo grupo.
    if (!showExclusive) return;
    final groups = <String, List<String>>{};
    for (final node in nodes) {
      final group = nodeGroup(node);
      final id = nodeId(node);
      if (group.isNotEmpty && positions.containsKey(id)) groups.putIfAbsent(group, () => []).add(id);
    }
    final dash = Paint()
      ..color = orColor.withValues(alpha: .5)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final ids in groups.values) {
      ids.sort((a, b) => positions[a]!.dx.compareTo(positions[b]!.dx));
      for (var i = 0; i + 1 < ids.length; i++) {
        final a = positions[ids[i]]!;
        final b = positions[ids[i + 1]]!;
        final from = Offset(a.dx + nodeWidth / 2, a.dy + _height(ids[i]) + 6);
        final to = Offset(b.dx + nodeWidth / 2, b.dy + _height(ids[i + 1]) + 6);
        final distance = (to - from).distance;
        final steps = (distance / 6).floor();
        for (var s = 0; s < steps; s += 2) {
          canvas.drawLine(Offset.lerp(from, to, s / steps)!, Offset.lerp(from, to, math.min(1.0, (s + 1) / steps))!, dash);
        }
        final painter = TextPainter(
          text: TextSpan(text: 'OU', style: TextStyle(color: orColor, fontSize: 9, fontWeight: FontWeight.w700)),
          textDirection: TextDirection.ltr,
        )..layout();
        final mid = Offset.lerp(from, to, .5)!;
        painter.paint(canvas, mid - Offset(painter.width / 2, -1));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SkillTreePainter oldDelegate) =>
      // 2.0.0: só quando algo desenhado mudou (nós, posições, alturas,
      // estados, cores, tamanho dos cartões ou o "OU").
      !listEquals(_nodeLines, oldDelegate._nodeLines) ||
      !mapEquals(_positionsAt, oldDelegate._positionsAt) ||
      !mapEquals(_heightsAt, oldDelegate._heightsAt) ||
      !mapEquals(_statesAt, oldDelegate._statesAt) ||
      nodeWidth != oldDelegate.nodeWidth ||
      nodeHeight != oldDelegate.nodeHeight ||
      activeColor != oldDelegate.activeColor ||
      availableColor != oldDelegate.availableColor ||
      lockedColor != oldDelegate.lockedColor ||
      orColor != oldDelegate.orColor ||
      showExclusive != oldDelegate.showExclusive;
}

/// Texto que nunca parte uma palavra no meio (1.3.92): se a maior palavra
/// não couber na largura, a fonte diminui até ela caber inteira; senão o
/// texto fica como está (e quebra só entre palavras). [builder] monta o Text
/// com o estilo final (a key fica no próprio Text).
class NoWordBreak extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final Widget Function(TextStyle? style) builder;

  const NoWordBreak({super.key, required this.text, required this.style, required this.builder});

  /// Fator (≤ 1) do tamanho da fonte para a maior palavra de [text] caber
  /// em [maxWidth]. A escala de texto do sistema pode não ser linear (fontes
  /// pequenas crescem proporcionalmente mais), então mede de novo com o
  /// tamanho reduzido até caber.
  static double fitFactor(BuildContext context, String text, TextStyle? style, double maxWidth) {
    if (!maxWidth.isFinite || maxWidth <= 0) return 1;
    final base = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    final fontSize = base.fontSize ?? 14;
    final words = [for (final w in text.split(RegExp(r'\s+'))) if (w.isNotEmpty) w];
    double widest(double factor) {
      var result = 0.0;
      for (final word in words) {
        final painter = TextPainter(text: TextSpan(text: word, style: base.copyWith(fontSize: fontSize * factor)), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)..layout();
        result = math.max(result, painter.width);
        painter.dispose();
      }
      return result;
    }

    var width = widest(1);
    if (width <= maxWidth) return 1;
    var factor = 1.0;
    for (var i = 0; i < 8 && width > maxWidth; i++) {
      factor *= (maxWidth / width) * .98;
      width = widest(factor);
    }
    return factor;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final factor = fitFactor(context, text, style, constraints.maxWidth);
      if (factor >= 1) return builder(style);
      final base = DefaultTextStyle.of(context).style.merge(style);
      return builder((style ?? const TextStyle()).copyWith(fontSize: (base.fontSize ?? 14) * factor));
    });
  }
}
