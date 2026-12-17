part of 'system_editor_screen.dart';

// Estruturas prontas do editor de sistema e os widgets de dica e contador.
// Movido de system_editor_screen.dart na 1.3.110, sem mudança de comportamento.
mixin _SystemEditorPresets on _SystemEditorStateBase {
  Future<void> _applyStarterStructure(String type) async {
    final preset = switch (type) {
      'narrative' => <String, List<String>>{
          'attributes': ['Corpo', 'Mente', 'Presença'],
          'skills': ['Ação', 'Conhecimento', 'Influência', 'Percepção'],
          'resources': ['Vida', 'Energia'],
          'sections': ['História', 'Relações', 'Anotações'],
        },
      'd20' => <String, List<String>>{
          'attributes': ['Força', 'Destreza', 'Constituição', 'Inteligência', 'Sabedoria', 'Carisma'],
          'skills': ['Atletismo', 'Furtividade', 'Investigação', 'Percepção', 'Persuasão', 'Sobrevivência'],
          'resources': ['Vida', 'Energia'],
          'sections': ['Defesa', 'Proficiências', 'Traços', 'Anotações'],
        },
      _ => <String, List<String>>{
          'attributes': ['FOR', 'DES', 'CON', 'INT', 'SAB', 'CAR'],
          'skills': [],
          'resources': ['Vida', 'Energia'],
          'sections': ['História', 'Traços', 'Anotações'],
        },
    };
    final replace = await showSurgeDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Aplicar estrutura inicial?'),
        content: const Text('Isso substitui atributos, perícias, recursos e seções que estão no editor. Nada é salvo até você tocar em Salvar sistema.'),
        actions: abyssDialogActions([
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Aplicar')),
        ]),
      ),
    );
    if (replace != true) return;
    setState(() {
      attributes = [...preset['attributes']!];
      skills = [...preset['skills']!];
      resources = [...preset['resources']!];
      sections = [...preset['sections']!];
      skillAttributes = pruneSkillAttributes(skills: skills, attributes: attributes, links: skillAttributes);
      _attributeRenames.clear();
      _skillRenames.clear();
      _resourceRenames.clear();
      _sectionRenames.clear();
    });
  }

  Future<void> _showStructurePresets() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Estruturas iniciais', style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Comece com uma base e personalize cada parte depois.'),
            const SizedBox(height: 12),
            ListTile(leading: const Icon(Icons.public), title: const Text('Padrão flexível'), subtitle: const Text('6 atributos • Vida e Energia • estrutura genérica'), onTap: () => Navigator.pop(sheetContext, 'standard')),
            ListTile(leading: const Icon(Icons.casino_outlined), title: const Text('Base d20'), subtitle: const Text('6 atributos clássicos • perícias essenciais • defesa e traços'), onTap: () => Navigator.pop(sheetContext, 'd20')),
            ListTile(leading: const Icon(Icons.menu_book_outlined), title: const Text('Narrativo'), subtitle: const Text('3 atributos • poucas perícias • foco em história e relações'), onTap: () => Navigator.pop(sheetContext, 'narrative')),
          ]),
        ),
      ),
    );
    if (selected != null && mounted) await _applyStarterStructure(selected);
  }
}

class _BuilderHint extends StatelessWidget {
  const _BuilderHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.touch_app_outlined, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text('Use o lápis para renomear. Arraste pelo indicador para reorganizar a ordem exibida na ficha.'),
          ),
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  final String label;
  final int value;

  const _CountChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    // 2.6.0: o número sai do avatar do Chip e vai para o conteúdo (círculo
    // de 28 px + rótulo), sem o corte do avatar.
    return Chip(
      label: Row(mainAxisSize: MainAxisSize.min, children: [
        CountBadge.number(value, key: ValueKey('count-chip-$label')),
        const SizedBox(width: 8),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ]),
      visualDensity: VisualDensity.compact,
    );
  }
}

/// 2.10.0 — chips da "Estrutura do sistema" centralizados no card, em duas
/// colunas iguais; com número ímpar, o último fica sozinho no centro da linha
/// de baixo (como os atributos na ficha: 5 chips = 2 + 2 + 1).
class _CountChipGrid extends StatelessWidget {
  final List<Widget> chips;

  const _CountChipGrid({super.key, required this.chips});

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final column = (constraints.maxWidth - _gap) / 2;
      Widget cell(Widget chip) => SizedBox(width: column, child: Center(child: chip));
      final rows = <Widget>[];
      for (var i = 0; i < chips.length; i += 2) {
        if (rows.isNotEmpty) rows.add(const SizedBox(height: _gap));
        rows.add(Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: i + 1 < chips.length
              ? [cell(chips[i]), const SizedBox(width: _gap), cell(chips[i + 1])]
              : [cell(chips[i])],
        ));
      }
      return Column(mainAxisSize: MainAxisSize.min, children: rows);
    });
  }
}
