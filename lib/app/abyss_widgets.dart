part of 'abyss_theme.dart';

// Widgets e pinturas do Abissal: barra de recurso, fundo com fumaça, barra de navegação e célula de aba.
// Movido de abyss_theme.dart na 1.3.109, sem mudança de comportamento.

/// Barra de recurso do Abissal: mesma altura (14), trilha escura, moldura
/// dourada fina e pontas em losango nas duas extremidades.
class AbyssResourceBar extends StatelessWidget {
  final double value;
  final bool secondary;

  /// Gradiente da barra (por palavra-chave do recurso); se null, a lógica de
  /// sempre (secondary ? energia : vida).
  final List<Color>? colors;

  const AbyssResourceBar({super.key, required this.value, this.secondary = false, this.colors});

  @override
  Widget build(BuildContext context) {
    final p = AbyssPalette.of(context);
    return SizedBox(
      height: 14,
      width: double.infinity,
      child: CustomPaint(painter: _AbyssBarPainter(value: value.clamp(0.0, 1.0), colors: colors ?? (secondary ? p.energy : p.life), track: p.track, gold: p.gold)),
    );
  }
}

class _AbyssBarPainter extends CustomPainter {
  final double value;
  final List<Color> colors;
  final Color track;
  final Color gold;

  const _AbyssBarPainter({required this.value, required this.colors, required this.track, required this.gold});

  static Path trackPath(Size size) {
    final w = size.width;
    final h = size.height;
    final mid = h / 2;
    const tip = 3.0; // espaço do losango em cada ponta
    final point = math.min(6.0, w / 4);
    return Path()
      ..moveTo(tip, mid)
      ..lineTo(tip + point, 1)
      ..lineTo(w - tip - point, 1)
      ..lineTo(w - tip, mid)
      ..lineTo(w - tip - point, h - 1)
      ..lineTo(tip + point, h - 1)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 12) return;
    final trackShape = trackPath(size);
    canvas.drawPath(trackShape, Paint()..color = track);
    if (value > 0) {
      final fillWidth = size.width * value;
      final fill = Rect.fromCenter(center: size.center(Offset.zero), width: fillWidth, height: size.height);
      canvas.save();
      canvas.clipPath(trackShape);
      canvas.drawRect(fill, Paint()..shader = LinearGradient(colors: colors).createShader(fill));
      canvas.restore();
    }
    canvas.drawPath(
      trackShape,
      Paint()
        ..color = gold.withValues(alpha: .85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final goldPaint = Paint()..color = gold;
    final mid = size.height / 2;
    for (final x in [3.0, size.width - 3.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(x - 3, mid)
          ..lineTo(x, mid - 3.5)
          ..lineTo(x + 3, mid)
          ..lineTo(x, mid + 3.5)
          ..close(),
        goldPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AbyssBarPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.colors != colors || oldDelegate.track != track || oldDelegate.gold != gold;
}

/// Fundo do app: gradiente de ardósia + fumaça roxa estática atrás do conteúdo.
class AbyssBackground extends StatelessWidget {
  final Widget child;

  const AbyssBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = AbyssPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.backgroundTop, p.backgroundMiddle, p.backgroundBottom],
          stops: const [0, .52, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(child: CustomPaint(painter: AbyssSmokePainter(color: p.smoke))),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Filetes ondulados de fumaça roxa translúcida (8–14%), estáticos.
class AbyssSmokePainter extends CustomPainter {
  final Color color;

  const AbyssSmokePainter({this.color = AbyssColors.smoke});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Paint stroke(double opacity, double width) => Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;

    // Canto superior.
    canvas.drawPath(
      Path()
        ..moveTo(w * .35, h * .02)
        ..cubicTo(w * .55, h * .07, w * .68, -h * .01, w * .86, h * .045)
        ..cubicTo(w * .95, h * .07, w * 1.02, h * .05, w * 1.08, h * .03),
      stroke(.12, 14),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-w * .05, h * .085)
        ..cubicTo(w * .12, h * .05, w * .2, h * .12, w * .38, h * .075),
      stroke(.08, 9),
    );
    // Perto do canto inferior.
    canvas.drawPath(
      Path()
        ..moveTo(-w * .06, h * .93)
        ..cubicTo(w * .14, h * .88, w * .26, h * .97, w * .5, h * .915),
      stroke(.14, 13),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * .62, h * .985)
        ..cubicTo(w * .78, h * .94, w * .9, h * 1.0, w * 1.06, h * .955),
      stroke(.09, 10),
    );
  }

  /// Estático: só redesenha se a cor (o tema) mudar.
  @override
  bool shouldRepaint(covariant AbyssSmokePainter oldDelegate) => oldDelegate.color != color;
}

/// Decoração da barra inferior do app: filete dourado de 1 px no topo com um
/// pequeno losango dourado centralizado.
class AbyssNavBarDecoration extends Decoration {
  final AbyssPalette palette;

  const AbyssNavBarDecoration({this.palette = AbyssPalette.abyss});

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _AbyssNavBarPainter(palette);
}

class _AbyssNavBarPainter extends BoxPainter {
  final AbyssPalette palette;

  _AbyssNavBarPainter(this.palette);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    canvas.drawRect(offset & size, Paint()..color = palette.bar);
    final top = offset.dy + .5;
    canvas.drawLine(Offset(offset.dx, top), Offset(offset.dx + size.width, top), Paint()
      ..color = palette.gold.withValues(alpha: .8)
      ..strokeWidth = 1);
    final cx = offset.dx + size.width / 2;
    canvas.drawPath(
      Path()
        ..moveTo(cx - 5, top)
        ..lineTo(cx, top - 4)
        ..lineTo(cx + 5, top)
        ..lineTo(cx, top + 4)
        ..close(),
      Paint()..color = palette.gold,
    );
  }
}

/// Célula de aba do Abissal (barra inferior e abas da ficha): a selecionada
/// fica emoldurada (chanfro, borda dourada, preenchimento dourado a 14%).
class AbyssTabCell extends StatelessWidget {
  final bool selected;
  final bool reduceMotion;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Widget Function(Color color, bool selected) icon;
  final String label;
  final TextStyle? labelStyle;

  /// Ocupa toda a altura disponível (barra inferior do app).
  final bool fill;

  const AbyssTabCell({
    super.key,
    required this.selected,
    required this.reduceMotion,
    required this.icon,
    required this.label,
    this.labelStyle,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.fill = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = AbyssPalette.of(context);
    final color = selected ? p.goldLight : p.cream.withValues(alpha: .6);
    return AnimatedContainer(
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
      padding: padding,
      margin: margin,
      decoration: ShapeDecoration(
        color: selected ? p.gold.withValues(alpha: .14) : Colors.transparent,
        shape: AbyssFrameBorder(
          side: BorderSide(color: selected ? p.gold : Colors.transparent, width: 1.2),
          chamfer: 7,
          innerWidth: 0,
          ornaments: false,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        children: [
          icon(color, selected),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labelStyle?.copyWith(color: color, fontWeight: selected ? FontWeight.w800 : FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
