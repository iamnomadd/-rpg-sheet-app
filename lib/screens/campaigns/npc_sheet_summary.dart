part of 'npc_sheet_screen.dart';

// Aba Resumo da ficha de NPC.
// Movido de npc_sheet_screen.dart na 1.3.107, sem mudança de comportamento.
extension _NpcSheetSummary on _NpcSheetScreenState {
  Widget _summary(
      Campaign campaign, Map<String, dynamic> npc, Character sheet) {
    // 2.9.0: observa só os dados do app (ver app_state_select.dart).
    final state = context.watchAppData();
    final matchingSystems = state.systems.where((s) => s.id == sheet.systemId);
    final systemName =
        matchingSystems.isEmpty ? sheet.systemId : matchingSystems.first.name;
    final diceSystem = matchingSystems.isNotEmpty && matchingSystems.first.attributeDiceMode ? matchingSystems.first : null;
    // 1.3.91: o Códice aparece nos dois modos quando o sistema tem atributos.
    final codexSystem = matchingSystems.isNotEmpty && matchingSystems.first.attributes.isNotEmpty ? matchingSystems.first : null;
    final vida = readVida(sheet);
    final hp = vida.current;
    final maxHp = vida.max;
    final secondaryResources = npcSecondaryResourceNames(
      systemResources:
          matchingSystems.isEmpty ? null : matchingSystems.first.resources,
      values: sheet.resourceValues,
      maxValues: sheet.resourceMaxValues,
    );
    final weapons = sheet.inventory
        .where((n) =>
            sheet.inventoryDetails[n]?['category'] == 'Arma' ||
            (sheet.inventoryDetails[n]?['damage']
                    ?.toString()
                    .trim()
                    .isNotEmpty ??
                false))
        .toList();
    final consumables = sheet.inventory
        .where((n) => sheet.inventoryDetails[n]?['category'] == 'Consumível')
        .toList();
    final spells = sheet.abilities
        .where((n) => sheet.abilityDetails[n]?['category'] == 'Magia')
        .toList();
    final positives = sheet.conditions
        .where((n) => conditionPresetFor(n)?.positive == true)
        .length;
    final negatives = sheet.conditions
        .where((n) => conditionPresetFor(n)?.positive != true)
        .length;

    Widget resourceCard(String name, int value, int max,
            {required IconData icon}) =>
        Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: name.isEmpty
                ? null
                : () => _editResource(campaign, npc, sheet, name),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      // 1.3.84: arte do recurso pelo nome (Vida → res_life);
                      // sem nome (sem recurso), o ícone de antes.
                      if (abyssResourceArt(name) case final art?)
                        AbyssArtIcon(art,
                            key: ValueKey('npc-resource-art-$name'),
                            size: abyssArtTitleSize)
                      else
                        Icon(icon),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(name.isEmpty ? 'Recurso' : name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800))),
                      Flexible(
                          child: Text('$value / $max',
                              textAlign: TextAlign.end,
                              style: Theme.of(context).textTheme.titleMedium)),
                    ]),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                        value: max <= 0
                            ? 0
                            : (value / max).clamp(0, 1).toDouble()),
                  ]),
            ),
          ),
        );

    // 1.3.84: título compacto (Cinzel + filete) com a arte do card, ou sem
    // ícone quando não há arte que sirva.
    Widget sectionTitle(String? art, String text, {String? trailing}) =>
        Row(children: [
          if (art != null) ...[
            AbyssArtIcon(art, size: abyssArtTitleSize),
            const SizedBox(width: 8),
          ],
          Expanded(child: AbyssTabTitle(text, compact: true)),
          if (trailing != null)
            Flexible(
                child: Text(trailing,
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.labelLarge)),
        ]);

    final ordered = <String>[];
    const defaults = [
      'sessionOverview',
      'health',
      'energy',
      'conditions',
      'attributes',
      'quickActions',
      'abilities',
      'inventory'
    ];
    for (final id in sheet.generalOrder) {
      if (defaults.contains(id) && !ordered.contains(id)) ordered.add(id);
    }
    for (final id in defaults) {
      if (!ordered.contains(id)) ordered.add(id);
    }

    Widget cardFor(String id) {
      switch (id) {
        case 'sessionOverview':
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    sectionTitle(abyssMasterArt('master_session'), 'Sessão',
                        trailing: 'Nível ${sheet.level}'),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      Chip(
                          avatar: const Icon(Icons.gps_fixed, size: 16),
                          label: Text(
                              '${weapons.length} arma${weapons.length == 1 ? '' : 's'}')),
                      Chip(
                          avatar:
                              const Icon(Icons.auto_awesome_outlined, size: 16),
                          label: Text(
                              '${spells.length} magia${spells.length == 1 ? '' : 's'}')),
                      Chip(
                          avatar:
                              const Icon(Icons.local_drink_outlined, size: 16),
                          label: Text(
                              '${consumables.length} consumível${consumables.length == 1 ? '' : 'is'}')),
                      if (positives > 0)
                        Chip(
                            avatar:
                                const Icon(Icons.add_circle_outline, size: 16),
                            label: Text(
                                '$positives positivo${positives == 1 ? '' : 's'}')),
                      if (negatives > 0)
                        Chip(
                            avatar: const Icon(Icons.warning_amber_rounded,
                                size: 16),
                            label: Text(
                                '$negatives negativo${negatives == 1 ? '' : 's'}')),
                    ]),
                  ]),
            ),
          );
        case 'health':
          return resourceCard('Vida', hp, maxHp, icon: Icons.favorite_outline);
        case 'energy':
          if (secondaryResources.isEmpty) {
            return resourceCard('', 0, 0, icon: Icons.bolt_outlined);
          }
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < secondaryResources.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  resourceCard(
                    secondaryResources[i],
                    sheet.resourceValues[secondaryResources[i]] ?? 0,
                    sheet.resourceMaxValues[secondaryResources[i]] ?? 0,
                    icon: Icons.bolt_outlined,
                  ),
                ],
              ]);
        case 'conditions':
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _tabs.animateTo(1),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      sectionTitle(abyssMasterArt('master_conditions'), 'Condições',
                          trailing: '${sheet.conditions.length}'),
                      const SizedBox(height: 10),
                      if (sheet.conditions.isEmpty)
                        const Text('Nenhuma condição ativa.')
                      else
                        Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: sheet.conditions
                                .take(6)
                                .map((c) => Chip(
                                    avatar: conditionArtFor(c) == null
                                        ? null
                                        : ConditionIcon(c),
                                    label: Text(c)))
                                .toList()),
                    ]),
              ),
            ),
          );
        case 'attributes':
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    sectionTitle(abyssSectionArt('attributes'), 'Atributos'),
                    // 1.3.91: "Códice" nos dois modos (sistema com atributos).
                    if (codexSystem != null) ...[
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        key: const ValueKey('npc-attribute-codex'),
                        onPressed: () => showAttributeCodex(context, codexSystem, reduceMotion: context.read<AppState>().reduceAnimations),
                        icon: const Icon(Icons.menu_book_outlined, size: 18),
                        label: const Text('Codex'),
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (sheet.attributes.isEmpty)
                      const Text('Nenhum atributo configurado.')
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: sheet.attributes.entries
                            .map((e) => ActionChip(
                                  avatar: AttributeArtIcon(e.key, size: 20),
                                  // 1.3.90: no modo dados, o selo "3d12".
                                  label: Text(diceSystem == null ? '${e.key}: ${e.value}' : '${e.key}: ${attributeBadgeText(diceSystem, e.value)}'),
                                  onPressed: () => _editAttribute(
                                      campaign, npc, sheet, e.key),
                                ))
                            .toList(),
                      ),
                  ]),
            ),
          );
        case 'quickActions':
          final quick = <MapEntry<String, String>>[
            ...weapons.take(3).map((name) => MapEntry(name,
                'Dano ${sheet.inventoryDetails[name]?['damage'] ?? '—'}')),
            ...sheet.abilities.take(3).map((name) => MapEntry(
                name, sheet.abilityDescriptions[name] ?? 'Habilidade')),
          ].take(5).toList();
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _tabs.animateTo(2),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      sectionTitle(abyssSectionArt('actions'), 'Ações rápidas'),
                      const SizedBox(height: 10),
                      if (quick.isEmpty)
                        const Text('Nenhuma ação cadastrada.')
                      else
                        ...quick.map((e) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(children: [
                                const Icon(Icons.chevron_right, size: 18),
                                const SizedBox(width: 4),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(e.key,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      Text(e.value,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                    ])),
                              ]),
                            )),
                    ]),
              ),
            ),
          );
        case 'abilities':
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _tabs.animateTo(3),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      sectionTitle(abyssSectionArt('abilities'), 'Habilidades',
                          trailing: '${sheet.abilities.length}'),
                      const SizedBox(height: 10),
                      if (sheet.abilities.isEmpty)
                        const Text('Nenhuma habilidade.')
                      else
                        ...sheet.abilities.take(5).map((name) => Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    if ((sheet.abilityDescriptions[name] ?? '')
                                        .isNotEmpty)
                                      Text(sheet.abilityDescriptions[name]!,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                  ]),
                            )),
                    ]),
              ),
            ),
          );
        case 'inventory':
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _tabs.animateTo(4),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      sectionTitle(abyssSectionArt('inventory'), 'Inventário',
                          trailing: '${sheet.inventory.length} item(ns)'),
                      const SizedBox(height: 10),
                      if (sheet.inventory.isEmpty)
                        const Text('Nenhum item.')
                      else
                        ...sheet.inventory.take(5).map((name) {
                          final d = sheet.inventoryDetails[name] ??
                              const <String, dynamic>{};
                          final category = d['category']?.toString() ?? 'Item';
                          final damage = d['damage']?.toString().trim() ?? '';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700)),
                                  Text(damage.isEmpty
                                      ? category
                                      : '$category • Dano $damage'),
                                ]),
                          );
                        }),
                    ]),
              ),
            ),
          );
        default:
          return const SizedBox.shrink();
      }
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: ordered.length + 1,
      buildDefaultDragHandles: false,
      onReorder: (oldIndex, newIndex) async {
        if (oldIndex == 0 || newIndex == 0) return;
        var from = oldIndex - 1;
        var to = newIndex - 1;
        if (to > from) to -= 1;
        final moved = ordered.removeAt(from);
        ordered.insert(to.clamp(0, ordered.length).toInt(), moved);
        sheet.generalOrder = [...ordered];
        await _save(campaign, npc, sheet);
      },
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            key: const ValueKey('npc-summary-identity'),
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        CircleAvatar(
                            radius: 27,
                            child: Icon(_kindIcon('${npc['kind'] ?? 'NPC'}'))),
                        const SizedBox(width: 14),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(sheet.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 2),
                              Text(
                                  '${npc['kind'] ?? 'NPC'} • ${sheet.race.isEmpty ? 'Sem raça' : sheet.race} • ${sheet.className.isEmpty ? 'Sem classe' : sheet.className}'),
                              const SizedBox(height: 2),
                              Text('Nível ${sheet.level} • $systemName',
                                  style: Theme.of(context).textTheme.bodySmall),
                            ])),
                        IconButton(
                            onPressed: () =>
                                _editIdentity(campaign, npc, sheet),
                            icon: const EditIcon()),
                      ]),
                      if (sheet.background.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text('Antecedente',
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(sheet.background),
                      ],
                    ]),
              ),
            ),
          );
        }
        final id = ordered[index - 1];
        return Padding(
          key: ValueKey('npc-summary-$id'),
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Expanded(child: cardFor(id)),
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Icon(Icons.drag_handle)),
            ),
          ]),
        );
      },
    );
  }
}
