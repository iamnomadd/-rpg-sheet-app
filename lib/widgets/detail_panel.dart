// 2.0.4 — peças visuais dos painéis de detalhes (item/habilidade/magia e nó
// da árvore): medalhão do ícone, título em Cinzel, etiqueta da categoria,
// card de status ("ícone + rótulo" à esquerda, valor à direita) e bloco da
// descrição com filete. Só apresentação: as cores vêm do tema atual
// ([AbyssPalette]), então funcionam em todos os temas.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/abyss_theme.dart';

/// Largura máxima dos painéis em tela larga (a mesma dos diálogos).
const BoxConstraints detailPanelConstraints = BoxConstraints(maxWidth: 560);

/// Título do painel: Cinzel (700), a fonte dos títulos das abas.
class DetailPanelTitle extends StatelessWidget {
  final String text;
  final TextStyle? base;

  /// Chave do [Text] de dentro.
  final Key? textKey;

  const DetailPanelTitle(this.text, {super.key, this.base, this.textKey});

  @override
  Widget build(BuildContext context) {
    final style = (base ?? Theme.of(context).textTheme.titleLarge ?? const TextStyle())
        .copyWith(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, color: AbyssPalette.of(context).cream);
    return Text(text, key: textKey, style: style);
  }
}

/// Ícone dentro de um medalhão circular (borda no destaque do tema), no
/// estilo dos medalhões de atributo.
class DetailMedallion extends StatelessWidget {
  final Widget child;
  final double size;

  const DetailMedallion({super.key, required this.child, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    return Container(
      key: const ValueKey('detail-medallion'),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: palette.goldLine, width: 2),
        gradient: RadialGradient(colors: [palette.raised, palette.backgroundBottom], stops: const [.15, 1]),
        boxShadow: [BoxShadow(color: palette.gold.withValues(alpha: .18), blurRadius: 8, spreadRadius: .5)],
      ),
      child: ClipOval(child: SizedBox(width: size - 10, height: size - 10, child: Center(child: child))),
    );
  }
}

/// Etiqueta pequena (categoria do item, "Nível N" do nó).
class DetailChip extends StatelessWidget {
  final String text;

  /// Chave do [Text] de dentro.
  final Key? textKey;

  const DetailChip(this.text, {super.key, this.textKey});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: palette.gold.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.goldLine.withValues(alpha: .7)),
      ),
      child: Text(text, key: textKey, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: palette.goldLight, fontWeight: FontWeight.w700)),
    );
  }
}

/// Uma linha do card de status.
class DetailStatusRow {
  final Widget icon;
  final String label;
  final String value;
  final Key? key;

  const DetailStatusRow({required this.icon, required this.label, required this.value, this.key});
}

/// Card com as linhas de status, separadas por linha fina. Sem espaço, o
/// valor desce para baixo do rótulo (nada estoura em 320 px).
class DetailStatusCard extends StatelessWidget {
  final List<DetailStatusRow> rows;

  const DetailStatusCard({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.bodyMedium?.copyWith(color: palette.creamMuted);
    final valueStyle = theme.textTheme.bodyMedium?.copyWith(color: palette.cream, fontWeight: FontWeight.w700);
    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.goldLine.withValues(alpha: .55)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: palette.goldLine.withValues(alpha: .25)),
          Padding(
            key: rows[i].key,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 2,
              spacing: 12,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  IconTheme.merge(data: IconThemeData(size: 18, color: palette.gold), child: rows[i].icon),
                  const SizedBox(width: 8),
                  Text(rows[i].label, style: labelStyle),
                ]),
                Text(rows[i].value, textAlign: TextAlign.end, style: valueStyle),
              ],
            ),
          ),
        ],
      ]),
    );
  }
}

/// Bloco da descrição: fundo levemente destacado e filete de 2 px à esquerda.
class DetailDescription extends StatelessWidget {
  final Widget child;

  const DetailDescription({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.gold.withValues(alpha: .06),
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(10)),
        border: Border(left: BorderSide(color: palette.goldLine, width: 2)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: child,
    );
  }
}

/// Espada simples (a fonte de ícones não tem uma), na cor e no tamanho do
/// [IconTheme].
class DetailSwordIcon extends StatelessWidget {
  const DetailSwordIcon({super.key});

  @override
  Widget build(BuildContext context) {
    final icon = IconTheme.of(context);
    final size = icon.size ?? 18;
    return SizedBox(width: size, height: size, child: CustomPaint(painter: _SwordPainter(icon.color ?? Theme.of(context).colorScheme.primary)));
  }
}

class _SwordPainter extends CustomPainter {
  final Color color;

  _SwordPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * .11;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(math.pi / 4);
    // Lâmina, guarda e cabo (de cima para baixo).
    canvas.drawLine(Offset(0, -s * .46), Offset(0, s * .16), paint);
    canvas.drawLine(Offset(-s * .2, s * .16), Offset(s * .2, s * .16), paint);
    canvas.drawLine(Offset(0, s * .16), Offset(0, s * .4), paint);
    canvas.drawCircle(Offset(0, s * .45), s * .04, paint..style = PaintingStyle.fill);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SwordPainter oldDelegate) => oldDelegate.color != color;
}
