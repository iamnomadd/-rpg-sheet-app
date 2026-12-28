// 2.18.0 — miniatura de um tema na tela Aparência, desenhada em código com
// as cores da paleta do tema (abyssPalettes): fundo, traço do título, card
// chanfrado com moldura, círculo, linha clara e barra. Sem imagens.
import 'package:flutter/material.dart';

import '../../app/abyss_theme.dart';

class ThemeThumbnail extends StatelessWidget {
  final String themeId;
  final bool selected;

  const ThemeThumbnail({super.key, required this.themeId, required this.selected});

  @override
  Widget build(BuildContext context) {
    final p = abyssPaletteFor(themeId);
    return AspectRatio(
      aspectRatio: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          // Selecionado: contorno branco de 2 px.
          border: Border.all(color: selected ? Colors.white : p.outline, width: selected ? 2 : 1),
        ),
        child: Padding(
          padding: EdgeInsets.all(selected ? 3 : 0),
          child: CustomPaint(painter: ThemeThumbnailPainter(p)),
        ),
      ),
    );
  }
}

class ThemeThumbnailPainter extends CustomPainter {
  final AbyssPalette p;

  const ThemeThumbnailPainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.backgroundTop, p.backgroundBottom]).createShader(rect),
    );
    final stroke = h * .035;
    // Traço do título.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(w / 2, h * .2), width: w * .42, height: stroke), Radius.circular(stroke)),
      Paint()..color = p.gold,
    );
    // Card chanfrado com moldura.
    final card = Rect.fromLTRB(w * .08, h * .33, w * .92, h * .8);
    final cut = w * .05;
    final path = Path()
      ..moveTo(card.left + cut, card.top)
      ..lineTo(card.right - cut, card.top)
      ..lineTo(card.right, card.top + cut)
      ..lineTo(card.right, card.bottom - cut)
      ..lineTo(card.right - cut, card.bottom)
      ..lineTo(card.left + cut, card.bottom)
      ..lineTo(card.left, card.bottom - cut)
      ..lineTo(card.left, card.top + cut)
      ..close();
    canvas.drawPath(path, Paint()..color = p.card);
    canvas.drawPath(path, Paint()
      ..color = p.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * .012).clamp(1.0, 2.0));
    // Círculo e linha clara.
    final row = card.top + card.height * .33;
    final radius = card.height * .14;
    canvas.drawCircle(Offset(card.left + card.width * .14, row), radius, Paint()..color = p.gold);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(card.left + card.width * .26, row - stroke / 2, card.width * .42, stroke), Radius.circular(stroke)),
      Paint()..color = p.creamMuted,
    );
    // Barra: trilha e preenchimento.
    final bar = Rect.fromLTWH(card.left + card.width * .08, card.top + card.height * .68, card.width * .84, card.height * .14);
    canvas.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(2)), Paint()..color = p.track);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bar.left, bar.top, bar.width * .65, bar.height), const Radius.circular(2)), Paint()..color = p.gold);
  }

  @override
  bool shouldRepaint(covariant ThemeThumbnailPainter oldDelegate) => oldDelegate.p != p;
}
