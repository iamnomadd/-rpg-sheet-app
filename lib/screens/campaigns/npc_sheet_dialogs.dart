part of 'npc_sheet_screen.dart';

// Diálogos da ficha de NPC: identidade, atributo, recurso, quantidade e condição.
// Movido de npc_sheet_screen.dart na 1.3.107, sem mudança de comportamento.
extension _NpcSheetDialogs on _NpcSheetScreenState {
  Future<void> _editIdentity(
      Campaign campaign, Map<String, dynamic> npc, Character sheet) async {
    final name = TextEditingController(text: sheet.name);
    final race = TextEditingController(text: sheet.race);
    final className = TextEditingController(text: sheet.className);
    final background = TextEditingController(text: sheet.background);
    final level = TextEditingController(text: '${sheet.level}');
    String kind = '${npc['kind'] ?? 'NPC'}';
    final ok = await showSurgeDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
          builder: (context, setD) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Identidade do NPC'),
                contentPadding: kKeyboardFormDialogPadding,
                content: KeyboardFormContent(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Nome')),
                  const SizedBox(height: 10),
                  AbyssDropdownField<String>(style: abyssFieldValueStyle(context), 
                      initialValue: kind,
                      items: const ['NPC', 'Monstro', 'Aliado', 'Chefe']
                          .map(
                              (e) => DropdownMenuItem(value: e, child: Text(e)))
                          .toList(),
                      onChanged: (v) => setD(() => kind = v ?? kind),
                      decoration: const InputDecoration(labelText: 'Tipo')),
                  const SizedBox(height: 10),
                  TextField(
                      controller: race,
                      decoration:
                          const InputDecoration(labelText: 'Raça / espécie')),
                  const SizedBox(height: 10),
                  TextField(
                      controller: className,
                      decoration: const InputDecoration(
                          labelText: 'Classe / arquétipo')),
                  const SizedBox(height: 10),
                  TextField(
                      controller: background,
                      decoration: const InputDecoration(
                          labelText: 'Antecedente / identidade')),
                  const SizedBox(height: 10),
                  TextField(
                      controller: level,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Nível')),
                ])),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(d, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(d, true),
                      child: const Text('Salvar')),
                ]),
              )),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      sheet.name = name.text.trim();
      sheet.race = race.text.trim();
      sheet.className = className.text.trim();
      sheet.background = background.text.trim();
      sheet.level =
          (int.tryParse(level.text.trim()) ?? sheet.level).clamp(1, 999);
      npc['kind'] = kind;
      await _save(campaign, npc, sheet);
    }
    name.dispose();
    race.dispose();
    className.dispose();
    background.dispose();
    level.dispose();
  }

  Future<void> _editAttribute(Campaign campaign, Map<String, dynamic> npc,
      Character sheet, String key) async {
    // 1.3.91: no modo dados, o mesmo seletor de pontos da ficha.
    final system = context.read<AppState>().systems.where((s) => s.id == sheet.systemId).firstOrNull;
    if (system != null && system.attributeDiceMode) {
      final others = attributePointsUsed(system, sheet.attributes) - (system.attributes.contains(key) ? attributeDicePoints(system, sheet.attributes[key] ?? 0) : 0);
      final points = await showAttributePointsPicker(context, system, name: key, current: sheet.attributes[key] ?? 0, otherPoints: others);
      if (points == null || !mounted) return;
      sheet.attributes[key] = points;
      await _save(campaign, npc, sheet);
      return;
    }
    final c = TextEditingController(text: '${sheet.attributes[key] ?? 0}');
    final v = await showSurgeDialog<int>(
        context: context,
        builder: (d) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: Text('Atributo $key'),
                contentPadding: kKeyboardFormDialogPadding,
                content: KeyboardFormContent(child: TextField(
                    controller: c,
                    keyboardType: TextInputType.number,
                    autofocus: true)),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(d),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () =>
                          Navigator.pop(d, int.tryParse(c.text.trim())),
                      child: const Text('Salvar'))
                ])));
    if (v != null) {
      sheet.attributes[key] = v;
      await _save(campaign, npc, sheet);
    }
  }

  Future<void> _editResource(Campaign campaign, Map<String, dynamic> npc,
      Character sheet, String key) async {
    final isLife = isLifeResourceKey(key);
    final vida = isLife ? readVida(sheet) : null;
    final current = vida?.current ?? sheet.resourceValues[key] ?? 0;
    final maximum = vida?.max ?? sheet.resourceMaxValues[key] ?? current;
    final value = TextEditingController(text: '$current');
    final max = TextEditingController(text: '$maximum');

    final confirmed = await showSurgeDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          actionsOverflowDirection: VerticalDirection.up,
          title: Text('Configurar $key'),
          contentPadding: kKeyboardFormDialogPadding,
          content: KeyboardFormContent(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: value,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Valor atual'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: max,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Valor máximo'),
              ),
              if (key.toLowerCase() == 'vida') ...[
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Ajuste rápido',
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.heart_broken_outlined),
                        label: const Text('Receber dano'),
                        onPressed: () async {
                          final amount = await _askResourceAmount(
                            context,
                            title: 'Receber dano',
                            label: 'Dano recebido',
                          );
                          if (amount == null) return;
                          final base = int.tryParse(value.text) ?? current;
                          final limit = (int.tryParse(max.text) ?? maximum)
                              .clamp(0, 999999)
                              .toInt();
                          setDialogState(() {
                            value.text = applyResourceDelta(
                              current: base,
                              maximum: limit,
                              delta: -amount,
                            ).toString();
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.favorite_outline),
                        label: const Text('Curar'),
                        onPressed: () async {
                          final amount = await _askResourceAmount(
                            context,
                            title: 'Curar',
                            label: 'Vida recuperada',
                          );
                          if (amount == null) return;
                          final base = int.tryParse(value.text) ?? current;
                          final limit = (int.tryParse(max.text) ?? maximum)
                              .clamp(0, 999999)
                              .toInt();
                          setDialogState(() {
                            value.text = applyResourceDelta(
                              current: base,
                              maximum: limit,
                              delta: amount,
                            ).toString();
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ],
          )),
          actions: abyssDialogActions([
            OutlinedButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Salvar'),
            ),
          ]),
        ),
      ),
    );

    if (confirmed == true) {
      final newMax =
          (int.tryParse(max.text) ?? maximum).clamp(0, 999999).toInt();
      final newValue =
          (int.tryParse(value.text) ?? current).clamp(0, newMax).toInt();
      if (isLife) {
        // Vida e PV ficam iguais: grava na chave de vida resolvida, espelha
        // 'Vida' se existir e mantém hp/maxHp.
        applyVida(sheet, ResourceValues(current: newValue, max: newMax));
      } else {
        sheet.resourceValues[key] = newValue;
        sheet.resourceMaxValues[key] = newMax;
      }
      await _save(campaign, npc, sheet);
    }

    value.dispose();
    max.dispose();
  }

  Future<int?> _askResourceAmount(
    BuildContext context, {
    required String title,
    required String label,
  }) async {
    final controller = TextEditingController();
    final result = await showSurgeDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: Text(title),
        contentPadding: kKeyboardFormDialogPadding,
        content: KeyboardFormContent(child: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label, hintText: 'Ex.: 15'),
        )),
        actions: abyssDialogActions([
          OutlinedButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final amount = int.tryParse(controller.text.trim());
              if (amount == null || amount < 0) return;
              Navigator.pop(dialogContext, amount);
            },
            child: const Text('Aplicar'),
          ),
        ]),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _chooseCondition(
      Campaign campaign, Map<String, dynamic> npc, Character sheet) async {
    final name = await showSurgeDialog<String>(
        context: context,
        builder: (d) =>
            SimpleDialog(title: const Text('Adicionar condição'), children: [
              ...conditionPresets
                  .where((p) => !sheet.conditions.contains(p.name))
                  .map((p) => SimpleDialogOption(
                      onPressed: () => Navigator.pop(d, p.name),
                      child: Row(children: [
                        ConditionIcon(p.name, size: 24),
                        const SizedBox(width: 10),
                        Text(p.name)
                      ]))),
              SimpleDialogOption(
                  onPressed: () async {
                    final ctrl = TextEditingController();
                    final x = await showSurgeDialog<String>(
                        context: d,
                        builder: (x) => AlertDialog(
                                actionsOverflowDirection: VerticalDirection.up,
                                title: const Text('Condição personalizada'),
                                contentPadding: kKeyboardFormDialogPadding,
                                content: KeyboardFormContent(child: TextField(
                                    controller: ctrl, autofocus: true)),
                                actions: abyssDialogActions([
                                  FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(x, ctrl.text.trim()),
                                      child: const Text('Adicionar'))
                                ])));
                    if (d.mounted) Navigator.pop(d, x);
                  },
                  child: const Row(children: [
                    Icon(Icons.add),
                    SizedBox(width: 10),
                    Text('Personalizada')
                  ]))
            ]));
    if (name != null && name.isNotEmpty && !sheet.conditions.contains(name)) {
      sheet.conditions.add(name);
      await _save(campaign, npc, sheet);
    }
  }
}
