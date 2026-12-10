part of 'skill_tree_screen.dart';

// Tela dos ramos da árvore. Movido de skill_tree_screen.dart na 1.3.104, sem
// mudança de comportamento.

/// Ramos da árvore: criar, renomear, escolher a cor e apagar (os nós do ramo
/// apagado vão para "Geral"). Sem diálogos: tudo na própria lista.
class _SkillTreeBranchesScreen extends StatelessWidget {
  final String characterId;
  const _SkillTreeBranchesScreen({required this.characterId});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final character = state.characters.where((c) => c.id == characterId).firstOrNull;
    if (character == null) return const Scaffold(body: Center(child: Text('Ficha não encontrada.')));
    Future<void> save() => context.read<AppState>().updateCharacter(character);
    return Scaffold(
      appBar: AppBar(title: const Text('Ramos da árvore')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          addSkillTreeBranch(character);
          save();
        },
        icon: const Icon(Icons.add),
        label: const Text('Novo ramo'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Text(
            'Cada ramo junta habilidades com um nome, uma cor e um resumo (opcional, aparece no Codex). As sem ramo ficam em "Geral".',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (character.skillTreeBranches.isEmpty) const Text('Nenhum ramo ainda.'),
          for (final branch in character.skillTreeBranches)
            Card(
              key: ValueKey('branch-${branch['id']}'),
              // 2.6.0: o mesmo espaço entre cards do resto do app
              // ([cardSpacing], card_spacing.dart).
              margin: cardSpacingMargin,
              // 2.6.0: 16 em cima/embaixo e 12 nas laterais (o rótulo flutuante
              // "Nome do ramo" não encosta na moldura); círculo e lixeira
              // centralizados com os dois campos, a 12 px deles.
              child: Padding(
                key: ValueKey('branch-card-padding-${branch['id']}'),
                padding: skillTreeBranchCardPadding,
                child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  // 2.5.0: grade 4×4 com as 16 cores + "Cor personalizada".
                  IconButton(
                    key: ValueKey('branch-color-button-${branch['id']}'),
                    tooltip: 'Cor do ramo',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    icon: _BranchColorDot(color: branchColor(branch)),
                    onPressed: () async {
                      final color = await showSkillTreeBranchColorPicker(context, branchColor(branch));
                      if (color == null) return;
                      branch['color'] = color;
                      save();
                    },
                  ),
                  const SizedBox(width: skillTreeBranchSideGap),
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextFormField(
                        key: ValueKey('branch-name-${branch['id']}'),
                        initialValue: branch['name']?.toString() ?? '',
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(labelText: 'Nome do ramo'),
                        onChanged: (value) {
                          branch['name'] = value.trim().isEmpty ? 'Ramo' : value.trim();
                          save();
                        },
                      ),
                      // 2.0.8: resumo opcional do ramo (aparece no Códice; vazio
                      // = o padrão pelo nome, quando houver).
                      const SizedBox(height: 14),
                      TextFormField(
                        key: ValueKey('branch-description-${branch['id']}'),
                        initialValue: branch['description']?.toString() ?? '',
                        textCapitalization: TextCapitalization.sentences,
                        minLines: 3,
                        maxLines: 5,
                        decoration: const InputDecoration(labelText: 'Resumo', hintText: 'Opcional'),
                        onChanged: (value) {
                          if (value.trim().isEmpty) {
                            branch.remove('description');
                          } else {
                            branch['description'] = value.trim();
                          }
                          save();
                        },
                      ),
                    ]),
                  ),
                  const SizedBox(width: skillTreeBranchSideGap),
                  IconButton(
                    tooltip: 'Apagar ramo',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    onPressed: () {
                      removeSkillTreeBranch(character, branch['id']?.toString() ?? '');
                      save();
                      showGrimorioNotice(context, 'Ramo apagado. As habilidades dele foram para "Geral".', kind: GrimorioNoticeKind.success);
                    },
                    icon: const DeleteIcon(),
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

/// 2.6.0 — respiro interno do card de ramo e espaços do círculo e da lixeira.
const skillTreeBranchCardPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 16);
const skillTreeBranchSideGap = 12.0;

/// Círculo da cor do ramo (20 px); perto da cor de alerta, com o contorno
/// fino em cream a 40% ([skillTreeBranchNearAlert]).
class _BranchColorDot extends StatelessWidget {
  final Color color;
  const _BranchColorDot({required this.color});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final near = skillTreeBranchNearAlert(color, palette.danger);
    return Container(
      key: const ValueKey('branch-color-dot'),
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: near ? Border.all(color: skillTreeNearAlertOutline(palette), width: 1) : null,
      ),
    );
  }
}
