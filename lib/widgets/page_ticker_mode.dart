// 2.0.0 — pausa as animações das páginas de um PageView que estão fora da
// tela (TickerMode). A página fica habilitada sempre que aparece, ainda que
// em parte: a atual e, durante o arrasto ou a animação entre abas, as páginas
// envolvidas (origem e destino) enquanto estão na tela. Nada muda no visual;
// ao voltar para a página, as animações continuam de onde estavam.
import 'package:flutter/widgets.dart';

class PageTickerMode extends StatelessWidget {
  final PageController controller;
  final int index;
  final Widget child;

  const PageTickerMode({super.key, required this.controller, required this.index, required this.child});

  /// A página [index] aparece na tela (posição atual a menos de uma página).
  static bool isVisible(PageController controller, int index) {
    if (controller.positions.length != 1) return index == controller.initialPage;
    final position = controller.position;
    if (!position.hasContentDimensions || !position.hasPixels || position.viewportDimension <= 0) {
      return index == controller.initialPage;
    }
    final page = controller.page;
    if (page == null) return index == controller.initialPage;
    return (page - index).abs() < 1.0;
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (context, child) => TickerMode(enabled: isVisible(controller, index), child: child!),
        child: child,
      );
}
