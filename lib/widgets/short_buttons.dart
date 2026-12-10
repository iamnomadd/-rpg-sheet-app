// 2.8.0 — botões curtos (Cancelar, Salvar, Confirmar, Fechar…) com largura
// mínima. Só muda o tamanho mínimo dos botões de texto, de contorno, cheios e
// elevados que usam o tema; botões com tamanho próprio (ex.: WideButton) e
// botões só de ícone não mudam.
//
// 2.9.0 — padrão único: mínimo de 112 × 44 px (texto longo faz o botão
// crescer), 12 px entre eles e sempre centralizados (diálogos, cartas e
// janelas de edição). Só empilham se não couberem numa linha, com a ação
// principal (a última) em cima.
import 'package:flutter/material.dart';

/// Largura mínima dos botões curtos (inclusive o "Fechar" das cartas).
const double kShortButtonMinWidth = 112;

/// Altura mínima dos botões curtos.
const double kShortButtonMinHeight = 44;

/// Espaço entre os botões curtos.
const double kShortButtonGap = 12;

/// Espaço vertical entre os botões curtos quando empilham.
const double kShortButtonRunGap = 8;

/// Aplica o tamanho mínimo dos botões curtos aos botões de texto de [child]
/// (pelo tema).
class ShortButtonMinWidth extends StatelessWidget {
  final Widget child;

  const ShortButtonMinWidth({super.key, required this.child});

  static ButtonStyle _style(ButtonStyle? style) {
    final height = style?.minimumSize?.resolve(const <WidgetState>{})?.height ?? 0;
    return (style ?? const ButtonStyle()).copyWith(minimumSize: WidgetStatePropertyAll(Size(kShortButtonMinWidth, height > kShortButtonMinHeight ? height : kShortButtonMinHeight)));
  }

  /// O tema [theme] com o tamanho mínimo nos botões de texto.
  static ThemeData themeOf(ThemeData theme) => theme.copyWith(
        textButtonTheme: TextButtonThemeData(style: _style(theme.textButtonTheme.style)),
        outlinedButtonTheme: OutlinedButtonThemeData(style: _style(theme.outlinedButtonTheme.style)),
        filledButtonTheme: FilledButtonThemeData(style: _style(theme.filledButtonTheme.style)),
        elevatedButtonTheme: ElevatedButtonThemeData(style: _style(theme.elevatedButtonTheme.style)),
      );

  @override
  Widget build(BuildContext context) => Theme(data: themeOf(Theme.of(context)), child: child);
}

/// Linha de botões curtos: centralizados, [kShortButtonGap] entre eles; se não
/// couberem numa linha, empilham centralizados com a principal (a última) em
/// cima.
class ShortButtonBar extends StatelessWidget {
  final List<Widget> children;

  const ShortButtonBar({super.key, required this.children});

  @override
  Widget build(BuildContext context) => ShortButtonMinWidth(
        child: OverflowBar(
          alignment: MainAxisAlignment.center,
          spacing: kShortButtonGap,
          overflowAlignment: OverflowBarAlignment.center,
          overflowDirection: VerticalDirection.up,
          overflowSpacing: kShortButtonRunGap,
          children: children,
        ),
      );
}

/// Ações de um AlertDialog no padrão dos botões curtos: uma linha só, da
/// largura do diálogo, com os botões centralizados ([ShortButtonBar]).
List<Widget> abyssDialogActions(List<Widget> actions) => [
      SizedBox(
        key: const ValueKey('dialog-actions-bar'),
        width: double.infinity,
        child: ShortButtonBar(children: actions),
      ),
    ];
