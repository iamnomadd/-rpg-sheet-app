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

  /// 2.0.5: arte da habilidade ligada ao nó (null = ícone de sempre).
  final String? artPath;
  final String themeId;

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
    this.artPath,
    this.themeId = '',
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
    final palette = AbyssPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final unlocked = state == _NodeState.unlocked;
    final available = state == _NodeState.available;
    final closed = state == _NodeState.closed;
    // 2.0.5: fechada (pela escolha) e bloqueada (pré-requisito) têm o mesmo
    // visual: fundo um pouco mais escuro, borda apagada e cadeado pequeno.
    final shut = !unlocked && !available;
    final borderColor = unlocked ? (accent ?? scheme.primary) : available ? (accent ?? scheme.secondary) : scheme.outlineVariant;
    final markColor = accent ?? scheme.primary;
    final stateLabel = unlocked ? 'Desbloqueada' : available ? 'Disponível' : closed ? 'Fechada' : 'Bloqueada';
    final level = nodeShownLevel(node);
    final name = node['name']?.toString() ?? 'Habilidade';
    final tier = tiers ? nodeTier(node) : 'talento';
    final sealText = skillNodeSealText(node);
    final rank = nodeRank(node), maxRank = nodeMaxRank(node);
    final semanticsLabel = [
      name,
      if (level != null) 'nível $level',
      stateLabel,
      if (ranks) 'aprimoramento $rank de $maxRank',
    ].join(', ');
    final badge = tier == 'talento'
        ? null
        : Container(
            key: ValueKey('skill-node-tier-${nodeId(node)}'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(border: Border.all(color: borderColor.withValues(alpha: .8)), borderRadius: BorderRadius.circular(6)),
            child: Text(skillTreeTierLabel(rank), style: textTheme.labelSmall?.copyWith(color: borderColor, fontSize: 10)),
          );

    // Selo do tier (I, II, III…) e, se fechada/bloqueada, o cadeado ao lado.
    final sealColor = shut ? palette.creamMuted : palette.goldLight;
    final lockTooltip = closed ? 'Fechada pela escolha' : 'Requer pré-requisito';
    final corner = sealText == null && !shut
        ? null
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (shut)
              Tooltip(
                message: lockTooltip,
                child: Icon(Icons.lock_outline, key: ValueKey('skill-node-lock-${nodeId(node)}'), size: 12, color: palette.creamMuted),
              ),
            if (shut && sealText != null) const SizedBox(width: 3),
            if (sealText != null)
              Container(
                key: ValueKey('skill-node-seal-${nodeId(node)}'),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: palette.bar.withValues(alpha: .6),
                  border: Border.all(color: palette.goldLine.withValues(alpha: shut ? .5 : .9)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(sealText, style: textTheme.labelSmall?.copyWith(color: sealColor, fontSize: 9, fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, height: 1.1)),
              ),
          ]);

    // Marcadores do aprimoramento (●●○): só nos nós com níveis.
    Widget? markers() => !ranks
        ? null
        : Row(
            key: ValueKey('skill-node-ranks-${nodeId(node)}'),
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < maxRank; i++)
                Container(
                  key: ValueKey('skill-node-rank-dot-${nodeId(node)}-$i-${i < rank ? 'on' : 'off'}'),
                  width: _skillNodeDot,
                  height: _skillNodeDot,
                  margin: EdgeInsets.only(right: i + 1 < maxRank ? 3 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < rank ? markColor : Colors.transparent,
                    border: Border.all(color: i < rank ? markColor : palette.creamMuted.withValues(alpha: .7)),
                  ),
                ),
            ],
          );

    // Medalhão do ícone: a arte da habilidade ligada (a mesma de Em Cena e
    // Habilidades) ou o ícone de sempre; apagado no cartão fechado.
    Widget medallion(double diameter, double iconSize) {
      final fallback = Icon(skillNodeIcon(node, icon), color: borderColor, size: iconSize);
      return Container(
        key: ValueKey('skill-node-medallion-${nodeId(node)}'),
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.bar.withValues(alpha: .5),
          border: Border.all(color: palette.goldLine.withValues(alpha: shut ? .45 : .9)),
        ),
        alignment: Alignment.center,
        child: Opacity(
          opacity: shut ? .5 : 1,
          child: artPath == null
              ? fallback
              : ActionIconSlot(themeId: themeId, artPath: artPath, size: diameter - 10, fallback: fallback),
        ),
      );
    }

    Widget frame(Widget content, double radius) {
      // Talento: o cartão de sempre. Façanha: borda dupla. Lenda: borda dupla
      // na cor dourada da paleta e brilho suave estático (sem animação).
      final outerWidth = tier == 'lenda' ? 2.5 : (unlocked ? 2.0 : 1.0);
      final cardColor = Theme.of(context).cardTheme.color ?? palette.card;
      Widget card = Material(
        color: shut ? Color.alphaBlend(Colors.black.withValues(alpha: .28), cardColor) : cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: borderColor.withValues(alpha: unlocked ? .9 : shut ? .4 : .55), width: outerWidth),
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
                      color: (tier == 'lenda' ? palette.goldLight : borderColor).withValues(alpha: unlocked ? .75 : .4),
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
            boxShadow: [BoxShadow(color: (accent ?? palette.gold).withValues(alpha: unlocked ? .35 : .15), blurRadius: 12)],
          ),
          child: card,
        );
      }
      return card;
    }

    final nameColor = shut ? palette.cream.withValues(alpha: .85) : null;
    final dots = markers();

    if (compact) {
      // Cartão estreito (várias colunas): sem botão; desbloquear/bloquear
      // fica na folha de detalhes que abre ao tocar.
      // 1.3.88: linha curta do bônus (o cálculo de altura garante o espaço).
      final bonusShort = nodeStatBonusShort(node);
      return Semantics(
        container: true,
        button: true,
        excludeSemantics: true,
        label: semanticsLabel,
        onTap: onTap,
        child: frame(
          Padding(
            padding: const EdgeInsets.fromLTRB(5, 6, 5, 5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (badge != null) ...[badge, const SizedBox(height: 2)],
                if (corner != null) ...[FittedBox(fit: BoxFit.scaleDown, child: corner), const SizedBox(height: 2)],
                medallion(_skillNodeCompactMedallion, 18),
                const SizedBox(height: 3),
                Flexible(
                  child: NoWordBreak(
                    text: name,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, height: 1.15, color: nameColor),
                    builder: (style) => Text(name, maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: style),
                  ),
                ),
                if (dots != null) ...[const SizedBox(height: 2), dots],
                if (bonusShort != null) ...[
                  const SizedBox(height: 2),
                  NoWordBreak(
                    text: bonusShort,
                    style: textTheme.labelSmall?.copyWith(color: borderColor, fontSize: 10),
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

    final line = bonusLine;
    return Semantics(
      container: true,
      label: semanticsLabel,
      child: frame(
        Stack(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, _skillNodePadTop, 4, _skillNodePadBottom),
            child: Row(
              children: [
                ExcludeSemantics(child: medallion(_skillNodeMedallion, 24)),
                const SizedBox(width: 8),
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (badge != null) ...[badge, const SizedBox(height: 3)],
                        Flexible(
                          child: NoWordBreak(
                            text: name,
                            style: TextStyle(fontWeight: FontWeight.w700, color: nameColor),
                            builder: (style) => Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: style),
                          ),
                        ),
                        if (dots != null) ...[const SizedBox(height: 4), dots],
                        if (line != null) ...[
                          const SizedBox(height: 2),
                          NoWordBreak(
                            text: line,
                            style: textTheme.labelSmall?.copyWith(color: borderColor),
                            builder: (style) => Text(line, style: style),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // 2.0.5: o botão só nas desbloqueadas e disponíveis (check e
                // "+"); fechada/bloqueada mostra só o cadeado junto ao selo.
                if (shut)
                  const SizedBox(width: _skillNodeButton)
                else
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    // 1.3.101: o ramo "Início" das 8 classes não pode ser bloqueado.
                    tooltip: lockedLevel != null ? 'Libera no nível $lockedLevel' : unlocked && nodeIsStartUnlocked(node) ? skillTreeStartNodeHint : unlocked ? (ranks && maxRank > 1 ? 'Aprimorar ou reduzir' : 'Bloquear') : 'Desbloquear',
                    // 1.3.102: bloqueado pelo nível: aumentar desabilitado.
                    onPressed: lockedLevel != null || (unlocked && nodeIsStartUnlocked(node)) ? null : onToggle,
                    icon: Icon(unlocked ? Icons.check_circle_outline : Icons.add_circle_outline, size: 18, color: unlocked ? markColor : null),
                  ),
              ],
            ),
          ),
          if (corner != null)
            Positioned(
              top: 4,
              right: 5,
              child: ExcludeSemantics(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _skillNodeButton + 4),
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topRight, child: corner),
                ),
              ),
            ),
        ]),
        16,
      ),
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
