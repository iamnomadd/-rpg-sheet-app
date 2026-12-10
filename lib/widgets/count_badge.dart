// 2.5.0 — número em círculo (contadores e selos numéricos): círculo de
// tamanho fixo com fundo de 10% do destaque do tema, borda fina cheia e o
// número em goldLight, centralizado.
import 'package:flutter/material.dart';

import '../app/abyss_theme.dart';

// 2.6.0 — círculo de 28 px e número fixo de 14 px, peso forte, centralizado;
// o FittedBox só reduz a partir de 3 dígitos.
class CountBadge extends StatelessWidget {
  final String text;
  final double size;

  /// Tamanho fixo do número (não cresce com a escala do sistema).
  final double fontSize;
  const CountBadge(this.text, {super.key, this.size = 28, this.fontSize = 14});

  /// Atalho para um número inteiro.
  static CountBadge number(int value, {Key? key, double size = 28, double fontSize = 14}) => CountBadge('$value', key: key, size: size, fontSize: fontSize);

  @override
  Widget build(BuildContext context) {
    final p = AbyssPalette.of(context);
    final long = text.length >= 3;
    final label = Text(
      text,
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      // O texto não cresce com a escala do sistema: o círculo é fixo.
      textScaler: TextScaler.noScaling,
      style: TextStyle(color: p.goldLight, fontWeight: FontWeight.w800, fontSize: fontSize, height: 1),
    );
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: EdgeInsets.all(long ? size * .14 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.gold.withValues(alpha: .10),
        border: Border.all(color: p.gold, width: 1),
      ),
      child: long ? FittedBox(fit: BoxFit.scaleDown, child: label) : label,
    );
  }
}
