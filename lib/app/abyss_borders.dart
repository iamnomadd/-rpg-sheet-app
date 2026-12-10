part of 'abyss_theme.dart';

// Molduras do Abissal: chanfro, AbyssFrameBorder, AbyssSheetBorder, AbyssInputBorder e o indicador.
// Movido de abyss_theme.dart na 1.3.109, sem mudança de comportamento.

Path _chamferedPath(Rect rect, double chamfer) {
  final c = math.max(0.0, math.min(chamfer, math.min(rect.width, rect.height) / 2));
  return Path()
    ..moveTo(rect.left + c, rect.top)
    ..lineTo(rect.right - c, rect.top)
    ..lineTo(rect.right, rect.top + c)
    ..lineTo(rect.right, rect.bottom - c)
    ..lineTo(rect.right - c, rect.bottom)
    ..lineTo(rect.left + c, rect.bottom)
    ..lineTo(rect.left, rect.bottom - c)
    ..lineTo(rect.left, rect.top + c)
    ..close();
}

/// Distância entre o contorno preto e o filete dourado.
const double abyssFrameGap = .4;

/// Área ocupada pela moldura a partir da borda (contorno + filete + entalhes).
const double abyssFrameReach = 6;

/// 2.7.0 — cor de traço sólida: [color] pré-misturada sobre [background]
/// (a cor do card/diálogo). Sem [background], a própria [color].
Color abyssSolidStroke(Color color, Color? background) =>
    background == null || color.a >= 1 ? color : Color.alphaBlend(color, background.withValues(alpha: 1));

/// Moldura dupla com cantos chanfrados: contorno externo ([side], preto) +
/// filete interno dourado e, opcionalmente, pequenos entalhes dourados nos
/// cantos. Não muda o tamanho nem o padding do conteúdo.
///
/// 2.7.0: o filete e os entalhes formam um único caminho (sem traços
/// sobrepostos, que deixavam "pontinhos" nos cantos com a cor translúcida) e,
/// com [background], as cores são sólidas, pré-misturadas sobre o fundo
/// ([abyssSolidStroke]): a mesma cor final, espessura e chanfro.
class AbyssFrameBorder extends OutlinedBorder {
  final double chamfer;
  final Color innerColor;
  final double innerWidth;
  final bool ornaments;

  /// 2.7.0 — fundo sob a moldura (cor do card/diálogo) para pré-misturar as
  /// cores translúcidas do contorno e do filete. Nulo: cores como vieram.
  final Color? background;

  /// Sombra chapada (sem blur) desenhada logo abaixo da forma, em px.
  final double shadowOffset;

  const AbyssFrameBorder({
    super.side = const BorderSide(color: AbyssColors.outline, width: 2),
    this.chamfer = 11,
    this.innerColor = const Color(0xB3C9A24A),
    this.innerWidth = 1.2,
    this.ornaments = true,
    this.shadowOffset = 0,
    this.background,
  });

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.strokeInset > 0 ? side.strokeInset : 0);

  @override
  AbyssFrameBorder copyWith({BorderSide? side, double? chamfer, Color? innerColor, double? innerWidth, bool? ornaments, double? shadowOffset, Color? background}) => AbyssFrameBorder(
        side: side ?? this.side,
        chamfer: chamfer ?? this.chamfer,
        innerColor: innerColor ?? this.innerColor,
        innerWidth: innerWidth ?? this.innerWidth,
        ornaments: ornaments ?? this.ornaments,
        shadowOffset: shadowOffset ?? this.shadowOffset,
        background: background ?? this.background,
      );

  @override
  ShapeBorder scale(double t) => AbyssFrameBorder(
        side: side.scale(t),
        chamfer: chamfer * t,
        innerColor: innerColor,
        innerWidth: innerWidth * t,
        ornaments: ornaments,
        shadowOffset: shadowOffset * t,
        background: background,
      );

  AbyssFrameBorder _lerp(AbyssFrameBorder a, AbyssFrameBorder b, double t) => AbyssFrameBorder(
        side: BorderSide.lerp(a.side, b.side, t),
        chamfer: lerpDouble(a.chamfer, b.chamfer, t)!,
        innerColor: Color.lerp(a.innerColor, b.innerColor, t)!,
        innerWidth: lerpDouble(a.innerWidth, b.innerWidth, t)!,
        ornaments: t < .5 ? a.ornaments : b.ornaments,
        shadowOffset: lerpDouble(a.shadowOffset, b.shadowOffset, t)!,
        background: Color.lerp(a.background, b.background, t),
      );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is AbyssFrameBorder) return _lerp(a, this, t);
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is AbyssFrameBorder) return _lerp(this, b, t);
    return super.lerpTo(b, t);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _chamferedPath(rect, chamfer);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    final inset = math.max(0.0, side.strokeInset);
    final inner = rect.deflate(math.min(inset, math.min(rect.width, rect.height) / 2));
    return _chamferedPath(inner, math.max(0.0, chamfer - inset * .414));
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (rect.isEmpty) return;
    if (shadowOffset > 0) {
      // Sombra chapada: caminho deslocado em par-ímpar com o original (sem
      // operação booleana). A faixa fina que sobra dentro da forma fica sob o
      // contorno preto desenhado em seguida.
      final outer = _chamferedPath(rect, chamfer);
      final shadow = Path()
        ..fillType = PathFillType.evenOdd
        ..addPath(outer.shift(Offset(0, shadowOffset)), Offset.zero)
        ..addPath(outer, Offset.zero);
      canvas.drawPath(shadow, Paint()..color = const Color(0x99000000));
    }
    if (side.style != BorderStyle.none && side.width > 0) {
      final half = side.width / 2;
      canvas.drawPath(
        _chamferedPath(rect.deflate(math.min(half, rect.shortestSide / 2)), math.max(0.0, chamfer - half * .414)),
        Paint()
          ..color = abyssSolidStroke(side.color, background)
          ..style = PaintingStyle.stroke
          ..strokeWidth = side.width,
      );
    }
    if (innerWidth <= 0 || innerColor.a == 0) return;
    // Filete dourado a ~3 px da borda (área ocupada pela moldura: até ~6 px).
    final inset = side.width + abyssFrameGap + innerWidth / 2;
    if (rect.width <= inset * 2 + 4 || rect.height <= inset * 2 + 4) return;
    final innerRect = rect.deflate(inset);
    final innerChamfer = math.max(2.0, chamfer - inset * .414);
    // Filete + entalhes num único caminho, desenhado uma vez (sem pontos de
    // sobreposição), com a cor sólida sobre o fundo quando ele é conhecido.
    final path = _chamferedPath(innerRect, innerChamfer);
    if (ornaments && rect.width >= 48 && rect.height >= 36) _addCornerOrnaments(path, innerRect, innerChamfer);
    canvas.drawPath(
      path,
      Paint()
        ..color = abyssSolidStroke(innerColor, background)
        ..style = PaintingStyle.stroke
        ..strokeWidth = innerWidth
        ..strokeJoin = StrokeJoin.miter,
    );
  }

  /// Entalhes em L nos quatro cantos (um traço paralelo ao chanfro e dois
  /// traços curtos ao longo das bordas), cada um como uma linha contínua
  /// (braço → traço → braço) acrescentada a [path].
  void _addCornerOrnaments(Path path, Rect r, double c) {
    const arm = 3.5;
    const gap = 2.5;
    // (canto, direção x, direção y)
    final corners = <(Offset, double, double)>[
      (r.topLeft, 1, 1),
      (r.topRight, -1, 1),
      (r.bottomRight, -1, -1),
      (r.bottomLeft, 1, -1),
    ];
    for (final (corner, dx, dy) in corners) {
      final a = corner + Offset(dx * (c + gap), dy * gap);
      final b = corner + Offset(dx * gap, dy * (c + gap));
      final start = a + Offset(dx * arm, 0);
      final end = b + Offset(0, dy * arm);
      path
        ..moveTo(start.dx, start.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(end.dx, end.dy);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is AbyssFrameBorder &&
      other.side == side &&
      other.chamfer == chamfer &&
      other.innerColor == innerColor &&
      other.innerWidth == innerWidth &&
      other.ornaments == ornaments &&
      other.shadowOffset == shadowOffset &&
      other.background == background;

  @override
  int get hashCode => Object.hash(side, chamfer, innerColor, innerWidth, ornaments, shadowOffset, background);
}

/// Folha inferior: só os cantos de CIMA chanfrados; contorno e filete
/// dourado apenas no topo (laterais e base ficam coladas na borda da tela).
class AbyssSheetBorder extends ShapeBorder {
  final double chamfer;
  final Color outlineColor;
  final Color lineColor;

  const AbyssSheetBorder({this.chamfer = 11, this.outlineColor = AbyssColors.outline, this.lineColor = AbyssColors.goldLine});

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  Path _path(Rect rect) {
    final c = math.max(0.0, math.min(chamfer, math.min(rect.width, rect.height) / 2));
    return Path()
      ..moveTo(rect.left, rect.top + c)
      ..lineTo(rect.left + c, rect.top)
      ..lineTo(rect.right - c, rect.top)
      ..lineTo(rect.right, rect.top + c)
      ..lineTo(rect.right, rect.bottom)
      ..lineTo(rect.left, rect.bottom)
      ..close();
  }

  Path _topEdge(Rect rect, double inset) {
    final c = math.max(0.0, math.min(chamfer, math.min(rect.width, rect.height) / 2));
    final k = inset * .414;
    return Path()
      ..moveTo(rect.left, rect.top + c + k)
      ..lineTo(rect.left + c + k, rect.top + inset)
      ..lineTo(rect.right - c - k, rect.top + inset)
      ..lineTo(rect.right, rect.top + c + k);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (rect.isEmpty) return;
    canvas.drawPath(_topEdge(rect, 1), Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    canvas.drawPath(_topEdge(rect, 3), Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2);
  }

  @override
  ShapeBorder scale(double t) => AbyssSheetBorder(chamfer: chamfer * t, outlineColor: outlineColor, lineColor: lineColor);

  @override
  bool operator ==(Object other) => other is AbyssSheetBorder && other.chamfer == chamfer && other.outlineColor == outlineColor && other.lineColor == lineColor;

  @override
  int get hashCode => Object.hash(chamfer, outlineColor, lineColor);
}

/// Borda chanfrada para campos de texto, com o vão do rótulo flutuante.
class AbyssInputBorder extends InputBorder {
  final double chamfer;
  final double gapPadding;

  /// 2.7.0 — fundo sob o traço (o preenchimento do campo) para a cor sólida
  /// ([abyssSolidStroke]). Nulo: a cor do [borderSide] como veio.
  final Color? background;

  const AbyssInputBorder({super.borderSide = const BorderSide(color: AbyssColors.goldLine), this.chamfer = 7, this.gapPadding = 4, this.background});

  @override
  bool get isOutline => true;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderSide.width);

  @override
  AbyssInputBorder copyWith({BorderSide? borderSide, double? chamfer}) =>
      AbyssInputBorder(borderSide: borderSide ?? this.borderSide, chamfer: chamfer ?? this.chamfer, gapPadding: gapPadding, background: background);

  @override
  ShapeBorder scale(double t) => AbyssInputBorder(borderSide: borderSide.scale(t), chamfer: chamfer * t, gapPadding: gapPadding * t, background: background);

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is AbyssInputBorder) {
      return AbyssInputBorder(borderSide: BorderSide.lerp(a.borderSide, borderSide, t), chamfer: lerpDouble(a.chamfer, chamfer, t)!, gapPadding: gapPadding, background: background);
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is AbyssInputBorder) {
      return AbyssInputBorder(borderSide: BorderSide.lerp(borderSide, b.borderSide, t), chamfer: lerpDouble(chamfer, b.chamfer, t)!, gapPadding: gapPadding, background: background);
    }
    return super.lerpTo(b, t);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _chamferedPath(rect, chamfer);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _chamferedPath(rect.deflate(math.min(borderSide.width, rect.shortestSide / 2)), math.max(0.0, chamfer - borderSide.width * .414));

  @override
  void paint(Canvas canvas, Rect rect, {double? gapStart, double gapExtent = 0.0, double gapPercentage = 0.0, TextDirection? textDirection}) {
    if (rect.isEmpty || borderSide.style == BorderStyle.none) return;
    final paint = borderSide.toPaint()..color = abyssSolidStroke(borderSide.color, background);
    final r = rect.deflate(borderSide.width / 2);
    final c = math.max(0.0, math.min(chamfer, r.shortestSide / 2));
    if (gapStart == null || gapExtent <= 0 || gapPercentage <= 0) {
      canvas.drawPath(_chamferedPath(r, c), paint);
      return;
    }
    // Vão no topo para o rótulo flutuante (como no OutlineInputBorder).
    final extent = lerpDouble(0.0, gapExtent + gapPadding * 2, gapPercentage)!;
    final start = textDirection == TextDirection.rtl ? gapStart + gapPadding - extent : gapStart - gapPadding;
    final gapLeft = (rect.left + start).clamp(r.left + c, r.right - c).toDouble();
    final gapRight = (rect.left + start + extent).clamp(r.left + c, r.right - c).toDouble();
    final path = Path()
      ..moveTo(gapRight, r.top)
      ..lineTo(r.right - c, r.top)
      ..lineTo(r.right, r.top + c)
      ..lineTo(r.right, r.bottom - c)
      ..lineTo(r.right - c, r.bottom)
      ..lineTo(r.left + c, r.bottom)
      ..lineTo(r.left, r.bottom - c)
      ..lineTo(r.left, r.top + c)
      ..lineTo(r.left + c, r.top)
      ..lineTo(gapLeft, r.top);
    canvas.drawPath(path, paint);
  }

  @override
  bool operator ==(Object other) => other is AbyssInputBorder && other.borderSide == borderSide && other.chamfer == chamfer && other.gapPadding == gapPadding && other.background == background;

  @override
  int get hashCode => Object.hash(borderSide, chamfer, gapPadding, background);
}

/// Indicador da aba selecionada: chanfrado, borda dourada.
ShapeBorder abyssIndicatorShape([AbyssPalette palette = AbyssPalette.abyss]) => AbyssFrameBorder(
      side: BorderSide(color: palette.gold, width: 1.2),
      chamfer: 7,
      innerWidth: 0,
      ornaments: false,
    );
