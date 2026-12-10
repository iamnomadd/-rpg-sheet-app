// 2.8.0 — botões curtos (Cancelar, Salvar, Confirmar…) com no mínimo a
// largura do "Fechar" das cartas ([kShortButtonMinWidth]). Só muda a largura
// mínima dos botões de texto, de contorno, cheios e elevados que usam o
// tema; botões com tamanho próprio (ex.: WideButton) e botões só de ícone não
// mudam.
import 'package:flutter/material.dart';

/// A mesma largura do "Fechar" das cartas de tarô (kTarotCloseWidth).
const double kShortButtonMinWidth = 130;

/// Espaço entre os botões curtos embaixo das cartas de tarô.
const double kShortButtonGap = 12;

/// Aplica [kShortButtonMinWidth] aos botões de texto de [child] (pelo tema; a
/// altura mínima de cada tipo continua a do tema).
class ShortButtonMinWidth extends StatelessWidget {
  final Widget child;

  const ShortButtonMinWidth({super.key, required this.child});

  static ButtonStyle _style(ButtonStyle? style) {
    final height = style?.minimumSize?.resolve(const <WidgetState>{})?.height ?? 40;
    return (style ?? const ButtonStyle()).copyWith(minimumSize: WidgetStatePropertyAll(Size(kShortButtonMinWidth, height)));
  }

  /// O tema [theme] com a largura mínima nos botões de texto.
  static ThemeData themeOf(ThemeData theme) => theme.copyWith(
        textButtonTheme: TextButtonThemeData(style: _style(theme.textButtonTheme.style)),
        outlinedButtonTheme: OutlinedButtonThemeData(style: _style(theme.outlinedButtonTheme.style)),
        filledButtonTheme: FilledButtonThemeData(style: _style(theme.filledButtonTheme.style)),
        elevatedButtonTheme: ElevatedButtonThemeData(style: _style(theme.elevatedButtonTheme.style)),
      );

  @override
  Widget build(BuildContext context) => Theme(data: themeOf(Theme.of(context)), child: child);
}

/// Ações de um AlertDialog com a largura mínima dos botões curtos; o
/// alinhamento (à direita) continua o do diálogo e, se não couberem lado a
/// lado (ex.: tela de 320 px), elas empilham (actionsOverflow).
List<Widget> abyssDialogActions(List<Widget> actions) => [for (final action in actions) ShortButtonMinWidth(child: action)];
