part of 'skill_tree_screen.dart';

// 2.5.0 — Codex da árvore em 3 caixas, no visual da tabela dos detalhes da
// arma: "Ramos" (só com ramos), "Estados" (miniatura de cada estado e uma
// explicação curta) e "Aprimoramento" (só com o aprimoramento ligado).

/// Textos dos estados no Codex (nome, explicação).
const skillTreeCodexStates = <(String, String, String)>[
  ('unlocked', 'Desbloqueada', 'Já é sua. Toque para ver os detalhes.'),
  ('available', 'Disponível', 'Pode ser desbloqueada agora.'),
  ('closed', 'Fechada', 'Outra escolha ou pré-requisito pendente.'),
  ('level', 'Tier bloqueado', 'Abre quando o personagem chega ao nível.'),
];

/// Linhas do Aprimoramento (nome, explicação), do 1º ao 3º ponto.
const skillTreeCodexRanks = <(String, String)>[
  ('Talento', '1º ponto: a habilidade como foi aprendida.'),
  ('Façanha', '2º ponto: a versão aprimorada.'),
  ('Lenda', '3º ponto: o máximo da habilidade.'),
];

Future<void> _showSkillTreeCodex(BuildContext context, {required List<Map<String, dynamic>> branches, required bool ranks}) {
  final reduceMotion = context.read<AppState>().reduceAnimations;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final textTheme = Theme.of(dialogContext).textTheme;
      final palette = AbyssPalette.of(dialogContext);
      final nameStyle = textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: palette.cream);
      final hintStyle = textTheme.bodySmall?.copyWith(color: palette.creamMuted);
      // 2.6.0: o conteúdo de antes dentro da carta de tarô (selo do Codex).
      return TarotDialog(
        scrollKey: const ValueKey('skill-tree-codex'),
        reduceMotion: reduceMotion,
        card: TarotCard(
          seal: TarotSeal.codex,
          title: 'Codex',
          children: [
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (branches.isNotEmpty) ...[
                CodexBox(key: const ValueKey('codex-branches'), title: 'Ramos', rows: [
                  for (final branch in branches)
                    Row(
                      key: ValueKey('codex-branch-${branch['id']}'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(padding: const EdgeInsets.only(top: 4), child: Icon(Icons.circle, size: 12, color: branchColor(branch))),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(branch['name']?.toString() ?? 'Ramo', style: TextStyle(fontWeight: FontWeight.w500, color: branchColor(branch))),
                            if (branchDescription(branch) case final description?) Text(description, key: ValueKey('codex-branch-description-${branch['id']}'), style: hintStyle),
                          ]),
                        ),
                      ],
                    ),
                ]),
                const SizedBox(height: 14),
              ],
              CodexBox(key: const ValueKey('codex-states'), title: 'Estados', rows: [
                for (final (id, name, text) in skillTreeCodexStates)
                  Row(key: ValueKey('codex-state-$id'), children: [
                    _CodexMiniCard(state: id),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, style: nameStyle),
                        Text(text, style: hintStyle),
                      ]),
                    ),
                  ]),
              ]),
              if (ranks) ...[
                const SizedBox(height: 14),
                CodexBox(key: const ValueKey('codex-ranks'), title: 'Aprimoramento', rows: [
                  for (var i = 0; i < skillTreeCodexRanks.length; i++)
                    Row(key: ValueKey('codex-rank-${i + 1}'), children: [
                      SizedBox(width: 56, child: _CodexRankDots(on: i + 1, of: skillTreeCodexRanks.length)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(skillTreeCodexRanks[i].$1, style: nameStyle),
                          Text(skillTreeCodexRanks[i].$2, style: hintStyle),
                        ]),
                      ),
                    ]),
                ]),
              ],
            ]),
          ],
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fechar')),
        ],
      );
    },
  );
}

/// Miniatura (56×26) do cartão de um estado: borda cheia (desbloqueada),
/// tracejada com "+" (disponível), apagada com cadeado (fechada) e apagada
/// com cadeado e nível (tier bloqueado).
class _CodexMiniCard extends StatelessWidget {
  final String state;
  const _CodexMiniCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final muted = palette.creamMuted.withValues(alpha: .55);
    final dim = palette.goldDim;
    final label = TextStyle(fontSize: 11, fontWeight: FontWeight.w800, height: 1, color: muted);
    Widget content;
    BoxDecoration decoration;
    switch (state) {
      case 'unlocked':
        decoration = BoxDecoration(color: palette.gold.withValues(alpha: .14), borderRadius: BorderRadius.circular(6), border: Border.all(color: palette.gold, width: 1.5));
        content = Icon(Icons.star, size: 14, color: palette.goldLight);
      case 'available':
        decoration = BoxDecoration(borderRadius: BorderRadius.circular(6));
        content = Text('+', style: label.copyWith(fontSize: 15, color: palette.goldLight));
      case 'closed':
        decoration = BoxDecoration(color: palette.card, borderRadius: BorderRadius.circular(6), border: Border.all(color: dim.withValues(alpha: .7)));
        content = Icon(Icons.lock_outline, size: 13, color: muted);
      default:
        decoration = BoxDecoration(color: palette.card, borderRadius: BorderRadius.circular(6), border: Border.all(color: dim.withValues(alpha: .7)));
        content = Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock_outline, size: 12, color: muted),
          const SizedBox(width: 2),
          Text('3', style: label),
        ]);
    }
    Widget card = Container(
      key: ValueKey('codex-mini-$state'),
      width: 56,
      height: 26,
      alignment: Alignment.center,
      decoration: decoration,
      child: FittedBox(fit: BoxFit.scaleDown, child: content),
    );
    if (state == 'available') {
      card = CustomPaint(foregroundPainter: _CodexDashPainter(color: palette.gold), child: card);
    }
    return Opacity(opacity: state == 'closed' || state == 'level' ? .8 : 1, child: card);
  }
}

/// Borda tracejada da miniatura "Disponível".
class _CodexDashPainter extends CustomPainter {
  final Color color;
  const _CodexDashPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.75), const Radius.circular(6)));
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 4, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CodexDashPainter oldDelegate) => color != oldDelegate.color;
}

/// Pontos do aprimoramento ([on] de [of]), como nos cartões.
class _CodexRankDots extends StatelessWidget {
  final int on;
  final int of;
  const _CodexRankDots({required this.on, required this.of});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < of; i++)
        Container(
          key: ValueKey('codex-rank-dot-$on-$i-${i < on ? 'on' : 'off'}'),
          width: 9,
          height: 9,
          margin: EdgeInsets.only(right: i + 1 < of ? 4 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < on ? palette.gold : Colors.transparent,
            border: Border.all(color: i < on ? palette.gold : palette.creamMuted.withValues(alpha: .7)),
          ),
        ),
    ]);
  }
}
