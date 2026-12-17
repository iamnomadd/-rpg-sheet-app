import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 2.14.0 — troca de filtro nas abas Habilidades e Inventário.
///
/// Ao tocar num chip de filtro, a lista atual sai como uma carta (para a
/// esquerda quando o filtro novo fica à direita) e a nova entra pelo lado
/// oposto. Só `transform` e opacidade; um único controlador para a lista
/// inteira (os cartões leem o mesmo valor, sem atraso item a item).
///
/// A lista é preguiçosa (ListView.builder) e mostra uma categoria por vez,
/// então a nova lista entra logo depois que a atual sai (sem sobreposição):
/// os 60 ms de atraso pedidos ficam dentro da própria saída.
// 2.15.0: mais curta (180 ms de saída + 220 ms de entrada), mesmas curvas.
const filterSwapExit = Duration(milliseconds: 180);
const filterSwapEnter = Duration(milliseconds: 220);
const filterSwapTotal = Duration(milliseconds: 400);
const filterSwapExitCurve = Cubic(.4, 0, .6, 1);
const filterSwapEnterCurve = Cubic(.2, .8, .2, 1);
const filterSwapExitShift = 1.10; // translateX −110%
const filterSwapExitAngle = 6 * math.pi / 180; // ~6°
const filterSwapEnterShift = .60; // entra a partir de 60%
const filterSwapEnterAngle = 4 * math.pi / 180; // ~4°
const filterSwapEnterScale = .96;

/// Fração do controlador em que a lista atual termina de sair.
const double filterSwapExitFraction = 180 / 400;

/// Quadro da animação no progresso [t] (0–1 do controlador). [direction] é 1
/// quando o filtro novo fica à direita (a lista sai para a esquerda) e −1 no
/// sentido contrário.
({double dx, double angle, double scale, double opacity}) filterSwapFrame(double t, int direction) {
  final d = direction >= 0 ? 1.0 : -1.0;
  if (t <= 0 || t >= 1) return (dx: 0.0, angle: 0.0, scale: 1.0, opacity: 1.0);
  if (t < filterSwapExitFraction) {
    final p = filterSwapExitCurve.transform(t / filterSwapExitFraction);
    return (dx: -filterSwapExitShift * d * p, angle: -filterSwapExitAngle * d * p, scale: 1.0, opacity: 1 - p);
  }
  final q = filterSwapEnterCurve.transform(((t - filterSwapExitFraction) / (1 - filterSwapExitFraction)).clamp(0.0, 1.0));
  return (
    dx: filterSwapEnterShift * d * (1 - q),
    angle: filterSwapEnterAngle * d * (1 - q),
    scale: filterSwapEnterScale + (1 - filterSwapEnterScale) * q,
    opacity: q.clamp(0.0, 1.0),
  );
}

/// Estado da troca: guarda o filtro que ainda aparece enquanto a lista atual
/// sai. [onChanged] pede um novo build quando a lista troca.
class FilterSwap {
  FilterSwap({required TickerProvider vsync, required this.onChanged}) {
    controller = AnimationController(vsync: vsync, duration: filterSwapTotal)
      ..addListener(_tick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _release();
      });
  }

  final VoidCallback onChanged;
  late final AnimationController controller;
  int direction = 1;
  String? _shown;

  /// Filtro cuja lista aparece agora ([active] fora da saída).
  String shown(String active) => _shown ?? active;

  bool get exiting => controller.isAnimating && controller.value < filterSwapExitFraction;

  /// Troca de [from] para [to]. Com "reduzir movimento", a troca é imediata.
  /// Um toque no meio da saída segue a saída e troca o destino; um toque na
  /// entrada corta a entrada e começa uma saída nova (sem travar).
  void change({required String from, required String to, required List<String> order, required bool reduceMotion}) {
    if (from == to) return;
    if (reduceMotion) {
      controller.stop();
      controller.value = 0;
      _shown = null;
      return;
    }
    if (exiting) return; // a lista que sai continua; ao trocar, entra [to]
    final a = order.indexOf(from);
    final b = order.indexOf(to);
    direction = b >= a ? 1 : -1;
    _shown = from;
    controller.forward(from: 0);
  }

  // O valor volta a 0 no começo de cada troca (forward(from: 0)); a lista só
  // troca quando a saída termina.
  void _tick() {
    if (controller.value >= filterSwapExitFraction) _release();
  }

  void _release() {
    if (_shown == null) return;
    _shown = null;
    onChanged();
  }

  void dispose() => controller.dispose();
}

/// Aplica o quadro atual a um bloco da lista. A estrutura não muda entre
/// parado e animando (o estado dos filhos fica preservado).
class FilterSwapItem extends StatelessWidget {
  const FilterSwapItem({super.key, required this.swap, required this.child});

  final FilterSwap swap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: swap.controller,
      child: RepaintBoundary(child: child),
      builder: (context, child) {
        final f = filterSwapFrame(swap.controller.value, swap.direction);
        return FractionalTranslation(
          translation: Offset(f.dx, 0),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.rotationZ(f.angle)..multiply(Matrix4.diagonal3Values(f.scale, f.scale, 1)),
            child: Opacity(opacity: f.opacity, child: child),
          ),
        );
      },
    );
  }
}
