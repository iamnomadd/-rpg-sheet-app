// 2.1.0 — "respiração leve" do personagem 2D em arte pintada no estado
// Crítico: a imagem estica na vertical, ancorada nos pés (alinhamento
// inferior), num ciclo contínuo e suave de ~2,4 s, sem rotação. A escala
// vertical fica em no máximo 1,5% e o topo sobe no máximo 2 px; os pés não
// saem da linha do chão. Com "reduzir movimento", parado (escala 1).
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import '../../widgets/low_rate_ticker.dart';

/// Duração de um ciclo da respiração.
const paintedBreathPeriod = Duration(milliseconds: 2400);

/// Escala vertical máxima (1,5%).
const paintedBreathMaxScale = 0.015;

/// Deslocamento vertical máximo do topo da imagem, em px.
const paintedBreathMaxOffset = 2.0;

/// Respiração no instante [t] do ciclo (0 a 1) para uma imagem de [height]
/// px: a escala vertical e quanto o topo sobe (os pés ficam parados). Começa
/// e termina em repouso (escala 1), com a curva suave do cosseno.
({double scaleY, double offset}) paintedBreathAt(double t, {required double height}) {
  final s = (1 - math.cos(2 * math.pi * t)) / 2;
  // O que for menor: 1,5% ou a escala que sobe o topo em 2 px.
  final amplitude = height <= 0 ? paintedBreathMaxScale : math.min(paintedBreathMaxScale, paintedBreathMaxOffset / height);
  final scaleY = 1 + amplitude * s;
  return (scaleY: scaleY, offset: height * (scaleY - 1));
}

/// Aplica a respiração em [child] (imagem de [height] px de altura).
class PaintedCriticalBreath extends StatefulWidget {
  final Widget child;
  final double height;
  final bool reduceMotion;

  const PaintedCriticalBreath({super.key, required this.child, required this.height, required this.reduceMotion});

  @override
  State<PaintedCriticalBreath> createState() => _PaintedCriticalBreathState();
}

// 2.18.0: ~30 quadros por segundo (LowRateTicker), sem mudar o movimento.
class _PaintedCriticalBreathState extends State<PaintedCriticalBreath> with LowRateTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: paintedBreathPeriod);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant PaintedCriticalBreath oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotion != widget.reduceMotion) _sync();
  }

  void _sync() {
    if (widget.reduceMotion) {
      _controller
        ..stop()
        ..value = 0;
    } else {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final breath = widget.reduceMotion ? (scaleY: 1.0, offset: 0.0) : paintedBreathAt(_controller.value, height: widget.height);
        return Transform(
          key: const ValueKey('painted-breath'),
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(1, breath.scaleY, 1),
          child: child,
        );
      },
    );
  }
}
