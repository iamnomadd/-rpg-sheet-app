// 2.0.4 — peças visuais dos painéis de detalhes (item/habilidade/magia e nó
// da árvore): medalhão do ícone, título em Cinzel, etiqueta da categoria,
// card de status (2.0.5: tabela ícone | rótulo | valor) e bloco da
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

/// Etiqueta pequena (categoria do item, "Nível N" do nó). 2.5.0: no esquema
/// dos selos (fundo 10% do destaque, borda fina cheia, texto em goldLight);
/// [color] troca o destaque (ex.: a cor do ramo da árvore).
class DetailChip extends StatelessWidget {
  final String text;

  /// Chave do [Text] de dentro.
  final Key? textKey;

  /// Cor do selo (fundo 10%, borda e texto); sem ela, a do tema.
  final Color? color;

  const DetailChip(this.text, {super.key, this.textKey, this.color});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final accent = color ?? palette.gold;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent, width: 1),
      ),
      child: Text(text, key: textKey, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color ?? palette.goldLight, fontWeight: FontWeight.w700)),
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

/// Card com as linhas de status, separadas por linha fina.
///
/// 2.0.5: as linhas formam uma tabela de três colunas (ícone, rótulo, valor).
/// Cada coluna tem a largura do seu item mais largo e o bloco inteiro fica
/// centralizado no card. Sem espaço (320 px), o valor quebra de linha dentro
/// da própria coluna; nada estoura.
class DetailStatusCard extends StatelessWidget {
  final List<DetailStatusRow> rows;

  const DetailStatusCard({super.key, required this.rows});

  static const double _iconSize = 18, _iconGap = 8, _labelGap = 12, _hPad = 12;

  static double _widest(Iterable<String> texts, TextStyle? style, TextScaler scaler, TextDirection direction) {
    var widest = 0.0;
    for (final text in texts) {
      final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: direction, textScaler: scaler, maxLines: 1)..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest.ceilToDouble() + 1;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.bodyMedium?.copyWith(color: palette.creamMuted);
    final valueStyle = theme.textTheme.bodyMedium?.copyWith(color: palette.cream, fontWeight: FontWeight.w700);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.goldLine.withValues(alpha: .55)),
      ),
      child: LayoutBuilder(builder: (context, constraints) {
        final available = (constraints.maxWidth - 2 * _hPad).clamp(0.0, double.infinity);
        final fixed = _iconSize + _iconGap + _labelGap;
        var labelWidth = _widest(rows.map((r) => r.label), labelStyle, scaler, direction);
        var valueWidth = _widest(rows.map((r) => r.value), valueStyle, scaler, direction);
        // Sem espaço: o valor encolhe primeiro (e quebra); o rótulo só
        // encolhe se nem metade da largura sobrar para ele.
        final room = (available - fixed).clamp(0.0, double.infinity);
        if (labelWidth + valueWidth > room) {
          if (labelWidth > room / 2) labelWidth = math.max(room / 2, room - valueWidth);
          valueWidth = room - labelWidth;
        }
        final blockWidth = fixed + labelWidth + valueWidth;
        return Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: palette.goldLine.withValues(alpha: .25)),
            Padding(
              key: rows[i].key,
              padding: const EdgeInsets.symmetric(horizontal: _hPad, vertical: 9),
              child: Center(
                child: SizedBox(
                  width: blockWidth,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    SizedBox(
                      key: const ValueKey('detail-status-icon'),
                      width: _iconSize,
                      child: Center(child: IconTheme.merge(data: IconThemeData(size: _iconSize, color: palette.gold), child: rows[i].icon)),
                    ),
                    const SizedBox(width: _iconGap),
                    SizedBox(key: const ValueKey('detail-status-label'), width: labelWidth, child: Text(rows[i].label, style: labelStyle)),
                    const SizedBox(width: _labelGap),
                    SizedBox(key: const ValueKey('detail-status-value'), width: valueWidth, child: Text(rows[i].value, style: valueStyle)),
                  ]),
                ),
              ),
            ),
          ],
        ]);
      }),
    );
  }
}

/// Bloco da descrição: fundo levemente destacado e filete de 2 px à esquerda.
class DetailDescription extends StatelessWidget {
  final Widget child;

  /// 2.5.0: cor da faixa lateral e do fundo (ex.: a do ramo); sem ela, a do tema.
  final Color? color;

  const DetailDescription({super.key, required this.child, this.color});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: (color ?? palette.gold).withValues(alpha: .06),
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(10)),
        border: Border(left: BorderSide(color: color ?? palette.goldLine, width: 2)),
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
