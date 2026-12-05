import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/abyss_art_icon.dart';
import '../../app/abyss_theme.dart';
import '../../models/rpg_system.dart';
import '../../services/app_state.dart';
import '../../widgets/attribute_dice.dart';
import '../../widgets/card_spacing.dart';
import '../../widgets/dispose_on_removed.dart';
import '../../app/wide_layout.dart';

class SystemEditorScreen extends StatefulWidget {
  final RpgSystem system;

  const SystemEditorScreen({super.key, required this.system});

  @override
  State<SystemEditorScreen> createState() => _SystemEditorScreenState();
}

class _SystemEditorScreenState extends State<SystemEditorScreen> {
  late final TextEditingController name;
  late final TextEditingController description;
  late List<String> attributes;
  late List<String> skills;
  late List<String> resources;
  late List<String> sections;
  late List<int> dice;
  late Map<String, String> skillAttributes;
  late bool treeAttributeRequirement;
  late bool treeBranches;
  late bool treeRanks;
  late bool treeExclusive;
  late bool treeAbilityLink;

  // 1.3.90: modo dos atributos (valor ou dados, pega o maior).
  late String attributeMode;
  late int attributeDie;
  late final TextEditingController attributeMaxPoints;
  late final TextEditingController attributeFailMax;
  late final TextEditingController attributePartialMax;
  late final TextEditingController attributePointsTotal;

  final Map<String, String> _attributeRenames = {};
  final Map<String, String> _skillRenames = {};
  final Map<String, String> _resourceRenames = {};
  final Map<String, String> _sectionRenames = {};

  /// "Foto" do sistema como o _save grava; comparada ao sair (alterações não
  /// salvas). Depois de salvar, passa a ser o estado salvo.
  late String _savedSnapshot;

  /// Erro no campo "Nome do sistema".
  String? _nameError;
  final _nameFieldKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.system.name);
    description = TextEditingController(text: widget.system.description);
    attributes = [...widget.system.attributes];
    skills = [...widget.system.skills];
    resources = [...widget.system.resources];
    sections = [...widget.system.sections];
    dice = [...widget.system.dice];
    skillAttributes = {...widget.system.skillAttributes};
    treeAttributeRequirement = widget.system.treeAttributeRequirement;
    treeBranches = widget.system.treeBranches;
    // 1.3.78: "Tipos" foi unido ao Aprimoramento; um sistema salvo com
    // treeTiers ligado abre com o Aprimoramento ligado (ao salvar, só treeRanks).
    treeRanks = widget.system.treeRanks || widget.system.treeTiers;
    treeExclusive = widget.system.treeExclusive;
    treeAbilityLink = widget.system.treeAbilityLink;
    attributeMode = widget.system.attributeMode;
    attributeDie = widget.system.attributeDie;
    attributeMaxPoints = TextEditingController(text: '${widget.system.attributeMaxPoints}');
    attributeFailMax = TextEditingController(text: '${widget.system.attributeFailMax}');
    attributePartialMax = TextEditingController(text: '${widget.system.attributePartialMax}');
    attributePointsTotal = TextEditingController(text: '${widget.system.attributePointsTotal}');
    _savedSnapshot = _snapshot();
  }

  /// O sistema no formato que o _save grava.
  RpgSystem _currentSystem() => RpgSystem(
        id: widget.system.id,
        name: name.text.trim(),
        description: description.text.trim(),
        attributes: attributes,
        skills: skills,
        resources: resources,
        sections: sections,
        dice: dice,
        skillAttributes: pruneSkillAttributes(skills: skills, attributes: attributes, links: skillAttributes),
        treeAttributeRequirement: treeAttributeRequirement,
        treeBranches: treeBranches,
        treeRanks: treeRanks,
        treeExclusive: treeExclusive,
        treeAbilityLink: treeAbilityLink,
        // Valores inválidos voltam ao padrão (o RpgSystem valida).
        attributeMode: attributeMode,
        attributeDie: attributeDie,
        attributeMaxPoints: int.tryParse(attributeMaxPoints.text.trim()),
        attributeFailMax: int.tryParse(attributeFailMax.text.trim()),
        attributePartialMax: int.tryParse(attributePartialMax.text.trim()),
        attributePointsTotal: int.tryParse(attributePointsTotal.text.trim()),
      );

  String _snapshot() => jsonEncode(_currentSystem().toJson());

  bool get _hasUnsavedChanges => _snapshot() != _savedSnapshot;

  /// Sair do editor: sem alterações, sai direto; com alterações, pergunta.
  Future<void> _handlePop() async {
    if (!_hasUnsavedChanges) {
      Navigator.pop(context);
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Descartar alterações?'),
        content: const Text('As mudanças neste sistema ainda não foram salvas.'),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Continuar editando')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Sair sem salvar')),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    attributeMaxPoints.dispose();
    attributeFailMax.dispose();
    attributePartialMax.dispose();
    attributePointsTotal.dispose();
    super.dispose();
  }

  bool _alreadyExists(List<String> list, String value, {int? ignoreIndex}) {
    final normalized = value.trim().toLowerCase();
    for (var i = 0; i < list.length; i++) {
      if (i == ignoreIndex) continue;
      if (list[i].trim().toLowerCase() == normalized) return true;
    }
    return false;
  }

  /// Pede um nome. Valida antes de fechar (vazio → "Dê um nome."; outros
  /// erros vêm de [validate]); o erro aparece no campo e some ao digitar.
  Future<String?> _askText({
    required String title,
    required String label,
    String initial = '',
    String action = 'Salvar',
    String? Function(String value)? validate,
  }) async {
    final controller = TextEditingController(text: initial);
    String? error;
    final value = await showDialog<String>(
      context: context,
      // O campo é liberado só quando o diálogo sai da árvore (depois da
      // animação de saída).
      builder: (dialogContext) => DisposeOnRemoved(
        onRemoved: controller.dispose,
        child: StatefulBuilder(
          builder: (_, setDialogState) {
            void submit() {
              final text = controller.text.trim();
              final problem = text.isEmpty ? 'Dê um nome.' : validate?.call(text);
              if (problem != null) {
                setDialogState(() => error = problem);
                return;
              }
              Navigator.pop(dialogContext, text);
            }

            return AlertDialog(
              actionsOverflowDirection: VerticalDirection.up,
              title: Text(title),
              content: TextField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(labelText: label, errorText: error, errorMaxLines: 3),
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) {
                  if (error != null) setDialogState(() => error = null);
                },
                onSubmitted: (_) => submit(),
              ),
              actions: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: submit,
                  child: Text(action),
                ),
              ],
            );
          },
        ),
      ),
    );
    return value;
  }

  Future<void> _addTo(List<String> list, String title, String hint) async {
    final value = await _askText(
      title: title,
      label: hint,
      action: 'Adicionar',
      validate: (v) => _alreadyExists(list, v) ? '"$v" já existe nesta categoria.' : null,
    );
    if (value == null || value.isEmpty) return;

    setState(() => list.add(value));
  }

  Future<void> _editItem(
    List<String> list,
    int index,
    String title,
    String hint,
    Map<String, String> renameMap,
  ) async {
    final oldValue = list[index];
    final value = await _askText(
      title: title,
      label: hint,
      initial: oldValue,
      validate: (v) => _alreadyExists(list, v, ignoreIndex: index) ? '"$v" já existe nesta categoria.' : null,
    );
    if (value == null || value.isEmpty || value == oldValue) return;

    String originalValue = oldValue;
    for (final entry in renameMap.entries) {
      if (entry.value == oldValue) {
        originalValue = entry.key;
        break;
      }
    }
    renameMap.removeWhere((key, current) => current == oldValue && key != originalValue);
    renameMap[originalValue] = value;

    setState(() {
      list[index] = value;
      if (identical(list, skills)) skillAttributes = renameSkillInLinks(skillAttributes, oldValue, value);
      if (identical(list, attributes)) skillAttributes = renameAttributeInLinks(skillAttributes, oldValue, value);
    });
  }

  Future<void> _confirmDelete(List<String> list, int index, String type) async {
    final item = list[index];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: Text('Excluir $type?'),
        content: Text('"$item" será removido da estrutura do sistema. Dados já preenchidos em fichas antigas serão preservados internamente.'),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Excluir')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      list.removeAt(index);
      if (identical(list, skills)) skillAttributes = removeSkillFromLinks(skillAttributes, item);
      if (identical(list, attributes)) skillAttributes = removeAttributeFromLinks(skillAttributes, item);
    });
  }

  String? _skillAttributeSubtitle(String skill) {
    if (attributes.isEmpty) return null;
    final attribute = skillAttributes[skill];
    return attribute != null && attributes.contains(attribute) ? 'Atributo: $attribute' : 'Sem atributo';
  }

  Future<void> _pickSkillAttribute(int index) async {
    if (attributes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Adicione atributos ao sistema para vincular perícias.')),
      );
      return;
    }
    final skill = skills[index];
    final current = skillAttributes[skill];
    // '' representa "Sem atributo"; null significa que a janela foi fechada.
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('Atributo base de $skill'),
        children: [
          for (final option in ['', ...attributes])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, option),
              child: Row(children: [
                Icon(
                  (option.isEmpty ? current == null || !attributes.contains(current) : current == option)
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(option.isEmpty ? 'Sem atributo' : option)),
              ]),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    setState(() {
      if (choice.isEmpty) {
        skillAttributes = removeSkillFromLinks(skillAttributes, skill);
      } else {
        skillAttributes = {...skillAttributes, skill: choice};
      }
    });
  }

  void _reorder(List<String> list, int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final item = list.removeAt(oldIndex);
      list.insert(newIndex, item);
    });
  }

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
    final replace = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Aplicar estrutura inicial?'),
        content: const Text('Isso substitui atributos, perícias, recursos e seções que estão no editor. Nada é salvo até você tocar em Salvar sistema.'),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Aplicar')),
        ],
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

  Future<void> _save() async {
    final cleanName = name.text.trim();
    if (cleanName.isEmpty) {
      setState(() => _nameError = 'Informe um nome para o sistema.');
      final field = _nameFieldKey.currentContext;
      if (field != null) Scrollable.ensureVisible(field, duration: const Duration(milliseconds: 250));
      return;
    }

    final updated = _currentSystem();

    await context.read<AppState>().updateSystem(
          updated,
          attributeRenames: _attributeRenames,
          skillRenames: _skillRenames,
          resourceRenames: _resourceRenames,
          sectionRenames: _sectionRenames,
        );
    _savedSnapshot = _snapshot();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sistema salvo. Fichas vinculadas foram atualizadas.')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalItems = attributes.length + skills.length + resources.length + sections.length;

    return PopScope(
      // A saída (seta, botão/gesto voltar) passa por _handlePop, que pergunta
      // se houver alterações não salvas.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handlePop();
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(widget.system.id == 'generic' ? 'Sistema Padrão' : 'Editar sistema'),
        actions: [
          IconButton(
            onPressed: _save,
            tooltip: 'Salvar',
            icon: const Icon(Icons.check),
          ),
        ],
      ),
      body: CenteredContent(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AbyssArtIcon('assets/icons/sections/section_scene.webp', size: abyssArtTitleSize),
                      const SizedBox(width: 10),
                      const Expanded(child: AbyssTabTitle('Estrutura do sistema', compact: true)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _CountChip(label: 'Atributos', value: attributes.length),
                      _CountChip(label: 'Perícias', value: skills.length),
                      _CountChip(label: 'Recursos', value: resources.length),
                      _CountChip(label: 'Seções', value: sections.length),
                      _CountChip(label: 'Dados', value: dice.length),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('$totalItems elementos estruturais configurados.', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(textCapitalization: TextCapitalization.sentences, 
            key: _nameFieldKey,
            controller: name,
            decoration: InputDecoration(
              labelText: 'Nome do sistema',
              prefixIcon: const Icon(Icons.auto_awesome),
              errorText: _nameError,
            ),
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: 12),
          TextField(textCapitalization: TextCapitalization.sentences, 
            controller: description,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Descrição',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 20),
          const _BuilderHint(),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.dashboard_customize_outlined),
              title: const Text('Estrutura inicial'),
              subtitle: const Text('Aplicar uma base Padrão, d20 ou Narrativa e continuar personalizando.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _showStructurePresets,
            ),
          ),
          const SizedBox(height: 10),
          _EditorSection(
            title: 'Atributos',
            art: 'assets/icons/sections/section_status.webp',
            description: 'Características principais do personagem.',
            items: attributes,
            onAdd: () => _addTo(attributes, 'Novo atributo', 'Ex.: Força'),
            onEdit: (i) => _editItem(attributes, i, 'Editar atributo', 'Nome do atributo', _attributeRenames),
            onDelete: (i) => _confirmDelete(attributes, i, 'atributo'),
            onReorder: (a, b) => _reorder(attributes, a, b),
          ),
          _EditorSection(
            title: 'Perícias',
            art: 'assets/icons/sections/section_skills.webp',
            description: 'Perícias ou competências que o sistema utiliza.',
            items: skills,
            onAdd: () => _addTo(skills, 'Nova perícia', 'Ex.: Furtividade'),
            onEdit: (i) => _editItem(skills, i, 'Editar perícia', 'Nome da perícia', _skillRenames),
            onDelete: (i) => _confirmDelete(skills, i, 'perícia'),
            onReorder: (a, b) => _reorder(skills, a, b),
            subtitleFor: _skillAttributeSubtitle,
            onTapItem: _pickSkillAttribute,
          ),
          _EditorSection(
            title: 'Recursos',
            art: 'assets/icons/resources/res_life.webp',
            description: 'Recursos como Vida, Mana, Sanidade ou Estamina.',
            items: resources,
            onAdd: () => _addTo(resources, 'Novo recurso', 'Ex.: Sanidade'),
            onEdit: (i) => _editItem(resources, i, 'Editar recurso', 'Nome do recurso', _resourceRenames),
            onDelete: (i) => _confirmDelete(resources, i, 'recurso'),
            onReorder: (a, b) => _reorder(resources, a, b),
          ),
          _EditorSection(
            title: 'Seções da ficha',
            art: 'assets/icons/sections/section_sections.webp',
            description: 'Áreas personalizadas exibidas na aba Seções.',
            items: sections,
            onAdd: () => _addTo(sections, 'Nova seção', 'Ex.: Magias'),
            onEdit: (i) => _editItem(sections, i, 'Editar seção', 'Nome da seção', _sectionRenames),
            onDelete: (i) => _confirmDelete(sections, i, 'seção'),
            onReorder: (a, b) => _reorder(sections, a, b),
          ),
          // 1.3.90: modo dos atributos. "Valor" é o de sempre; "Dados" troca o
          // número por pontos (rola tantos dados e fica com o maior).
          Card(
            key: const ValueKey('attribute-mode-section'),
            margin: cardSpacingMargin,
            child: Padding(
              padding: abyssCardInset,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Row(children: [
                  AbyssArtIcon('assets/icons/attributes/attr_generic.webp', size: abyssArtTitleSize),
                  SizedBox(width: 10),
                  Expanded(child: AbyssTabTitle('Modo dos atributos', compact: true)),
                ]),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  key: const ValueKey('attribute-mode'),
                  segments: const [
                    ButtonSegment(value: 'value', label: Text('Valor')),
                    ButtonSegment(value: 'dice', label: Text('Dados (pega o maior)')),
                  ],
                  selected: {attributeMode},
                  showSelectedIcon: false,
                  onSelectionChanged: (value) => setState(() => attributeMode = value.first),
                ),
                if (attributeMode == 'dice') ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    key: const ValueKey('attribute-die'),
                    initialValue: attributeDie,
                    decoration: const InputDecoration(labelText: 'Dado'),
                    items: [for (final d in RpgSystem.attributeDice) DropdownMenuItem(value: d, child: Text('d$d'))],
                    onChanged: (value) => setState(() {
                      attributeDie = value ?? attributeDie;
                      // Ao trocar o dado, as faixas voltam ao padrão dele.
                      final (fail, partial) = RpgSystem.attributeDieDefaults[attributeDie]!;
                      attributeFailMax.text = '$fail';
                      attributePartialMax.text = '$partial';
                    }),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('attribute-max-points'),
                    controller: attributeMaxPoints,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Máximo de pontos por atributo', helperText: 'De 1 a 10'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('attribute-fail-max'),
                        controller: attributeFailMax,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Falha até'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('attribute-partial-max'),
                        controller: attributePartialMax,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Com problema até'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('attribute-points-total-field'),
                    controller: attributePointsTotal,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Pontos para distribuir (0 = livre)'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Text(attributeRangesPreview(_currentSystem()), key: const ValueKey('attribute-ranges-preview'), style: Theme.of(context).textTheme.bodySmall),
                ],
              ]),
            ),
          ),
          // Árvore de Habilidades (1.3.77): o sistema decide quais funções a
          // árvore mostra. Tudo desligado = árvore como antes da 1.3.76.
          Card(
            key: const ValueKey('tree-features-section'),
            margin: cardSpacingMargin,
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              initiallyExpanded: true,
              leading: const AbyssArtIcon('assets/icons/sections/section_tree.webp', size: abyssArtTitleSize),
              title: const AbyssTabTitle('Árvore de Habilidades', compact: true),
              subtitle: const Text('Funções extras da árvore. Desligar só esconde; nada é apagado.'),
              childrenPadding: const EdgeInsets.only(bottom: 8),
              children: [
                for (final (key, title, hint, value, set) in <(String, String, String, bool, void Function(bool))>[
                  ('tree-branches', 'Ramos', 'Divide a árvore em ramos com nome e cor.', treeBranches, (v) => treeBranches = v),
                  ('tree-ranks', 'Aprimoramento', 'Cada habilidade sobe até 3 pontos: Talento → Façanha → Lenda.', treeRanks, (v) => treeRanks = v),
                  ('tree-exclusive', 'Escolhas exclusivas', "Permite 'escolha uma das duas'.", treeExclusive, (v) => treeExclusive = v),
                  ('tree-attribute-requirement', 'Requisito de atributo', 'Exige um atributo mínimo para desbloquear.', treeAttributeRequirement, (v) => treeAttributeRequirement = v),
                  // 1.3.101: "Adicionar às Habilidades" saiu (a ligação vale sempre);
                  // o valor salvo em treeAbilityLink fica como está.
                ])
                  SwitchListTile(
                    key: ValueKey(key),
                    title: Text(title),
                    subtitle: Text(hint),
                    value: value,
                    onChanged: (v) => setState(() => set(v)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: const Text('Salvar sistema'),
          ),
        ],
      )),
    ),
    );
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
    return Chip(
      avatar: CircleAvatar(child: Text('$value')),
      label: Text(label),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _EditorSection extends StatelessWidget {
  final String title;

  /// Ilustração do título da seção (1.3.84).
  final String art;
  final String description;
  final List<String> items;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;
  final void Function(int oldIndex, int newIndex) onReorder;
  final String? Function(String item)? subtitleFor;
  final ValueChanged<int>? onTapItem;

  const _EditorSection({
    required this.title,
    required this.art,
    required this.description,
    required this.items,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onReorder,
    this.subtitleFor,
    this.onTapItem,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: cardSpacingMargin,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: true,
        leading: AbyssArtIcon(art, size: abyssArtTitleSize),
        title: Row(
          children: [
            Expanded(child: AbyssTabTitle(title, compact: true)),
            Badge(label: Text('${items.length}')),
          ],
        ),
        subtitle: Text(description),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Nenhum item configurado.'),
            )
          else
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: items.length,
              onReorder: onReorder,
              itemBuilder: (context, index) {
                final item = items[index];
                final subtitle = subtitleFor?.call(item);
                return ListTile(
                  key: ValueKey('$title-$item-$index'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.drag_indicator, size: 22),
                    ),
                  ),
                  title: Text(item),
                  subtitle: subtitle == null ? null : Text(subtitle),
                  onTap: onTapItem == null ? null : () => onTapItem!(index),
                  trailing: Wrap(
                    spacing: 0,
                    children: [
                      IconButton(
                        tooltip: 'Renomear',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => onEdit(index),
                      ),
                      IconButton(
                        tooltip: 'Excluir',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => onDelete(index),
                      ),
                    ],
                  ),
                );
              },
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Adicionar'),
            ),
          ),
        ],
      ),
    );
  }
}
