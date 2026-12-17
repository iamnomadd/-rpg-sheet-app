import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_state.dart';

// 2.14.0 — animação "Surgir" das janelas (AlertDialog, SimpleDialog e os
// diálogos próprios que usam esses componentes; a carta de tarô tem a dela).
//
// Abrir: opacidade 0 → 1 e escala 0,86 → 1,03 → 1 (pico em 70%), 320 ms,
// cubic-bezier(.2,.8,.2,1). Fechar: opacidade e escala 1 → 0,95 em 160 ms,
// ease-in. Só transform e opacidade (FadeTransition da rota + ScaleTransition
// sobre um RepaintBoundary): nada é reconstruído a cada quadro. Com "reduzir
// movimento", sem animação.

/// Curva de abertura: cubic-bezier(.2,.8,.2,1).
const surgeOpenCurve = Cubic(.2, .8, .2, 1);
const surgeOpenDuration = Duration(milliseconds: 320);
const surgeCloseDuration = Duration(milliseconds: 160);

/// Escala inicial, pico (em [surgePeakAt] do progresso) e final ao fechar.
const surgeStartScale = .86;
const surgePeakScale = 1.03;
const surgePeakAt = .7;
const surgeCloseScale = .95;

/// O escurecimento do fundo aparece em ~200 ms dos 320 ms da abertura.
const surgeBarrierFade = Duration(milliseconds: 200);

/// "Reduzir movimento" do app ou do sistema.
bool surgeReduceMotion(BuildContext context) =>
    (Provider.of<AppState?>(context, listen: false)?.reduceAnimations ?? false) || MediaQuery.maybeOf(context)?.disableAnimations == true;

/// Escala da janela para o valor [t] (0 a 1) da rota; [closing] = rota
/// voltando (fechando).
double surgeScaleAt(double t, {required bool closing}) {
  if (closing) return 1 - (1 - surgeCloseScale) * Curves.easeIn.transform(1 - t);
  final p = surgeOpenCurve.transform(t);
  if (p <= surgePeakAt) return surgeStartScale + (surgePeakScale - surgeStartScale) * (p / surgePeakAt);
  return surgePeakScale + (1 - surgePeakScale) * ((p - surgePeakAt) / (1 - surgePeakAt));
}

/// Opacidade da janela para o valor [t] da rota (a mesma conta da
/// FadeTransition do [DialogRoute] com [surgeAnimationStyle]).
double surgeOpacityAt(double t, {required bool closing}) =>
    closing ? 1 - Curves.easeIn.transform(1 - t) : surgeOpenCurve.transform(t);

/// Durações e curvas da rota: a opacidade da própria rota segue a curva de
/// abertura e, ao fechar, o ease-in do fechamento.
final AnimationStyle surgeAnimationStyle = AnimationStyle(
  duration: surgeOpenDuration,
  reverseDuration: surgeCloseDuration,
  curve: surgeOpenCurve,
  reverseCurve: Curves.easeIn.flipped,
);

/// [showDialog] com a animação "Surgir" (mesmos parâmetros usados no app).
/// Com "reduzir movimento", o [showDialog] de sempre, sem animação.
Future<T?> showSurgeDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  if (surgeReduceMotion(context)) {
    return showDialog<T>(context: context, barrierDismissible: barrierDismissible, animationStyle: AnimationStyle.noAnimation, builder: builder);
  }
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push<T>(SurgeDialogRoute<T>(
    context: context,
    builder: (dialogContext) => SurgeScale(child: builder(dialogContext)),
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    barrierColor: DialogTheme.of(context).barrierColor ?? Theme.of(context).dialogTheme.barrierColor ?? Colors.black54,
    barrierDismissible: barrierDismissible,
  ));
}

/// O [DialogRoute] de sempre com as durações e curvas do "Surgir" e o fundo
/// escurecendo em [surgeBarrierFade].
class SurgeDialogRoute<T> extends DialogRoute<T> {
  SurgeDialogRoute({
    required super.context,
    required super.builder,
    super.themes,
    super.barrierColor,
    super.barrierDismissible,
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop, animationStyle: surgeAnimationStyle);

  @override
  Curve get barrierCurve => Interval(0, surgeBarrierFade.inMicroseconds / surgeOpenDuration.inMicroseconds, curve: Curves.easeOut);
}

/// Escala da janela pela animação da rota (a opacidade fica com a rota).
class SurgeScale extends StatelessWidget {
  final Widget child;

  const SurgeScale({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null) return child;
    return ScaleTransition(
      scale: _SurgeScaleAnimation(animation),
      child: RepaintBoundary(child: child),
    );
  }
}

class _SurgeScaleAnimation extends Animation<double> with AnimationWithParentMixin<double> {
  @override
  final Animation<double> parent;

  _SurgeScaleAnimation(this.parent);

  @override
  double get value => surgeScaleAt(parent.value, closing: parent.status == AnimationStatus.reverse);
}
