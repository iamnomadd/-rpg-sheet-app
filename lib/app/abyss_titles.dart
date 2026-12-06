part of 'abyss_theme.dart';

// Medidas compartilhadas (cards, atributos, chips, transições) e os títulos do Abissal.
// Movido de abyss_theme.dart na 1.3.109, sem mudança de comportamento.

/// Respiro interno dos cards do Abissal: 12 px nas laterais e 10 px em cima e
/// embaixo (a moldura e os entalhes ocupam até ~6 px da borda).
const abyssCardInset = EdgeInsets.fromLTRB(12, 10, 12, 10);

/// Transições de rota sem fundo próprio (1.3.93). Os padrões do Flutter
/// pintam `colorScheme.surface` durante a animação: no Android (e na web no
/// Android) o `FadeForwardsPageTransitionsBuilder` (via
/// `PredictiveBackPageTransitionsBuilder`) pinta um ColoredBox atrás da rota
/// de baixo; no Windows/Linux o `ZoomPageTransitionsBuilder` pinta um véu.
/// Como as telas são transparentes e o fundo do tema ([AbyssBackground]) fica
/// atrás de tudo, essa cor aparecia como um cinza piscando. Aqui o fundo da
/// transição é transparente; a animação continua a mesma.
const abyssPageTransitionsTheme = PageTransitionsTheme(builders: <TargetPlatform, PageTransitionsBuilder>{
  TargetPlatform.android: PredictiveBackPageTransitionsBuilder(fallbackColor: Colors.transparent),
  TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
  TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
  TargetPlatform.windows: ZoomPageTransitionsBuilder(backgroundColor: Colors.transparent),
  TargetPlatform.linux: ZoomPageTransitionsBuilder(backgroundColor: Colors.transparent),
  TargetPlatform.fuchsia: ZoomPageTransitionsBuilder(backgroundColor: Colors.transparent),
});

/// Altura do [abyssCardInset] (em cima + embaixo).
const abyssAttributeCardInsetHeight = 20.0;

/// Grade dos atributos: no Abissal a altura da célula acompanha o texto
/// (escala de fonte) em vez da proporção fixa, para nada ser cortado.
/// Tamanho do ícone do atributo nos cards da aba Status.
const abyssAttributeIconSize = 32.0;

/// Espaço entre os cartões de atributo (horizontal e vertical).
const abyssAttributeGridSpacing = 8.0;

SliverGridDelegate abyssAttributeGridDelegate(BuildContext context) {
  final theme = Theme.of(context).textTheme;
  final scaler = MediaQuery.textScalerOf(context);
  double lineHeight(TextStyle? style) => scaler.scale(style?.fontSize ?? 14) * (style?.height ?? 1.3);
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 2,
    crossAxisSpacing: abyssAttributeGridSpacing,
    mainAxisSpacing: abyssAttributeGridSpacing,
    // 1.3.82: + ícone do atributo (32) e o espaço abaixo dele (4).
    mainAxisExtent: math.max(67.0 + abyssAttributeIconSize + 4, 20 + abyssAttributeIconSize + 4 + lineHeight(theme.bodyLarge) + lineHeight(theme.headlineSmall) + 4),
  );
}

/// Altura de faixas horizontais de chips: acompanha a escala do texto e o
/// respiro do chip (nunca menor que [current]).
double abyssChipBarHeight(BuildContext context, double current) {
  final label = MediaQuery.textScalerOf(context).scale(14) * 1.43;
  return math.max(current, label + 2 * 11 + 4);
}

/// Família da fonte dos títulos das abas da ficha (1.3.80). Se a fonte não
/// carregar, o Flutter usa a fonte padrão.
const abyssTitleFontFamily = 'Cinzel';

/// Título do topo de uma aba da ficha: texto em Cinzel (700), do tamanho e da
/// cor do titleLarge do tema, com um filete fino e um pequeno losango no meio
/// embaixo (o mesmo detalhe da barra de baixo do app). O filete acompanha a
/// largura do texto (ou a largura disponível, a menor); com texto grande, o
/// título quebra linha em vez de estourar.
///
/// [compact] (1.3.84): para títulos dentro de cards e listas — tamanho e cor
/// do titleMedium e um filete mais fino (losango menor).
class AbyssTabTitle extends StatelessWidget {
  final String text;
  final bool compact;

  const AbyssTabTitle(this.text, {super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final base = compact ? textTheme.titleMedium : textTheme.titleLarge;
    final style = (base ?? const TextStyle()).copyWith(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700);
    final palette = AbyssPalette.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(text, style: style),
            SizedBox(height: compact ? 3 : 4),
            SizedBox(
              key: const ValueKey('abyss-tab-title-ornament'),
              height: compact ? 7 : 9,
              child: CustomPaint(painter: AbyssTitleOrnamentPainter(color: palette.gold, compact: compact)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Filete com o losango no meio, embaixo do título da aba.
class AbyssTitleOrnamentPainter extends CustomPainter {
  final Color color;

  /// Versão fina (títulos compactos): linha mais leve e losango menor.
  final bool compact;

  const AbyssTitleOrnamentPainter({required this.color, this.compact = false});

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), Paint()
      ..color = color.withValues(alpha: compact ? .6 : .8)
      ..strokeWidth = compact ? .75 : 1);
    final cx = size.width / 2;
    final w = compact ? 3.5 : 5.0;
    final h = compact ? 3.0 : 4.0;
    canvas.drawPath(
      Path()
        ..moveTo(cx - w, y)
        ..lineTo(cx, y - h)
        ..lineTo(cx + w, y)
        ..lineTo(cx, y + h)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant AbyssTitleOrnamentPainter oldDelegate) => oldDelegate.color != color || oldDelegate.compact != compact;
}

/// Linha de título de aba com ações (1.3.93): o título à esquerda e as
/// [actions] no canto direito, encostadas na borda do conteúdo e centralizadas
/// na vertical com o título. Se não couberem na mesma linha (texto grande),
/// as ações descem para a linha de baixo, alinhadas à direita.
class AbyssTitleRow extends StatelessWidget {
  final Widget title;
  final List<Widget> actions;

  const AbyssTitleRow({super.key, required this.title, required this.actions});

  @override
  Widget build(BuildContext context) => _TitleActionsLayout(children: [
        title,
        Row(mainAxisSize: MainAxisSize.min, children: actions),
      ]);
}

/// Botão de ícone da linha de título (1.3.93): o ícone fica encostado na
/// borda direita do botão (sem o recuo do IconButton), com área de toque de
/// 40 × 40.
class AbyssTitleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double? size;

  const AbyssTitleIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed, this.size});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: const EdgeInsets.only(left: 8),
        alignment: Alignment.centerRight,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: Icon(icon, size: size),
      );
}

class _TitleActionsLayout extends MultiChildRenderObjectWidget {
  const _TitleActionsLayout({required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTitleActions();
}

class _TitleActionsParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderTitleActions extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _TitleActionsParentData>, RenderBoxContainerDefaultsMixin<RenderBox, _TitleActionsParentData> {
  static const _gap = 12.0;
  static const _runGap = 6.0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TitleActionsParentData) child.parentData = _TitleActionsParentData();
  }

  @override
  void performLayout() {
    final title = firstChild!;
    final actions = childAfter(title)!;
    final maxWidth = constraints.maxWidth;
    actions.layout(BoxConstraints(maxWidth: maxWidth), parentUsesSize: true);
    // Mede o título com todo o espaço: se ele + as ações couberem, uma linha.
    title.layout(BoxConstraints(maxWidth: maxWidth), parentUsesSize: true);
    final titleData = title.parentData! as _TitleActionsParentData;
    final actionsData = actions.parentData! as _TitleActionsParentData;
    if (title.size.width + _gap + actions.size.width <= maxWidth) {
      final height = math.max(title.size.height, actions.size.height);
      titleData.offset = Offset(0, (height - title.size.height) / 2);
      actionsData.offset = Offset(maxWidth - actions.size.width, (height - actions.size.height) / 2);
      size = constraints.constrain(Size(maxWidth, height));
    } else {
      titleData.offset = Offset.zero;
      actionsData.offset = Offset(maxWidth - actions.size.width, title.size.height + _runGap);
      size = constraints.constrain(Size(maxWidth, title.size.height + _runGap + actions.size.height));
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);

  @override
  double computeMinIntrinsicHeight(double width) => 0;
}
