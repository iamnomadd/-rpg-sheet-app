// 2.5.0 — botão de ação perigosa (excluir, remover, apagar): o mesmo esquema
// dos botões com texto, na cor de alerta do tema ([AbyssPalette.danger]:
// fundo 10%, borda cheia, texto na cor de alerta).
// 2.6.0 — lixeira própria desenhada no app ([TrashIcon]) e ícone opcional:
// a lixeira só nas ações que excluem, apagam ou removem; as outras ações
// perigosas passam um ícone adequado (ou nenhum).
import 'package:flutter/material.dart';

import '../app/abyss_theme.dart';

class DangerButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  /// Ícone antes do texto. Padrão: a lixeira ([TrashIcon]). Para ações que
  /// não excluem, passe outro ícone; com [showIcon] false, só o texto.
  final Widget? icon;
  final bool showIcon;
  const DangerButton({super.key, required this.label, required this.onPressed, this.icon, this.showIcon = true});

  @override
  Widget build(BuildContext context) {
    final style = abyssDangerButtonStyle(context);
    if (!showIcon) return OutlinedButton(style: style, onPressed: onPressed, child: Text(label));
    return OutlinedButton.icon(
      style: style,
      onPressed: onPressed,
      icon: icon ?? const TrashIcon(inheritColor: true),
      label: Text(label),
    );
  }
}

/// 2.5.0 — lápis de editar (Icons.edit_outlined) na cor do tema (gold).
class EditIcon extends StatelessWidget {
  final double? size;
  const EditIcon({super.key, this.size});

  @override
  Widget build(BuildContext context) => Icon(Icons.edit_outlined, size: size, color: Theme.of(context).colorScheme.primary);
}

/// 2.5.0 — lixeira na cor de alerta do tema. 2.6.0: a [TrashIcon] desenhada
/// no app. Nos botões só de ícone continua sem borda e sem fundo.
class DeleteIcon extends StatelessWidget {
  final double? size;
  const DeleteIcon({super.key, this.size});

  @override
  Widget build(BuildContext context) => TrashIcon(size: size, color: abyssDangerColor(context));
}

/// 2.6.0 — lixeira em contorno desenhada no app (sem dependência): tampa de
/// largura total com alça pequena em cima, corpo levemente afunilado com os
/// cantos de baixo arredondados e DUAS linhas verticais dentro. Traço de
/// ~2 px no tamanho 24, pontas arredondadas. Como um [Icon], o tamanho vem de
/// [size] ou do [IconTheme]. A cor é [color] ou a cor de alerta do tema; com
/// [inheritColor] (dentro de botões de perigo), a do [IconTheme] do botão (que
/// já é a de alerta e apaga quando o botão está desativado).
class TrashIcon extends StatelessWidget {
  final double? size;
  final Color? color;
  final bool inheritColor;
  final String? semanticLabel;
  const TrashIcon({super.key, this.size, this.color, this.inheritColor = false, this.semanticLabel});

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final s = size ?? iconTheme.size ?? 24;
    final c = color ?? (inheritColor ? iconTheme.color : null) ?? abyssDangerColor(context);
    final opacity = iconTheme.opacity ?? 1;
    final paint = CustomPaint(size: Size.square(s), painter: TrashIconPainter(color: opacity < 1 ? c.withValues(alpha: c.a * opacity) : c));
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel == null,
      child: SizedBox.square(dimension: s, child: paint),
    );
  }
}

/// Pintor da [TrashIcon] (grade de 24 × 24, escalada para o tamanho).
class TrashIconPainter extends CustomPainter {
  final Color color;
  const TrashIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / 24;
    canvas.save();
    canvas.translate((size.width - 24 * k) / 2, (size.height - 24 * k) / 2);
    canvas.scale(k);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Tampa (largura total) e alça.
    canvas.drawLine(const Offset(3.5, 6.5), const Offset(20.5, 6.5), stroke);
    canvas.drawPath(
      Path()
        ..moveTo(9.5, 6.5)
        ..lineTo(9.5, 4)
        ..lineTo(14.5, 4)
        ..lineTo(14.5, 6.5),
      stroke,
    );
    // Corpo afunilado com os cantos de baixo arredondados.
    canvas.drawPath(
      Path()
        ..moveTo(5.5, 9)
        ..lineTo(6.6, 18.6)
        ..quadraticBezierTo(6.85, 20.5, 8.8, 20.5)
        ..lineTo(15.2, 20.5)
        ..quadraticBezierTo(17.15, 20.5, 17.4, 18.6)
        ..lineTo(18.5, 9),
      stroke,
    );
    // Duas linhas verticais dentro.
    canvas.drawLine(const Offset(10, 11), const Offset(10, 17.5), stroke);
    canvas.drawLine(const Offset(14, 11), const Offset(14, 17.5), stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(TrashIconPainter oldDelegate) => oldDelegate.color != color;
}
