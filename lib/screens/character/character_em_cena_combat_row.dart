part of 'character_screen.dart';

// 2.16.0: a partir do tablet, o personagem 2D e as barras de recursos
// (Vida e Energia) ficam lado a lado no Em Cena, no lugar do 2D. As barras
// não se repetem depois. (2.17.0: separado de character_em_cena.dart, sem
// mudar o comportamento.)

/// Barras que vão ao lado do 2D (na ordem do Em Cena); vazio no celular ou
/// sem o 2D visível.
List<String> _emCenaSideBars(List<String> visible, double width) =>
    isTabletOrLarger(width) && visible.contains('combatCharacter')
        ? [for (final id in visible) if (id == 'health' || id == 'energy') id]
        : const <String>[];

/// Linha "2D + barras": o 2D à esquerda e as barras empilhadas à direita.
class _EmCenaCombatRow extends StatelessWidget {
  final String id;
  final List<String> bars;
  final Widget Function(String id) card;
  const _EmCenaCombatRow({super.key, required this.id, required this.bars, required this.card});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: KeyedSubtree(key: ValueKey('general-item-$id'), child: card(id))),
        const SizedBox(width: 10),
        Expanded(child: Column(children: [
          for (final (i, bar) in bars.indexed)
            Padding(
              key: ValueKey('general-item-$bar'),
              padding: EdgeInsets.only(bottom: i == bars.length - 1 ? 0 : 10),
              child: card(bar),
            ),
        ])),
      ]),
    );
  }
}
