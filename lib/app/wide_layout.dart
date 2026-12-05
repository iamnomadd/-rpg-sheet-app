// 1.3.103 — layout para telas largas (tablet, celular deitado, PC). Até
// [kContentMaxWidth] nada muda; acima disso o conteúdo fica centralizado e
// limitado; a partir de [kWideBreakpoint] a ficha pode dividir a tela em duas
// colunas. Sempre pela largura disponível (LayoutBuilder), nunca pelo tipo de
// aparelho.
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
class CenteredContent extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const CenteredContent({super.key, required this.child, this.maxWidth = kContentMaxWidth});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
        if (!constraints.hasBoundedWidth || constraints.maxWidth <= maxWidth) return child;
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: maxWidth,
            height: constraints.hasBoundedHeight ? constraints.maxHeight : null,
            child: child,
          ),
        );
      });
}
