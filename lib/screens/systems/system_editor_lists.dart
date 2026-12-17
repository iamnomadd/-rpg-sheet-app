part of 'system_editor_screen.dart';

// Listas do editor de sistema (atributos, perícias, recursos e seções): adicionar, renomear, excluir, reordenar e atributo da perícia.
// Movido de system_editor_screen.dart na 1.3.110, sem mudança de comportamento.
mixin _SystemEditorLists on _SystemEditorStateBase {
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
    final value = await showSurgeDialog<String>(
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
              contentPadding: kKeyboardFormDialogPadding,
              content: KeyboardFormContent(child: TextField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(labelText: label, errorText: error, errorMaxLines: 3),
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) {
                  if (error != null) setDialogState(() => error = null);
                },
                onSubmitted: (_) => submit(),
              )),
              actions: abyssDialogActions([
                OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: submit,
                  child: Text(action),
                ),
              ]),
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
    final confirmed = await showSurgeDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: Text('Excluir $type?'),
        content: Text('"$item" será removido da estrutura do sistema. Dados já preenchidos em fichas antigas serão preservados internamente.'),
        actions: abyssDialogActions([
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          DangerButton(onPressed: () => Navigator.pop(context, true), label: 'Excluir'),
        ]),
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
      showGrimorioNotice(context, 'Adicione atributos ao sistema para vincular perícias.', kind: GrimorioNoticeKind.warning);
      return;
    }
    final skill = skills[index];
    final current = skillAttributes[skill];
    // '' representa "Sem atributo"; null significa que a janela foi fechada.
    final choice = await showSurgeDialog<String>(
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
}
