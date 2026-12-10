part of 'character_screen.dart';

// 2.5.0 — barra compacta da ficha por cima do conteúdo.
//
// Antes (2.4.0) a barra entrava como appBar do Scaffold quando o cabeçalho
// saía da tela, e o corpo inteiro descia 56 px de uma vez. Agora:
// - o cabeçalho é um sliver que, ao rolar, deixa os últimos
//   [sheetCompactBarHeight] px presos no topo (como um cabeçalho que encolhe);
//   a barra de abas fixa logo abaixo deles, então o ponto de fixação desce
//   aos poucos, junto com a rolagem, sem salto;
// - a barra (seta de voltar + nome) aparece por cima desse trecho preso, com
//   um fade curto (sem fade com "reduzir movimento"), sem mudar o tamanho nem
//   a posição do corpo.
// No modo dividido, o mesmo acontece no painel esquerdo (onde fica o
// cabeçalho); a barra cobre só esse painel e as abas da direita não mudam.

/// Altura da barra compacta (a do AppBar).
const double sheetCompactBarHeight = kToolbarHeight;

/// Duração do fade da barra compacta.
const Duration sheetCompactBarFade = Duration(milliseconds: 160);

/// Barra compacta: fica por cima do topo da área que rola; só aparece (e só
/// recebe toques) quando [show] é verdadeiro.
class _SheetCompactBar extends StatelessWidget {
  final ValueNotifier<bool> show;
  final String name;
  final bool reduceMotion;
  const _SheetCompactBar({required this.show, required this.name, required this.reduceMotion});

  @override
  Widget build(BuildContext context) => Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: sheetCompactBarHeight,
        child: ValueListenableBuilder<bool>(
          valueListenable: show,
          builder: (context, visible, _) => IgnorePointer(
            ignoring: !visible,
            child: AnimatedSwitcher(
              duration: reduceMotion ? Duration.zero : sheetCompactBarFade,
              child: visible
                  ? AppBar(
                      key: const ValueKey('sheet-compact-bar'),
                      primary: false,
                      toolbarHeight: sheetCompactBarHeight,
                      title: Text(name, key: const ValueKey('appbar-name'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    )
                  : const SizedBox.shrink(key: ValueKey('sheet-compact-bar-hidden')),
            ),
          ),
        ),
      );
}

/// Sliver do cabeçalho: rola normalmente, mas os últimos [pinExtent] px
/// ficam presos no topo (os slivers fixos seguintes, como a barra de abas,
/// fixam logo abaixo deles).
class _PinnedTailSliver extends SingleChildRenderObjectWidget {
  final double pinExtent;
  const _PinnedTailSliver({required this.pinExtent, required Widget child}) : super(child: child);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPinnedTailSliver(pinExtent);

  @override
  void updateRenderObject(BuildContext context, _RenderPinnedTailSliver renderObject) => renderObject.pinExtent = pinExtent;
}

class _RenderPinnedTailSliver extends RenderSliverSingleBoxAdapter {
  _RenderPinnedTailSliver(this._pinExtent);

  double _pinExtent;
  double get pinExtent => _pinExtent;
  set pinExtent(double value) {
    if (value == _pinExtent) return;
    _pinExtent = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final box = child;
    if (box == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    box.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    final height = box.size.height;
    final pin = math.min(pinExtent, height);
    final scrolled = constraints.scrollOffset;
    final remaining = constraints.remainingPaintExtent;
    // Rola só (altura - pin): o trecho preso continua ocupando espaço, então
    // os slivers seguintes (barra de abas e páginas) ficam abaixo dele e o
    // fim da rolagem é o mesmo de antes com a barra no topo.
    final paintExtent = math.min(math.max(height - scrolled, pin), remaining);
    geometry = SliverGeometry(
      scrollExtent: height - pin,
      paintExtent: paintExtent,
      layoutExtent: paintExtent,
      maxPaintExtent: height,
      // Sem "obstrução": com ela, o ensureVisible trataria o cabeçalho
      // inteiro como fixo e rolaria até o fim em vez de mostrá-lo.
      maxScrollObstructionExtent: 0,
      hitTestExtent: paintExtent,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: height),
      hasVisualOverflow: true,
    );
    // Até sobrar [pin] px, o cabeçalho sobe com a rolagem; depois fica parado
    // mostrando só a parte de baixo.
    final shift = math.min(scrolled, height - pin);
    final parentData = box.parentData! as SliverPhysicalParentData;
    parentData.paintOffset = switch (applyGrowthDirectionToAxisDirection(constraints.axisDirection, constraints.growthDirection)) {
      AxisDirection.up => Offset(0, paintExtent - height + shift),
      AxisDirection.down => Offset(0, -shift),
      AxisDirection.left => Offset(paintExtent - height + shift, 0),
      AxisDirection.right => Offset(-shift, 0),
    };
  }

  @override
  double childMainAxisPosition(RenderBox child) => -math.min(constraints.scrollOffset, child.size.height - math.min(pinExtent, child.size.height));
}
