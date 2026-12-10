part of 'npc_sheet_screen.dart';

// Abas Status, Ações, listas (habilidades e itens) e Notas da ficha de NPC.
// Movido de npc_sheet_screen.dart na 1.3.107, sem mudança de comportamento.
extension _NpcSheetTabs on _NpcSheetScreenState {
  Widget _status(
          Campaign campaign, Map<String, dynamic> npc, Character sheet) =>
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            AbyssArtIcon(abyssMasterArt('master_conditions'),
                size: abyssArtTitleSize),
            const SizedBox(width: 8),
            const Expanded(child: AbyssTabTitle('Condições ativas')),
          ]),
          const SizedBox(height: 8),
          if (sheet.conditions.isEmpty)
            const Card(
                child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Nenhuma condição ativa.'))),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: sheet.conditions
                  .map((c) => InputChip(
                        avatar: conditionArtFor(c) == null
                            ? null
                            : ConditionIcon(c),
                        label: Text(c),
                        onDeleted: () async {
                          sheet.conditions.remove(c);
                          await _save(campaign, npc, sheet);
                        },
                      ))
                  .toList()),
          const SizedBox(height: 20),
          FilledButton.icon(
              onPressed: () => _chooseCondition(campaign, npc, sheet),
              icon: const Icon(Icons.add),
              label: const Text('Adicionar condição')),
        ],
      );

  Widget _actions(
      Campaign campaign, Map<String, dynamic> npc, Character sheet) {
    final weaponNames = sheet.inventory
        .where((name) => (sheet.inventoryDetails[name]?['damage']
                ?.toString()
                .trim()
                .isNotEmpty ??
            false))
        .toList();
    final themeId = context.select<AppState, String>((s) => s.themeId);
    final artSize = actionArtSize(context.select<AppState, bool>((s) => s.compactMode));
    return LazyListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        const Expanded(child: AbyssTabTitle('Ataques')),
        IconButton(
            onPressed: () => _addAction(campaign, npc, sheet, weapon: true),
            icon: const Icon(Icons.add))
      ]),
      if (weaponNames.isEmpty)
        const Card(
            margin: cardSpacingMargin,
            child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Text('Nenhum ataque cadastrado.'))),
      LazyItems(weaponNames, (_, name) {
        final d = sheet.inventoryDetails[name] ?? {};
        return Card(
            margin: cardSpacingMargin,
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              leading: ActionIconSlot(
                themeId: themeId,
                artPath: ActionArtResolver.resolve(
                    kind: ActionArtKind.weapon,
                    name: name,
                    description: sheet.inventoryDescriptions[name] ?? ''),
                size: artSize,
                fallback: const Icon(Icons.gps_fixed),
              ),
              title: Text(name),
              subtitle: Text(
                  'Dano ${d['damage'] ?? '—'}${d['ammo'] != null ? ' • Munição ${d['ammo']}' : ''}'),
              trailing: const EditIcon(),
              onTap: () =>
                  _editAction(campaign, npc, sheet, name, weapon: true),
            ));
      }),
      const SizedBox(height: 14),
      Row(children: [
        const Expanded(child: AbyssTabTitle('Poderes / Magias')),
        IconButton(
            onPressed: () => _addAction(campaign, npc, sheet, weapon: false),
            icon: const Icon(Icons.add))
      ]),
      if (sheet.abilities.isEmpty)
        const Card(
            child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Nenhuma habilidade cadastrada.'))),
      LazyItems(sheet.abilities, (_, name) {
        final d = sheet.abilityDetails[name] ?? {};
        final isSpell = d['category'] == 'Magia';
        return Card(
            margin: cardSpacingMargin,
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              leading: ActionIconSlot(
                themeId: themeId,
                artPath: ActionArtResolver.resolve(
                    kind: isSpell ? ActionArtKind.spell : ActionArtKind.ability,
                    name: name,
                    description: sheet.abilityDescriptions[name] ?? '',
                    category: d['category']?.toString() ?? ''),
                size: artSize,
                fallback: Icon(
                  Icons.auto_awesome,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              title: Text(name),
              subtitle: Text([
                if ((d['damage'] ?? '').toString().isNotEmpty)
                  'Dano ${d['damage']}',
                if ((sheet.abilityDescriptions[name] ?? '').isNotEmpty)
                  sheet.abilityDescriptions[name]!
              ].join(' • ')),
              trailing: const EditIcon(),
              onTap: () =>
                  _editAction(campaign, npc, sheet, name, weapon: false),
            ));
      }),
    ]);
  }

  Widget _stringList(
          Campaign campaign, Map<String, dynamic> npc, Character sheet,
          {required String title,
          required List<String> items,
          required Map<String, String> descriptions}) =>
      LazyListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            Expanded(child: AbyssTabTitle(title)),
            IconButton(
                onPressed: () => _addSimpleItem(
                    campaign, npc, sheet, title, items, descriptions),
                icon: const Icon(Icons.add))
          ]),
          if (items.isEmpty)
            Card(
                margin: cardSpacingMargin,
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Text('Nenhum item em $title.'))),
          LazyItems(items, (_, name) => Card(
              margin: cardSpacingMargin,
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                title: Text(name),
                subtitle: (descriptions[name] ?? '').isEmpty
                    ? null
                    : Text(descriptions[name]!),
                trailing: PopupMenuButton<String>(
                    itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Editar')),
                          PopupMenuItem(value: 'delete', child: Text('Excluir'))
                        ],
                    onSelected: (v) async {
                      if (v == 'delete') {
                        items.remove(name);
                        descriptions.remove(name);
                        await _save(campaign, npc, sheet);
                      } else {
                        await _editSimpleItem(
                            campaign, npc, sheet, name, items, descriptions);
                      }
                    }),
              ))),
        ],
      );

  Widget _notes(Campaign campaign, Map<String, dynamic> npc, Character sheet) {
    final ctrl =
        TextEditingController(text: sheet.sectionNotes['npcNotes'] ?? '');
    return ListView(padding: const EdgeInsets.all(16), children: [
      const AbyssTabTitle('Notas privadas do Mestre'),
      const SizedBox(height: 8),
      TextField(
          controller: ctrl,
          minLines: 10,
          maxLines: 18,
          decoration: const InputDecoration(
              hintText:
                  'Táticas, personalidade, segredos, comportamento em combate...')),
      const SizedBox(height: 12),
      FilledButton.icon(
          onPressed: () async {
            sheet.sectionNotes['npcNotes'] = ctrl.text;
            await _save(campaign, npc, sheet);
            if (mounted) {
              showGrimorioNotice(context, 'Notas salvas.', kind: GrimorioNoticeKind.success);
            }
          },
          icon: const Icon(Icons.save_outlined),
          label: const Text('Salvar notas')),
    ]);
  }

  IconData _kindIcon(String kind) => switch (kind) {
        'Monstro' => Icons.bug_report_outlined,
        'Chefe' => Icons.workspace_premium_outlined,
        'Aliado' => Icons.shield_outlined,
        _ => Icons.person_outline
      };
}
