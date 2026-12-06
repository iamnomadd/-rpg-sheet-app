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
            'Cada ramo junta habilidades com um nome e uma cor. As sem ramo ficam em "Geral".',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (character.skillTreeBranches.isEmpty) const Text('Nenhum ramo ainda.'),
          for (final branch in character.skillTreeBranches)
            Card(
              key: ValueKey('branch-${branch['id']}'),
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
                child: Row(children: [
                  PopupMenuButton<int>(
                    tooltip: 'Cor do ramo',
                    icon: Icon(Icons.circle, color: branchColor(branch)),
                    onSelected: (color) {
                      branch['color'] = color;
                      save();
                    },
                    itemBuilder: (_) => [
                      for (final color in skillTreeBranchColors)
                        PopupMenuItem(value: color.toARGB32(), child: Icon(Icons.circle, color: color)),
                    ],
                  ),
                  Expanded(
                    child: TextFormField(
                      key: ValueKey('branch-name-${branch['id']}'),
                      initialValue: branch['name']?.toString() ?? '',
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Nome do ramo'),
                      onChanged: (value) {
                        branch['name'] = value.trim().isEmpty ? 'Ramo' : value.trim();
                        save();
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'Apagar ramo',
                    onPressed: () {
                      removeSkillTreeBranch(character, branch['id']?.toString() ?? '');
                      save();
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ramo apagado. As habilidades dele foram para "Geral".')));
                    },
                    icon: const Icon(Icons.delete_outline),
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}
