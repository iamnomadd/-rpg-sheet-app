import 'dart:convert';

import 'package:flutter/material.dart';
import '../../widgets/abyss_dropdown.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:provider/provider.dart';

import '../../app/abyss_art_icon.dart';
import '../../app/abyss_theme.dart';
import '../../models/rpg_system.dart';
import '../../services/app_state.dart';
import '../../widgets/attribute_dice.dart';
import '../../widgets/card_spacing.dart';
import '../../widgets/dispose_on_removed.dart';
import '../../app/wide_layout.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/danger_button.dart';
import '../../widgets/count_badge.dart';
import '../../widgets/short_buttons.dart';
import '../../widgets/keyboard_form.dart';
import '../../widgets/surge_dialog.dart';

part 'system_editor_lists.dart';
part 'system_editor_presets.dart';

class SystemEditorScreen extends StatefulWidget {
  final RpgSystem system;

  /// 2.5.0: abre já rolado até "Seções da ficha" (atalho do Codex da aba
  /// Seções da ficha).
  final bool openSections;

  const SystemEditorScreen({super.key, required this.system, this.openSections = false});

  @override
  State<SystemEditorScreen> createState() => _SystemEditorScreenState();
}

class _SystemEditorScreenState extends _SystemEditorStateBase with _SystemEditorLists, _SystemEditorPresets {
  final _scroll = ScrollController();
  final _sectionsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.openSections) WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSections());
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
    final discard = await showSurgeDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Descartar alterações?'),
        content: const Text('As mudanças neste sistema ainda não foram salvas.'),
        actions: abyssDialogActions([
          OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Continuar editando')),
          DangerButton(onPressed: () => Navigator.pop(dialogContext, true), label: 'Sair sem salvar', icon: const Icon(Icons.logout)),
        ]),
      ),
    );
    if (discard == true && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _scroll.dispose();
    name.dispose();
    description.dispose();
    attributeMaxPoints.dispose();
    attributeFailMax.dispose();
    attributePartialMax.dispose();
    attributePointsTotal.dispose();
    super.dispose();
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
      showGrimorioNotice(context, 'Sistema salvo. Fichas vinculadas foram atualizadas.', kind: GrimorioNoticeKind.success);
      Navigator.pop(context);
    }
  }

  /// 2.5.0: rola até o card "Seções da ficha". A lista monta só o que está
  /// perto da tela, então desce de tela em tela até o card existir.
  Future<void> _scrollToSections() async {
    for (var i = 0; i < 40 && mounted && _scroll.hasClients; i++) {
      final position = _scroll.position;
      if (_revealSections(position)) return;
      if (position.pixels >= position.maxScrollExtent) return;
      _scroll.jumpTo((position.pixels + position.viewportDimension * .8).clamp(0.0, position.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  /// Mostra o card de Seções no topo (com um respiro), se ele já existe.
  bool _revealSections(ScrollPosition position) {
    final box = _sectionsKey.currentContext?.findRenderObject();
    final viewport = box == null ? null : RenderAbstractViewport.maybeOf(box);
    if (box == null || viewport == null) return false;
    final target = viewport.getOffsetToReveal(box, 0).offset - 12;
    _scroll.jumpTo(target.clamp(position.minScrollExtent, position.maxScrollExtent).toDouble());
    return true;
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
        controller: _scroll,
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
                  // 2.10.0: duas colunas iguais, centralizadas; o último
                  // chip (ímpar) no centro da linha de baixo.
                  _CountChipGrid(
                    key: const ValueKey('count-chip-grid'),
                    chips: [
                      _CountChip(label: 'Atributos', value: attributes.length),
                      _CountChip(label: 'Perícias', value: skills.length),
                      _CountChip(label: 'Recursos', value: resources.length),
                      _CountChip(label: 'Seções', value: sections.length),
                      _CountChip(label: 'Dados', value: dice.length),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Center(child: Text('$totalItems elementos estruturais configurados.', key: const ValueKey('structure-total'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall)),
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
            minLines: 3,
            maxLines: 6,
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
            key: _sectionsKey,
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
                  AbyssDropdownField<int>(style: abyssFieldValueStyle(context), 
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


/// Campos do [_SystemEditorScreenState] (1.3.110: separados para os mixins
/// dos arquivos `part` usarem; nomes, tipos e valores iniciais iguais).
abstract class _SystemEditorStateBase extends State<SystemEditorScreen> {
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
    super.key,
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
            // 2.5.0: contador no esquema dos selos (antes o Badge rosa).
            CountBadge.number(items.length, key: ValueKey('section-count-$title')),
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
                        icon: const EditIcon(),
                        onPressed: () => onEdit(index),
                      ),
                      IconButton(
                        tooltip: 'Excluir',
                        icon: const DeleteIcon(),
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
