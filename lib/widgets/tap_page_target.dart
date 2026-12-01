// 1.3.93 — destino de um toque numa barra de abas com PageView (ficha e tela
// inicial). Ao tocar numa aba distante, o PageView passa pelas páginas do
// meio; com isto, só o destino fica marcado durante a animação e, no fim, só
// o último toque sincroniza com a página real. Arrastar com o dedo cancela o
// toque e a barra volta a seguir a página.
import 'package:flutter/widgets.dart';

class TapPageTarget {
  int? _target;

  /// Há um toque animando (os onPageChanged do meio devem ser ignorados).
  bool get active => _target != null;

  /// O PageView pode atualizar a aba marcada (nenhum toque animando).
  bool get acceptsPageChange => _target == null;

  /// Esquece o toque (ex.: "reduzir movimento" pula direto).
  void cancel() => _target = null;

  /// Anima até [index]. Devolve true se este ainda for o último toque no fim
  /// (aí o chamador sincroniza a aba com a página real); false se um toque
  /// mais novo ou um arrasto assumiu.
  Future<bool> animate(PageController controller, int index, {required Duration duration, Curve curve = Curves.easeInOutCubic}) async {
    _target = index;
    try {
      await controller.animateToPage(index, duration: duration, curve: curve);
    } catch (_) {
      // Animação interrompida: decide abaixo.
    }
    if (_target != index) return false;
    _target = null;
    return true;
  }

  /// Para o NotificationListener do PageView: um arrasto do usuário (na
  /// rolagem do próprio PageView) cancela o toque e chama [sync].
  bool handleScrollStart(ScrollStartNotification notification, VoidCallback sync) {
    if (notification.depth == 0 && notification.dragDetails != null && _target != null) {
      _target = null;
      sync();
    }
    return false;
  }
}
