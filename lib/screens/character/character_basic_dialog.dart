part of 'character_screen.dart';

// 2.7.0 — "Dados do personagem" como carta de tarô: selo do lápis, faixa
// "Dados do personagem" e os mesmos campos de antes (sem mudar campos,
// validação nem gravação). Nome e Jogador na largura toda; Classe e Raça lado
// a lado; Antecedente na largura toda; Nível e Deslocamento (m) lado a lado.
// Em tela estreita ou com texto grande, os pares ficam um embaixo do outro.
// "Cancelar" e "Salvar" ficam fora da carta, embaixo ("Cancelar" faz o papel
// do "Fechar").

/// Largura mínima do conteúdo da carta para os pares lado a lado.
const double characterBasicPairMinWidth = 300;

/// Escala de texto acima da qual os pares ficam empilhados.
const double characterBasicPairMaxTextScale = 1.3;

class _CharacterBasicDialog extends StatelessWidget {
  final TextEditingController name;
  final TextEditingController player;
  final TextEditingController className;
  final TextEditingController race;
  final TextEditingController background;
  final TextEditingController level;
  final TextEditingController movement;
  final bool reduceMotion;

  const _CharacterBasicDialog({
    required this.name,
    required this.player,
    required this.className,
    required this.race,
    required this.background,
    required this.level,
    required this.movement,
    required this.reduceMotion,
  });

  static Widget _field(TextEditingController controller, String label, {Key? key, TextInputType? keyboardType}) => TextField(
        key: key,
        controller: controller,
        keyboardType: keyboardType,
        textCapitalization: keyboardType == null ? TextCapitalization.sentences : TextCapitalization.none,
        decoration: InputDecoration(labelText: label),
      );

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    Widget pair(Key key, Widget a, Widget b) => LayoutBuilder(
          key: key,
          builder: (context, constraints) {
            final side = constraints.maxWidth >= characterBasicPairMinWidth && textScale <= characterBasicPairMaxTextScale;
            if (side) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: a),
                const SizedBox(width: 10),
                Expanded(child: b),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 10), b]);
          },
        );
    return TarotDialog(
      scrollKey: const ValueKey('character-basic-dialog'),
      reduceMotion: reduceMotion,
      showClose: false,
      // 2.8.0: formulário (rolar não tira o foco; com teclado, só os campos rolam).
      form: true,
      card: TarotCard(
        seal: TarotSeal.pencil,
        title: 'Dados do personagem',
        children: [
          _field(name, 'Nome', key: const ValueKey('character-basic-name')),
          const SizedBox(height: 10),
          _field(player, 'Jogador', key: const ValueKey('character-basic-player')),
          const SizedBox(height: 10),
          pair(
            const ValueKey('character-basic-class-race'),
            _field(className, 'Classe', key: const ValueKey('character-basic-class')),
            _field(race, 'Raça', key: const ValueKey('character-basic-race')),
          ),
          const SizedBox(height: 10),
          _field(background, 'Antecedente', key: const ValueKey('character-basic-background')),
          const SizedBox(height: 10),
          pair(
            const ValueKey('character-basic-level-movement'),
            _field(level, 'Nível', key: const ValueKey('character-basic-level'), keyboardType: TextInputType.number),
            _field(movement, 'Deslocamento (m)', key: const ValueKey('character-movement'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          ),
        ],
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salvar')),
      ],
    );
  }
}
