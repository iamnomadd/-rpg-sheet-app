part of 'skill_tree_screen.dart';

// Cartões dos nós (inclusive o borrado de tier bloqueado), cabeçalho dos
// tiers (2.0.6) e NoWordBreak. 2.0.7: cartão em linha (filete do ramo à
// esquerda) e sem as linhas entre os nós (a dependência fica no painel).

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

  /// 2.0.7: nome do ramo (pequeno, em maiúsculas); null = árvore sem ramos.
  final String? branchLabel;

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
    this.branchLabel,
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
    final description = compact ? null : skillNodeShortDescription(node);
    final tier = tiers ? nodeTier(node) : 'talento';
    final tierText = skillNodeSealText(node);
    final rank = nodeRank(node), maxRank = nodeMaxRank(node);
    final bonus = compact ? null : bonusLine;
    final label = compact ? null : branchLabel;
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

    final badge = tier == 'talento' || compact
        ? null
        : Container(
            key: ValueKey('skill-node-tier-${nodeId(node)}'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(border: Border.all(color: (tier == 'lenda' ? palette.goldLight : borderColor).withValues(alpha: .8)), borderRadius: BorderRadius.circular(6)),
            child: Text(skillTreeTierLabel(rank), maxLines: 1, style: smallStyle?.copyWith(color: tier == 'lenda' ? palette.goldLight : borderColor)),
          );

    // Ícone em silhueta: cor do ramo; fechada/bloqueada: cinza apagado.
    final grey = palette.creamMuted.withValues(alpha: .6);
    final iconWidget = SizedBox(
      key: ValueKey('skill-node-icon-${nodeId(node)}'),
      width: iconSize,
      height: iconSize,
      child: Icon(icon, size: iconSize, color: shut ? grey : branchColor),
    );

    // Marcadores do aprimoramento (●●○): só nos nós com níveis, abaixo do nome.
    final dots = !ranks || compact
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

    // À direita: "+ Disponível" (desbloqueia direto) ou o cadeado da fechada.
    final Widget? trailing = available
        ? Tooltip(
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
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  // Uma linha só; em cartão estreito com texto grande, encolhe.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('+ Disponível', maxLines: 1, style: smallStyle?.copyWith(color: branchColor, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          )
        : shut
            ? Tooltip(
                message: closed ? 'Fechada pela escolha' : 'Requer pré-requisito',
                child: Icon(Icons.lock_outline, key: ValueKey('skill-node-lock-${nodeId(node)}'), size: compact ? 14 : 16, color: palette.creamMuted),
              )
            : null;

    final nameText = ExcludeSemantics(
      child: NoWordBreak(
        text: name,
        style: _skillNodeNameStyle(compact).copyWith(color: shut ? palette.cream : null),
        builder: (style) => Text(name, maxLines: compact ? 1 : 2, overflow: TextOverflow.ellipsis, style: style),
      ),
    );

    final texts = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null || badge != null) ...[
          Row(children: [
            if (label != null)
              Flexible(
                child: ExcludeSemantics(
                  child: Text(
                    label.toUpperCase(),
                    key: ValueKey('skill-node-branch-${nodeId(node)}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _skillNodeBranchStyle(smallStyle).copyWith(color: shut ? branchColor.withValues(alpha: .7) : branchColor),
                  ),
                ),
              ),
            if (label != null && badge != null) const SizedBox(width: 6),
            if (badge != null) badge,
          ]),
          const SizedBox(height: 2),
        ],
        nameText,
        if (dots != null) ...[const SizedBox(height: 4), dots],
        if (description != null) ...[
          const SizedBox(height: 2),
          ExcludeSemantics(
            child: Text(
              description,
              key: ValueKey('skill-node-desc-${nodeId(node)}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: smallStyle?.copyWith(color: palette.creamMuted),
            ),
          ),
        ],
        if (bonus != null) ...[
          const SizedBox(height: 2),
          Text(bonus, key: ValueKey('skill-node-bonus-${nodeId(node)}'), style: smallStyle?.copyWith(color: borderColor)),
        ],
      ],
    );

    final cardColor = Theme.of(context).cardTheme.color ?? palette.card;
    final stripeColor = shut ? branchColor.withValues(alpha: .4) : branchColor;
    final nearAlert = skillTreeBranchNearAlert(branchColor, palette.danger);
    const radius = BorderRadius.horizontal(right: Radius.circular(10));
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Filete do ramo: sempre sólido, cantos retos; fechada: apagado.
        // 2.6.0: cor perto da de alerta → contorno fino em cream a 40%.
        Container(
          key: ValueKey('skill-node-stripe-${nodeId(node)}'),
          width: skillTreeStripeWidth,
          color: nearAlert ? null : stripeColor,
          decoration: nearAlert ? BoxDecoration(color: stripeColor, border: Border.all(color: skillTreeNearAlertOutline(palette), width: 1)) : null,
        ),
        SizedBox(width: pad),
        Center(child: ExcludeSemantics(child: iconWidget)),
        const SizedBox(width: _skillNodeIconGap),
        Expanded(child: Padding(padding: EdgeInsets.symmetric(vertical: pad), child: Align(alignment: Alignment.centerLeft, child: texts))),
        if (trailing != null) ...[
          const SizedBox(width: 6),
          Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: _skillNodeTrailingMax), child: trailing)),
        ],
        SizedBox(width: pad),
      ],
    );

    final outerWidth = tier == 'lenda' ? 2.5 : (unlocked ? 1.5 : 1.0);
    Widget card = Material(
      color: shut ? Color.alphaBlend(Colors.black.withValues(alpha: .28), cardColor) : cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        // Disponível: a borda é tracejada (desenhada por cima).
        side: available ? BorderSide.none : BorderSide(color: borderColor.withValues(alpha: unlocked ? .9 : .4), width: outerWidth),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        // 2.6.0: degradê horizontal do ramo (10% junto ao filete até
        // transparente à direita; fechado, metade). Sem ramo: a cor do tema.
        child: Ink(
          key: ValueKey('skill-node-gradient-${nodeId(node)}'),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [branchColor.withValues(alpha: shut ? skillNodeGradientAlpha / 2 : skillNodeGradientAlpha), branchColor.withValues(alpha: 0)]),
          ),
          child: content,
        ),
      ),
    );
    if (available) {
      card = CustomPaint(
        key: ValueKey('skill-node-dashed-${nodeId(node)}'),
        foregroundPainter: _DashedBorderPainter(color: branchColor.withValues(alpha: .85), radius: 10, width: tier == 'lenda' ? 2.5 : 1.5),
        child: card,
      );
    }
    if (tier == 'lenda') {
      // Lenda: o brilho suave estático de antes (sem animação).
      card = DecoratedBox(
        key: ValueKey('skill-node-lenda-${nodeId(node)}'),
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [BoxShadow(color: (accent ?? palette.gold).withValues(alpha: unlocked ? .35 : .15), blurRadius: 12)],
        ),
        child: card,
      );
    }
    return Semantics(container: true, label: semanticsLabel, onTap: onTap, child: card);
  }
}

/// 2.6.0 — opacidade do degradê do ramo junto ao filete (fechado: metade).
const skillNodeGradientAlpha = .10;

/// Largura máxima do que fica à direita do cartão ("+ Disponível").
const _skillNodeTrailingMax = 110.0;

/// Estilo do nome no cartão (2.0.7: peso 500; o mesmo para a medição).
TextStyle _skillNodeNameStyle(bool compact) =>
    compact ? const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, height: 1.2) : const TextStyle(fontWeight: FontWeight.w500, fontSize: 14, height: 1.2);

/// Rótulo do ramo no cartão (pequeno, em maiúsculas).
TextStyle _skillNodeBranchStyle(TextStyle? small) => (small ?? const TextStyle(fontSize: 10)).copyWith(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: .8);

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
    // 2.0.7: cantos retos à esquerda (o filete do ramo) e arredondados à direita.
    final path = Path()..addRRect(RRect.fromRectAndCorners(rect, topRight: Radius.circular(radius), bottomRight: Radius.circular(radius)));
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
