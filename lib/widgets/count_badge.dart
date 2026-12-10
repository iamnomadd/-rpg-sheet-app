// 2.5.0 — número em círculo (contadores e selos numéricos): círculo de
// tamanho fixo com fundo de 10% do destaque do tema, borda fina cheia e o
// número em goldLight, centralizado e encaixado (FittedBox), sem corte com 2
// ou mais dígitos.
import 'package:flutter/material.dart';

import '../app/abyss_theme.dart';

class CountBadge extends StatelessWidget {
  final String text;
  final double size;
  const CountBadge(this.text, {super.key, this.size = 26});

  /// Atalho para um número inteiro.
  static CountBadge number(int value, {Key? key, double size = 26}) => CountBadge('$value', key: key, size: size);

  @override
  Widget build(BuildContext context) {
    final p = AbyssPalette.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: EdgeInsets.all(size * .18),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.gold.withValues(alpha: .10),
        border: Border.all(color: p.gold, width: 1),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          textAlign: TextAlign.center,
          // O texto não cresce com a escala do sistema: o círculo é fixo e o
          // FittedBox só reduz.
          textScaler: TextScaler.noScaling,
          style: TextStyle(color: p.goldLight, fontWeight: FontWeight.w700, fontSize: size * .5, height: 1),
        ),
      ),
    );
  }
}
