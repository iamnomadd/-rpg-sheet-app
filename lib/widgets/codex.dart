// 2.5.0 — peças comuns das janelas do Codex: margem lateral de 16 px no
// celular (em tela larga continua o limite de 560 px do tema) e a caixa com
// borda e linhas divididas (o visual da tabela Dano/Munição/Reserva dos
// detalhes da arma).
import 'package:flutter/material.dart';

import '../app/abyss_theme.dart';

/// Margem das janelas do Codex: 16 px nas laterais (o padrão é 40).
const kCodexInsetPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 24);

/// Caixa do Codex: título acima e as [rows] dentro de uma caixa com borda,
/// separadas por linhas finas.
class CodexBox extends StatelessWidget {
  final String title;
  final List<Widget> rows;
  const CodexBox({super.key, required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final heading = Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(title, style: heading),
      const SizedBox(height: 6),
      Container(
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.goldLine.withValues(alpha: .55)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: palette.goldLine.withValues(alpha: .25)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), child: rows[i]),
          ],
        ]),
      ),
    ]);
  }
}
