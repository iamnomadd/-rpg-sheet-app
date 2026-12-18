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

// 2.16.0 — faixas de layout por largura e orientação. Abaixo de
// [kTabletBreakpoint] (celular) nada muda. As telas usam só estas funções,
// sem números soltos.

/// Largura a partir da qual a tela é de tablet.
const double kTabletBreakpoint = 600;

/// Largura mínima do tablet deitado (com largura > altura).
const double kTabletLandscapeBreakpoint = 900;

/// Largura do desktop largo (só o Mestre usa: 3 painéis).
const double kWideDesktopBreakpoint = 1400;

/// Largura do menu lateral do desktop.
const double kSideMenuWidth = 104;

/// Faixas de layout.
enum LayoutBand { phone, tabletPortrait, tabletLandscape, desktop, wideDesktop }

/// Faixa de uma área de [width] × [height].
/// - celular: largura < 600;
/// - tablet em pé: largura ≥ 600 e abaixo do desktop (inclui o deitado
///   estreito, entre 600 e 900, que segue as regras do tablet em pé);
/// - tablet deitado: largura ≥ 900 e largura > altura, abaixo de 1100;
/// - desktop: largura ≥ 1100;
/// - desktop largo: largura ≥ 1400.
LayoutBand layoutBandFor(double width, double height) {
  if (width >= kWideDesktopBreakpoint) return LayoutBand.wideDesktop;
  if (width >= kWideBreakpoint) return LayoutBand.desktop;
  if (width >= kTabletLandscapeBreakpoint && width > height) return LayoutBand.tabletLandscape;
  if (width >= kTabletBreakpoint) return LayoutBand.tabletPortrait;
  return LayoutBand.phone;
}

/// Celular (largura < 600): o layout de sempre.
bool isPhoneWidth(double width) => width < kTabletBreakpoint;

/// Tablet ou maior (largura ≥ 600).
bool isTabletOrLarger(double width) => width >= kTabletBreakpoint;

/// Desktop (largura ≥ 1100): menu lateral, Mestre em painéis.
bool isDesktopWidth(double width) => width >= kWideBreakpoint;

/// Desktop largo (largura ≥ 1400): Mestre em 3 painéis.
bool isWideDesktopWidth(double width) => width >= kWideDesktopBreakpoint;

/// A ficha pode usar o modo dividido: desktop, ou tablet deitado.
bool allowsSplitSheet(double width, double height) =>
    isDesktopWidth(width) || layoutBandFor(width, height) == LayoutBand.tabletLandscape;

/// Colunas da grade de fichas do Início: 1 no celular, 2 no tablet, 3 no
/// desktop.
int homeGridColumns(double width) => isDesktopWidth(width) ? 3 : isTabletOrLarger(width) ? 2 : 1;

/// 2.17.0: largura máxima do Início no desktop (a grade de 3 colunas não
/// cabe bem em [kContentMaxWidth]).
const double kHomeDesktopMaxWidth = 1200;

/// Largura máxima do conteúdo do Início: 1200 no desktop, 820 nas demais.
double homeContentMaxWidth(double width) => isDesktopWidth(width) ? kHomeDesktopMaxWidth : kContentMaxWidth;

/// Colunas das listas de Habilidades e Inventário da ficha: 2 a partir do
/// tablet (pela largura da área da lista).
int sheetListColumns(double width) => isTabletOrLarger(width) ? 2 : 1;

/// Painéis do Mestre: 1 (celular e tablet), 2 (desktop) ou 3 (desktop largo).
int masterPaneCount(double width) => isWideDesktopWidth(width) ? 3 : isDesktopWidth(width) ? 2 : 1;

/// Largura do painel de Jogadores do Mestre no desktop.
const double kMasterPlayersPaneWidth = 380;

/// Jogadores por vez na HUD do Mestre: 2 a partir do tablet.
int playerHudPageSize(double width) => isTabletOrLarger(width) ? 2 : 1;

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
