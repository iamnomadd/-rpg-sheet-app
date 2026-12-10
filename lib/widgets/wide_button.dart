// 2.6.0 — botão largo (largura total, ícone + texto): o ícone numa coluna
// fixa à esquerda (52 px), alinhado um embaixo do outro entre botões, e o
// texto centralizado no botão inteiro (o mesmo espaço dos dois lados).
// Altura mínima 52, no estilo dos botões da 2.5.0; ação perigosa na cor de
// alerta do tema. Botões pequenos (Atacar, Usar, Aplicar…) continuam com o
// ícone ao lado do texto.
import 'package:flutter/material.dart';

import '../app/abyss_theme.dart';

enum WideButtonKind { primary, secondary, danger }

class WideButton extends StatelessWidget {
  final Widget icon;
  final String label;
  final VoidCallback? onPressed;

  /// primary = FilledButton; secondary = OutlinedButton; danger =
  /// OutlinedButton na cor de alerta do tema.
  final WideButtonKind kind;

  /// Ocupa a largura toda disponível (padrão). Com false, a largura vem de
  /// quem está em volta (ex.: coluna com IntrinsicWidth e stretch).
  final bool expand;

  const WideButton({super.key, required this.icon, required this.label, required this.onPressed, this.kind = WideButtonKind.secondary, this.expand = true});

  /// Largura da coluna do ícone (e da folga do outro lado).
  static const iconColumnWidth = 52.0;
  static const minHeight = 52.0;

  @override
  Widget build(BuildContext context) {
    final base = kind == WideButtonKind.danger ? abyssDangerButtonStyle(context) : const ButtonStyle();
    final style = base.copyWith(
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 10)),
      minimumSize: const WidgetStatePropertyAll(Size(iconColumnWidth * 2, minHeight)),
    );
    final child = Row(children: [
      SizedBox(
        key: const ValueKey('wide-button-icon'),
        width: iconColumnWidth,
        child: Center(child: icon),
      ),
      Expanded(child: Text(label, key: const ValueKey('wide-button-label'), textAlign: TextAlign.center)),
      const SizedBox(width: iconColumnWidth),
    ]);
    final button = kind == WideButtonKind.primary
        // A chave pelo tipo evita reaproveitar o botão de outro tipo (o estilo
        // de texto não interpola entre temas/estilos diferentes).
        ? FilledButton(key: ValueKey(kind), style: style, onPressed: onPressed, child: child)
        : OutlinedButton(key: ValueKey(kind), style: style, onPressed: onPressed, child: child);
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
