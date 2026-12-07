// 1.3.103 — layout para telas largas (tablet, celular deitado, PC). Até
// [kContentMaxWidth] nada muda; acima disso o conteúdo fica centralizado e
// limitado; a partir de [kWideBreakpoint] a ficha pode dividir a tela em duas
// colunas. Sempre pela largura disponível (LayoutBuilder), nunca pelo tipo de
// aparelho.
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Largura a partir da qual a tela é "larga" (modo dividido da ficha).
const double kWideBreakpoint = 1100;

/// Largura máxima do conteúdo centralizado.
const double kContentMaxWidth = 820;

/// Largura máxima da aba Árvore centralizada (precisa de mais espaço).
const double kTreeMaxWidth = 1200;

/// Largura máxima dos diálogos.
const double kDialogMaxWidth = 560;

/// A largura disponível é de tela larga.
bool isWideWidth(double width) => width >= kWideBreakpoint;

/// Centraliza [child] e limita a largura a [maxWidth]. Com espaço menor ou
/// igual, devolve o [child] sem mudar nada. O fundo continua ocupando a tela
/// toda (só o conteúdo fica limitado) e o [child] recebe a altura toda.
///
/// 2.0.0: a área que recebe a rolagem ocupa a largura toda. Rolar o mouse
/// (ou o trackpad) nas margens vazias rola a lista vertical do conteúdo, como
/// se fosse em cima dela; o visual não muda (conteúdo centralizado em
/// [maxWidth]).
class CenteredContent extends StatefulWidget {
  final Widget child;
  final double maxWidth;

  const CenteredContent({super.key, required this.child, this.maxWidth = kContentMaxWidth});

  @override
  State<CenteredContent> createState() => _CenteredContentState();
}

class _CenteredContentState extends State<CenteredContent> {
  final _contentKey = GlobalKey(debugLabel: 'centered-content');
  /// Lista encontrada na última busca (2.0.1): só procura de novo se ela não
  /// estiver mais montada.
  ScrollableState? _cachedScrollable;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
        if (!constraints.hasBoundedWidth || constraints.maxWidth <= widget.maxWidth) return widget.child;
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerSignal: _onPointerSignal,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              key: _contentKey,
              width: widget.maxWidth,
              height: constraints.hasBoundedHeight ? constraints.maxHeight : null,
              child: widget.child,
            ),
          ),
        );
      });

  /// Rolagem do mouse fora da faixa do conteúdo: repassa para a lista
  /// vertical do conteúdo. Dentro da faixa, a própria lista já recebe.
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final dy = event.scrollDelta.dy;
    if (dy == 0) return;
    final box = _contentKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    if (box.size.contains(box.globalToLocal(event.position))) return;
    final scrollable = _verticalScrollable();
    if (scrollable == null) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (!mounted) return;
      final position = scrollable.position;
      final delta = scrollable.axisDirection == AxisDirection.up ? -dy : dy;
      final target = (position.pixels + delta).clamp(position.minScrollExtent, position.maxScrollExtent);
      if (target != position.pixels) position.pointerScroll(delta);
    });
  }

  /// A lista vertical mais de fora do conteúdo que tem o que rolar.
  ScrollableState? _verticalScrollable() {
    final cached = _cachedScrollable;
    if (cached != null && cached.mounted && _canScroll(cached)) return cached;
    return _cachedScrollable = _findVerticalScrollable();
  }

  static bool _canScroll(ScrollableState state) {
    if (axisDirectionToAxis(state.axisDirection) != Axis.vertical) return false;
    final position = state.position;
    return position.hasContentDimensions && position.maxScrollExtent > position.minScrollExtent;
  }

  ScrollableState? _findVerticalScrollable() {
    final root = _contentKey.currentContext;
    if (root is! Element) return null;
    var level = <Element>[root];
    while (level.isNotEmpty) {
      final next = <Element>[];
      for (final element in level) {
        if (element is StatefulElement) {
          final state = element.state;
          if (state is ScrollableState && _canScroll(state)) return state;
        }
        element.visitChildElements(next.add);
      }
      level = next;
    }
    return null;
  }
}
