part of 'skill_tree_screen.dart';

// Cartões dos nós (inclusive o borrado de tier bloqueado), cabeçalho dos
// tiers (2.0.6), linhas da árvore e NoWordBreak.

class _SkillNodeCard extends StatelessWidget {
  final Map<String, dynamic> node;
  final _NodeState state;
  /// 2.0.6: ícone em silhueta ([skillNodeSilhouette]).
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

  /// Linha do bônus de recurso (Pirata, 1.3.87) no cartão normal; no
  /// compacto, a versão curta ([nodeStatBonusShort]).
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
    final palette = AbyssPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final unlocked = state == _NodeState.unlocked;
    final available = state == _NodeState.available;
    final closed = state == _NodeState.closed;
    // Fechada (pela escolha) e bloqueada (pré-requisito): o mesmo visual.
    final shut = !unlocked && !available;
    final branchColor = accent ?? scheme.primary;
    final borderColor = shut ? scheme.outlineVariant : branchColor;
    final stateLabel = unlocked ? 'Desbloqueada' : available ? 'Disponível' : closed ? 'Fechada' : 'Bloqueada';
    final level = nodeShownLevel(node);
    final name = node['name']?.toString() ?? 'Habilidade';
    final description = skillNodeShortDescription(node);
    final tier = tiers ? nodeTier(node) : 'talento';
    final tierText = skillNodeSealText(node);
    final rank = nodeRank(node), maxRank = nodeMaxRank(node);
    final bonusShort = compact ? nodeStatBonusShort(node) : bonusLine;
    final semanticsLabel = [
      name,
      if (level != null) 'nível $level',
      stateLabel,
      if (tierText != null) 'tier $tierText',
      if (ranks) 'aprimoramento $rank de $maxRank',
    ].join(', ');
    final pad = compact ? _skillNodeCompactPad : _skillNodePad;
    final iconSize = compact ? _skillNodeCompactIcon : _skillNodeIcon;
    final smallStyle = textTheme.labelSmall?.copyWith(fontSize: 10);

    final badge = tier == 'talento'
        ? null
        : Container(
            key: ValueKey('skill-node-tier-${nodeId(node)}'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(border: Border.all(color: borderColor.withValues(alpha: .8)), borderRadius: BorderRadius.circular(6)),
            child: Text(skillTreeTierLabel(rank), style: smallStyle?.copyWith(color: borderColor)),
          );

    // Ícone em silhueta; fechada/bloqueada: cinza apagado e cadeado no canto.
    final grey = palette.creamMuted.withValues(alpha: .6);
    final iconWidget = SizedBox(
      key: ValueKey('skill-node-icon-${nodeId(node)}'),
      width: iconSize + 8,
      height: iconSize,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Icon(icon, size: iconSize, color: shut ? grey : branchColor),
        if (shut)
          Positioned(
            right: 0,
            bottom: -2,
            child: Tooltip(
              message: closed ? 'Fechada pela escolha' : 'Requer pré-requisito',
              child: Icon(Icons.lock_outline, key: ValueKey('skill-node-lock-${nodeId(node)}'), size: compact ? 11 : 13, color: palette.creamMuted),
            ),
          ),
      ]),
    );

    // Marcadores do aprimoramento (●●○): só nos nós com níveis.
    final dots = !ranks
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
                    color: i < rank ? branchColor : Colors.transparent,
                    border: Border.all(color: i < rank ? branchColor : palette.creamMuted.withValues(alpha: .7)),
                  ),
                ),
            ],
          );

    // "+ Disponível": desbloqueia direto (o botão rápido da 2.0.5).
    final availableChip = !available
        ? null
        : Tooltip(
            message: 'Desbloquear',
            child: Semantics(
              button: true,
              label: 'Desbloquear',
              excludeSemantics: true,
              child: InkWell(
                key: ValueKey('skill-node-available-${nodeId(node)}'),
                borderRadius: BorderRadius.circular(6),
                onTap: lockedLevel != null ? null : onToggle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  // Uma linha só; em cartão estreito com texto grande, encolhe.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('+ Disponível', maxLines: 1, style: smallStyle?.copyWith(color: branchColor, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          );

    final cardColor = Theme.of(context).cardTheme.color ?? palette.card;
    final radius = compact ? 14.0 : 16.0;
    final content = Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (badge != null) ...[badge, const SizedBox(height: 3)],
          ExcludeSemantics(child: iconWidget),
          const SizedBox(height: 4),
          Flexible(
            child: ExcludeSemantics(
              child: NoWordBreak(
                text: name,
                style: _skillNodeNameStyle(compact).copyWith(color: shut ? palette.cream : null),
                builder: (style) => Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: style),
              ),
            ),
          ),
          if (description != null) ...[
            const SizedBox(height: 2),
            ExcludeSemantics(
              child: Text(
                description,
                key: ValueKey('skill-node-desc-${nodeId(node)}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: smallStyle?.copyWith(color: palette.creamMuted),
              ),
            ),
          ],
          if (dots != null) ...[const SizedBox(height: 4), dots],
          if (bonusShort != null) ...[
            const SizedBox(height: 2),
            NoWordBreak(
              text: bonusShort,
              style: smallStyle?.copyWith(color: borderColor),
              builder: (style) => Text(bonusShort, key: ValueKey('skill-node-bonus-${nodeId(node)}'), textAlign: TextAlign.center, style: style),
            ),
          ],
          if (availableChip != null) ...[const SizedBox(height: 2), availableChip],
        ],
      ),
    );

    // Talento: o cartão de sempre. Façanha: borda dupla. Lenda: borda dupla
    // na cor dourada da paleta e brilho suave estático (sem animação).
    final outerWidth = tier == 'lenda' ? 2.5 : (unlocked ? 2.0 : 1.0);
    Widget card = Material(
      color: shut ? Color.alphaBlend(Colors.black.withValues(alpha: .28), cardColor) : cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        // Disponível: a borda é tracejada (desenhada por cima).
        side: available ? BorderSide.none : BorderSide(color: borderColor.withValues(alpha: unlocked ? .9 : .4), width: outerWidth),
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
                  border: Border.all(color: (tier == 'lenda' ? palette.goldLight : borderColor).withValues(alpha: unlocked ? .75 : .4)),
                ),
                child: content,
              ),
      ),
    );
    if (available) {
      card = CustomPaint(
        key: ValueKey('skill-node-dashed-${nodeId(node)}'),
        foregroundPainter: _DashedBorderPainter(color: branchColor.withValues(alpha: .85), radius: radius, width: tier == 'lenda' ? 2.5 : 1.5),
        child: card,
      );
    }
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
    return Semantics(container: true, label: semanticsLabel, onTap: onTap, child: card);
  }
}

/// Estilo do nome no cartão (2.0.6: o mesmo para a medição da altura).
TextStyle _skillNodeNameStyle(bool compact) =>
    compact ? const TextStyle(fontWeight: FontWeight.w700, fontSize: 11, height: 1.15) : const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, height: 1.2);

/// Linha curta da descrição do cartão (a primeira linha da descrição do
/// nó; o corte com "…" fica no Text); null sem descrição.
String? skillNodeShortDescription(Map<String, dynamic> node) {
  final text = (node['description']?.toString() ?? '').trim();
  if (text.isEmpty) return null;
  return text.split('\n').first.trim();
}

/// Borda tracejada do cartão disponível (desenho estático).
class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double width;

  const _DashedBorderPainter({required this.color, required this.radius, required this.width});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 5, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) => color != oldDelegate.color || radius != oldDelegate.radius || width != oldDelegate.width;
}

/// 2.0.6: cabeçalho do tier: círculo com o algarismo romano + "TIER N" em
/// Cinzel pequena, dourado, e uma linha fina até a borda. Tier ainda não
/// liberado: apagado.
class _SkillTreeTierHeaderView extends StatelessWidget {
  final int tier;
  final bool released;

  const _SkillTreeTierHeaderView({super.key, required this.tier, required this.released});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final color = released ? palette.gold : palette.creamMuted.withValues(alpha: .55);
    final roman = skillTreeRoman(tier);
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, color: color, letterSpacing: 1.2, fontSize: 11);
    return Semantics(
      header: true,
      label: 'Tier $roman${released ? '' : ', ainda não liberado'}',
      excludeSemantics: true,
      child: LayoutBuilder(builder: (context, box) {
        return Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
            decoration: BoxDecoration(shape: roman.length > 2 ? BoxShape.rectangle : BoxShape.circle, borderRadius: roman.length > 2 ? BorderRadius.circular(11) : null, border: Border.all(color: color)),
            alignment: Alignment.center,
            child: Text(roman, style: style?.copyWith(fontSize: 9, letterSpacing: 0)),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.max(0.0, (box.maxWidth - 30) * .7)),
            child: Text('TIER $roman', maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: style),
          ),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: color.withValues(alpha: .6))),
        ]);
      }),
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

  /// 2.0.6: faixas dos cabeçalhos de tier (as linhas não passam por cima) e
  /// o modo lateral (tiers em colunas: linhas da direita para a esquerda).
  final List<Rect> headers;
  final bool lateral;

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
    this.headers = const [],
    this.lateral = false,
  })  : _nodeLines = [for (final node in nodes) '${nodeId(node)}\u0000${node['parentId'] ?? ''}\u0000${nodeGroup(node)}'],
        _positionsAt = Map.of(positions),
        _heightsAt = Map.of(heights),
        _statesAt = Map.of(states);

  double _height(String id) => heights[id] ?? nodeHeight;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (headers.isNotEmpty) {
      final bands = Path();
      for (final rect in headers) {
        bands.addRect(Rect.fromLTRB(0, rect.top, size.width, rect.bottom));
      }
      canvas.clipPath(Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), bands));
    }
    _paintLines(canvas, size);
    canvas.restore();
  }

  void _paintLines(Canvas canvas, Size size) {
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

      final Path path;
      if (lateral && (child.dx - parent.dx).abs() > 1) {
        // Tiers em colunas: da lateral do pai para a lateral do filho.
        final toRight = child.dx > parent.dx;
        final start = Offset(parent.dx + (toRight ? nodeWidth : 0), parent.dy + _height(parentId) / 2);
        final end = Offset(child.dx + (toRight ? 0 : nodeWidth), child.dy + _height(id) / 2);
        final middleX = (start.dx + end.dx) / 2;
        path = Path()
          ..moveTo(start.dx, start.dy)
          ..cubicTo(middleX, start.dy, middleX, end.dy, end.dx, end.dy);
      } else {
        final start = Offset(parent.dx + nodeWidth / 2, parent.dy + _height(parentId));
        final end = Offset(child.dx + nodeWidth / 2, child.dy);
        final middleY = (start.dy + end.dy) / 2;
        path = Path()
          ..moveTo(start.dx, start.dy)
          ..cubicTo(start.dx, middleY, end.dx, middleY, end.dx, end.dy);
      }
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
        var a = positions[ids[i]]!;
        var b = positions[ids[i + 1]]!;
        var aId = ids[i], bId = ids[i + 1];
        final Offset from, to;
        final stacked = (a.dx - b.dx).abs() < 1 && (a.dy - b.dy).abs() > 1;
        if (stacked) {
          // Empilhados (modo lateral): o "OU" no espaço entre os dois.
          if (b.dy < a.dy) {
            (a, b) = (b, a);
            (aId, bId) = (bId, aId);
          }
          from = Offset(a.dx + nodeWidth / 2, a.dy + _height(aId));
          to = Offset(b.dx + nodeWidth / 2, b.dy);
        } else {
          from = Offset(a.dx + nodeWidth / 2, a.dy + _height(aId) + 6);
          to = Offset(b.dx + nodeWidth / 2, b.dy + _height(bId) + 6);
        }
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
        painter.paint(canvas, mid - Offset(painter.width / 2, stacked ? painter.height / 2 : -1));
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
      showExclusive != oldDelegate.showExclusive ||
      lateral != oldDelegate.lateral ||
      !listEquals(headers, oldDelegate.headers);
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
