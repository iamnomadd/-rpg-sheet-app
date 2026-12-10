part of 'character_screen.dart';

class _SkillsTab extends StatelessWidget {
  final Character character;
  final RpgSystem system;
  final Future<void> Function(Character, String) onToggle;
  const _SkillsTab({required this.character, required this.system, required this.onToggle});

  Future<void> _rollFromSheet(BuildContext context, String skill) async {
    final choice = await showSkillRollSheet(context, system: system, character: character, skillName: skill);
    if (choice == null || !context.mounted) return;
    rollSkill(context, character: character, skillName: skill, attribute: choice.attribute, mode: choice.mode);
  }

  void _tapSkill(BuildContext context, String skill) {
    final attribute = resolveSkillRoll(system, character, skill);
    if (attribute == null) {
      _rollFromSheet(context, skill);
      return;
    }
    rollSkill(context, character: character, skillName: skill, attribute: attribute);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      const AbyssTabTitle('Perícias do sistema'),
      const SizedBox(height: 8),
      if (system.skills.isNotEmpty) ...[
        Text(
          'Toque para rolar · segure para escolher atributo e modo',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
      ],
      if (system.skills.isEmpty) const Text('Este sistema não possui perícias configuradas.')
      else ...[
        // Treinadas (marcadas) e Outras, cada bloco na ordem do sistema.
        for (final (title, trained) in [('Treinadas', true), ('Outras', false)])
          if (system.skills.any((skill) => character.skills.contains(skill) == trained)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            ...system.skills.where((skill) => character.skills.contains(skill) == trained).map((skill) => _skillTile(context, skill)),
          ],
      ],
    ]);
  }

  Widget _skillTile(BuildContext context, String skill) {
    final attribute = resolveSkillRoll(system, character, skill);
    return Card(margin: cardSpacingMargin, child: ListTile(
      // 1.3.83: ícone ilustrado da perícia (pelo nome).
      leading: SkillArtIcon(skill, size: 32),
      title: Text(skill),
      subtitle: Text(
        attribute == null ? 'Segure para escolher o atributo' : 'Rola com $attribute',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      trailing: Checkbox(
        value: character.skills.contains(skill),
        onChanged: (_) => onToggle(character, skill),
        semanticLabel: 'Treinada em $skill',
      ),
      onTap: () => _tapSkill(context, skill),
      onLongPress: () => _rollFromSheet(context, skill),
    ));
  }
}

/// 2.5.0: textos do Codex da aba Seções.
const sectionsCodexTexts = [
  'Seções são campos de texto livre definidos pelo sistema, como História, Aparência ou Anotações.',
  'Toque numa seção para escrever. O texto fica salvo só nesta ficha.',
  'Para criar, renomear ou reordenar seções, edite o sistema. A mudança vale para todas as fichas dele.',
];

class _SectionsTab extends StatelessWidget {
  final Character character;
  final RpgSystem system;
  final Future<void> Function(Character, String) onEdit;
  const _SectionsTab({required this.character, required this.system, required this.onEdit});

  /// O atalho para o editor só aparece quando o sistema mostrado é o da
  /// ficha (sem o sistema da ficha, a tela usa outro como reserva, e editar
  /// esse mudaria fichas que não são desta).
  bool get _canEditSystem => system.id == character.systemId;

  Future<void> _showSectionsCodex(BuildContext context) async {
    final openEditor = await showDialog<bool>(
      context: context,
      // 2.6.0: o conteúdo de antes dentro da carta de tarô (selo do Codex).
      builder: (dialogContext) => TarotDialog(
        key: const ValueKey('sections-codex-dialog'),
        reduceMotion: context.read<AppState>().reduceAnimations,
        card: TarotCard(
          seal: TarotSeal.codex,
          title: 'Codex',
          children: [
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, text) in sectionsCodexTexts.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                Text(text, key: ValueKey('sections-codex-text-$i')),
              ],
            ]),
          ],
        ),
        actions: [
          if (_canEditSystem)
            OutlinedButton.icon(
              key: const ValueKey('sections-codex-edit-system'),
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar seções do sistema'),
            ),
          FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fechar')),
        ],
      ),
    );
    if (openEditor != true || !context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SystemEditorScreen(system: system, openSections: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      // 2.5.0: no lugar do chip com o nome do sistema, o botão Codex. Texto
      // maior: o botão desce de linha em vez de passar da tela.
      Wrap(
        key: const ValueKey('sections-header'),
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          const AbyssTabTitle('Seções da ficha'),
          OutlinedButton.icon(
            key: const ValueKey('sections-codex'),
            onPressed: () => _showSectionsCodex(context),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: const Text('Codex'),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (system.sections.isEmpty) const Text('Este sistema não possui seções configuradas.'),
      ...system.sections.map((section) => Card(
        margin: cardSpacingMargin,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          title: Text(section, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            (character.sectionNotes[section] ?? '').isEmpty ? 'Toque para preencher.' : character.sectionNotes[section]!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const EditIcon(),
          onTap: () => onEdit(character, section),
        ),
      )),
    ]);
  }
}
