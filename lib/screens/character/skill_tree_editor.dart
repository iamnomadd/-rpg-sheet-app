part of 'skill_tree_screen.dart';

// Editor de nó da árvore (criar, editar e excluir). Movido de
// skill_tree_screen.dart na 1.3.104, sem mudança de comportamento.

extension _SkillTreeEditor on _SkillTreeScreenState {
  Future<void> _openEditor(Character character, {Map<String, dynamic>? node}) async {
    final editing = node != null;
    final system = _system(character);
    // O sistema da ficha decide quais funções aparecem (1.3.77).
    final features = SkillTreeFeatures.of(system);
    final requirementOn = features.requirement;
    final name = TextEditingController(text: node?['name']?.toString() ?? '');
    final description = TextEditingController(text: node?['description']?.toString() ?? '');
    String parentId = node?['parentId']?.toString() ?? '';
    final forbidden = editing ? _descendantIds(character, node['id']?.toString() ?? '') : <String>{};
    if (editing) forbidden.add(node['id']?.toString() ?? '');
    final validParentIds = character.skillTree
        .map((candidate) => candidate['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty && !forbidden.contains(id))
        .toSet();
    if (parentId.isNotEmpty && !validParentIds.contains(parentId)) parentId = '';

    // Ramo e "Mais opções" (1.3.76). Os padrões reproduzem a árvore de antes.
    final branchIds = {for (final b in character.skillTreeBranches) b['id']?.toString() ?? ''};
    String branchId = node == null ? '' : nodeBranchId(node);
    if (!branchIds.contains(branchId)) branchId = '';
    // 1.3.78: o tipo é o nível; com Aprimoramento, um texto por nível.
    final rankTexts = [
      for (var i = 1; i <= skillTreeMaxRank; i++) TextEditingController(text: node == null ? '' : nodeRankText(node, i)),
    ];
    final ownId = node == null ? '' : nodeId(node);
    final exclusive = <String>{
      if (node != null) for (final mate in nodeGroupMates(character, node)) nodeId(mate),
    };
    String reqAttribute = node?['reqAttribute']?.toString() ?? '';
    if (!(system?.attributes.contains(reqAttribute) ?? false)) reqAttribute = '';
    final reqValue = TextEditingController(text: ((node?['reqValue'] as num?)?.toInt() ?? 0) > 0 ? '${node!['reqValue']}' : '');
    bool addToAbilities = node == null ? false : node['addToAbilities'] == true;
    final ability = node == null ? nodeAbilitySettings(const {}) : nodeAbilitySettings(node);
    String category = ability['category'] as String;
    final resources = character.resourceValues.keys.toList();
    String resource = resources.contains(ability['resource']) ? ability['resource'] as String : (resources.isNotEmpty ? resources.first : '');
    String durationType = ability['durationType'] as String;
    final cost = TextEditingController(text: (ability['cost'] as int) > 0 ? '${ability['cost']}' : '');
    final damage = TextEditingController(text: ability['damage'] as String);
    final turns = TextEditingController(text: ability['turns'] as String);
    // 1.3.87: "Bônus por nível" só para nós com bônus num recurso (Pirata).
    final bonusResource = node == null ? '' : nodeBonusResource(node);
    final hasBonusField = node != null && nodeHasStatBonus(node) && bonusResource.isNotEmpty;
    final perRank = TextEditingController(text: hasBonusField ? '${nodeBonusPerRank(node)}' : '');
    String? nameError;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => DisposeOnRemoved(
        onRemoved: () {
          name.dispose();
          description.dispose();
          reqValue.dispose();
          cost.dispose();
          damage.dispose();
          turns.dispose();
          perRank.dispose();
          for (final c in rankTexts) {
            c.dispose();
          }
        },
        child: StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          actionsOverflowDirection: VerticalDirection.up,
          title: Text(editing ? 'Editar habilidade da árvore' : 'Nova habilidade da árvore'),
          contentPadding: kKeyboardFormDialogPadding,
          content: KeyboardFormContent(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(textCapitalization: TextCapitalization.sentences, 
                  controller: name,
                  autofocus: !editing,
                  decoration: InputDecoration(labelText: 'Nome', errorText: nameError),
                ),
                const SizedBox(height: 12),
                TextField(textCapitalization: TextCapitalization.sentences, 
                  controller: description,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Descrição',
                    hintText: 'Efeito, requisito narrativo, observações...',
                  ),
                ),
                if (hasBonusField) ...[
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('node-bonus-per-rank'),
                    controller: perRank,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: 'Bônus por nível', helperText: 'No máximo de $bonusResource (0 a 99)'),
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(style: abyssFieldValueStyle(context), 
                  value: parentId,
                  decoration: const InputDecoration(labelText: 'Pré-requisito / ramo anterior'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Nenhum — habilidade inicial')),
                    ...character.skillTree
                        .where((candidate) => !forbidden.contains(candidate['id']?.toString() ?? ''))
                        .map(
                          (candidate) => DropdownMenuItem(
                            value: candidate['id']?.toString() ?? '',
                            child: Text(candidate['name']?.toString() ?? 'Habilidade'),
                          ),
                        ),
                  ],
                  onChanged: (value) => setDialogState(() => parentId = value ?? ''),
                ),
                if (features.branches && character.skillTreeBranches.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(style: abyssFieldValueStyle(context), 
                    key: const ValueKey('node-branch'),
                    initialValue: branchId,
                    // Itens com bolinha + nome: precisa da largura do campo.
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Ramo'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Geral')),
                      for (final b in character.skillTreeBranches)
                        DropdownMenuItem(
                          value: b['id']?.toString() ?? '',
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.circle, size: 12, color: branchColor(b)),
                            const SizedBox(width: 8),
                            Flexible(child: Text(b['name']?.toString() ?? 'Ramo', overflow: TextOverflow.ellipsis)),
                          ]),
                        ),
                    ],
                    onChanged: (value) => setDialogState(() => branchId = value ?? ''),
                  ),
                ],
                // Tudo o que não é o básico fica aqui, recolhido; só com
                // alguma função ligada no sistema, e só as ligadas.
                if (features.anyMoreOptions) ...[
                const SizedBox(height: 4),
                Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: const ValueKey('node-more-options'),
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 8),
                    title: const Text('Mais opções'),
                    children: [
                      if (features.ranks) ...[
                      Align(alignment: Alignment.centerLeft, child: Text(skillTreeRanksLegend, style: Theme.of(context).textTheme.bodySmall)),
                      for (var i = 1; i <= skillTreeMaxRank; i++) ...[
                        const SizedBox(height: 8),
                        TextField(
                          key: ValueKey('node-rank-text-$i'),
                          controller: rankTexts[i - 1],
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(labelText: '${skillTreeTierLabel(i)} (opcional)', hintText: i == 1 ? 'Ex.: dano 1d6' : 'Ex.: o dano aumenta para ${i}d6'),
                        ),
                      ],
                      const SizedBox(height: 4),
                      ],
                      if (features.exclusive && character.skillTree.any((other) => nodeId(other) != ownId)) ...[
                        const SizedBox(height: 12),
                        Align(alignment: Alignment.centerLeft, child: Text('Escolha exclusiva com…', style: Theme.of(context).textTheme.labelLarge)),
                        Align(alignment: Alignment.centerLeft, child: Text('Escolha uma das duas: desbloquear uma fecha as outras.', style: Theme.of(context).textTheme.bodySmall)),
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final other in character.skillTree.where((other) => nodeId(other) != ownId))
                            FilterChip(
                              label: Text(nodeName(other)),
                              selected: exclusive.contains(nodeId(other)),
                              onSelected: (value) => setDialogState(() => value ? exclusive.add(nodeId(other)) : exclusive.remove(nodeId(other))),
                            ),
                        ]),
                      ],
                      if (requirementOn && (system?.attributes.isNotEmpty ?? false)) ...[
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(style: abyssFieldValueStyle(context), 
                              key: const ValueKey('node-req-attribute'),
                              initialValue: reqAttribute,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Requisito: atributo'),
                              items: [
                                const DropdownMenuItem(value: '', child: Text('Nenhum')),
                                for (final a in system!.attributes) DropdownMenuItem(value: a, child: Text(a, overflow: TextOverflow.ellipsis)),
                              ],
                              onChanged: (value) => setDialogState(() => reqAttribute = value ?? ''),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              key: const ValueKey('node-req-value'),
                              controller: reqValue,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: '≥ valor'),
                            ),
                          ),
                        ]),
                      ],
                    ],
                  ),
                ),
                ],
                // 1.3.101: a ligação com a aba Habilidades vale sempre; o
                // interruptor e os campos da habilidade ficam sempre à mostra.
                const SizedBox(height: 4),
                SwitchListTile(
                  key: const ValueKey('node-add-ability'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Adicionar às Habilidades ao desbloquear'),
                  value: addToAbilities,
                  onChanged: (value) => setDialogState(() => addToAbilities = value),
                ),
                if (addToAbilities) ...[
                  DropdownButtonFormField<String>(style: abyssFieldValueStyle(context), 
                    key: const ValueKey('node-ability-category'),
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Categoria'),
                    items: [for (final c in const ['Habilidade', 'Magia', 'Técnica', 'Passiva', 'Outro']) DropdownMenuItem(value: c, child: Text(c))],
                    onChanged: (value) => setDialogState(() => category = value ?? category),
                  ),
                  if (category != 'Passiva') ...[
                    const SizedBox(height: 12),
                    TextField(controller: damage, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Dano', hintText: 'Ex.: 1d8, 2d6+3 ou 5')),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: TextField(controller: cost, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Custo'))),
                      const SizedBox(width: 8),
                      if (resources.isNotEmpty)
                        Expanded(
                          child: DropdownButtonFormField<String>(style: abyssFieldValueStyle(context), 
                            initialValue: resource,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Recurso'),
                            items: [for (final r in resources) DropdownMenuItem(value: r, child: Text(r, overflow: TextOverflow.ellipsis))],
                            onChanged: (value) => setDialogState(() => resource = value ?? resource),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(style: abyssFieldValueStyle(context), 
                      initialValue: durationType,
                      decoration: const InputDecoration(labelText: 'Duração'),
                      items: const [
                        DropdownMenuItem(value: 'instant', child: Text('Direto / instantâneo')),
                        DropdownMenuItem(value: 'turns', child: Text('Por turnos')),
                        // 1.3.101: nós das classes do RPG pirata sem duração.
                        DropdownMenuItem(value: '', child: Text('Sem duração')),
                      ],
                      onChanged: (value) => setDialogState(() => durationType = value ?? durationType),
                    ),
                    if (durationType == 'turns') ...[
                      const SizedBox(height: 12),
                      TextField(controller: turns, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantidade de turnos')),
                    ],
                  ],
                ],
              ],
            ),
          ),
          actions: abyssDialogActions([
            OutlinedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final trimmed = name.text.trim();
                if (trimmed.isEmpty) {
                  setDialogState(() => nameError = 'Dê um nome.');
                  return;
                }
                final texts = [for (var i = 0; i < skillTreeMaxRank; i++) rankTexts[i].text.trim()];
                Navigator.pop(dialogContext, {
                  if (hasBonusField) 'perRank': int.tryParse(perRank.text.trim()),
                  'name': trimmed,
                  'description': description.text.trim(),
                  'parentId': parentId,
                  // Só as funções ligadas no sistema voltam; as outras ficam
                  // como estão no nó (desligar só esconde).
                  if (features.branches) 'branchId': branchId,
                  if (features.ranks) 'rankTexts': texts.any((t) => t.isNotEmpty) ? texts : null,
                  if (features.exclusive) 'exclusive': exclusive.toList(),
                  'reqAttribute': reqAttribute,
                  'reqValue': int.tryParse(reqValue.text.trim()) ?? 0,
                  if (features.abilityLink) 'addToAbilities': addToAbilities,
                  if (features.abilityLink) 'ability': {
                    'category': category,
                    'damage': damage.text.trim(),
                    'cost': (int.tryParse(cost.text.trim()) ?? 0).clamp(0, 999999),
                    'resource': resource,
                    'durationType': durationType,
                    'turns': turns.text.trim(),
                  },
                });
              },
              child: const Text('Salvar'),
            ),
          ]),
        ),
      ),
      ),
    );

    if (result == null || !mounted) return;

    final Map<String, dynamic> target;
    if (editing) {
      target = node;
      target['name'] = result['name'];
      target['description'] = result['description'];
      target['parentId'] = result['parentId'];
    } else {
      var level = 1;
      final chosenParentId = result['parentId'] as String? ?? '';
      if (chosenParentId.isNotEmpty) {
        for (final candidate in character.skillTree) {
          if (candidate['id']?.toString() == chosenParentId) {
            level = ((candidate['level'] as num?)?.toInt() ?? 0) + 1;
            break;
          }
        }
      }
      target = {
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'name': result['name'],
        'description': result['description'],
        'parentId': result['parentId'],
        'level': level,
        'unlocked': false,
      };
      character.skillTree.add(target);
    }
    _applyAdvanced(character, target, result, requirementOn: requirementOn, features: features);
    // 1.3.87: novo bônus por nível; com nível > 0, o máximo muda pela
    // diferença × nível (texto inválido mantém o valor de antes).
    final newPerRank = result['perRank'];
    if (newPerRank is int && nodeHasStatBonus(target)) {
      target['statBonus'] = {...nodeStatBonus(target)!, 'perRank': newPerRank.clamp(0, 99)};
      syncNodeStatBonus(character, target);
    }
    await _save(character);
  }

  /// Grava os campos de "Mais opções" só quando diferem do padrão (o nó de
  /// antes continua com o mesmo JSON se nada mudar).
  void _applyAdvanced(Character character, Map<String, dynamic> node, Map<String, dynamic> result, {required bool requirementOn, required SkillTreeFeatures features}) {
    // Só grava o que o editor devolveu (funções ligadas); o resto fica igual.
    void put(String key, Object? value, Object? standard) {
      if (!result.containsKey(key == 'reqValue' ? 'reqAttribute' : key)) return;
      if (value == standard || value == null) {
        node.remove(key);
      } else {
        node[key] = value;
      }
    }

    // Campos da habilidade antes desta edição (para o achado da 1.3.76).
    final abilityBefore = jsonEncode(nodeAbilitySettings(node));

    put('branchId', result['branchId'], '');
    // tier e maxRank da 1.3.76 ficam no nó como estão (sem efeito).
    put('rankTexts', result['rankTexts'], null);
    if (requirementOn) {
      final attribute = result['reqAttribute'] as String? ?? '';
      final value = result['reqValue'] as int? ?? 0;
      put('reqAttribute', attribute.isEmpty || value <= 0 ? '' : attribute, '');
      put('reqValue', attribute.isEmpty || value <= 0 ? 0 : value, 0);
    }
    if (result.containsKey('addToAbilities')) {
      put('addToAbilities', result['addToAbilities'] == true ? true : null, null);
      if (result['addToAbilities'] == true) {
        node['ability'] = result['ability'];
      } else {
        node.remove('ability');
      }
    }

    if (result.containsKey('exclusive')) _applyExclusive(character, node, result);

    // Habilidade vinda da árvore: o nome e a descrição acompanham o nó; os
    // outros campos (categoria, custo, recurso, dano, duração) só se mudaram
    // nesta edição. Ajustes feitos na aba Habilidades ficam (1.3.77).
    if (!renameNodeAbility(character, node)) {
      _message('Já existe uma habilidade com esse nome; ela não foi alterada.');
      return;
    }
    if (!features.abilityLink) return;
    if (linkedAbilityName(character, node) != null) {
      refreshNodeAbilityDescription(character, node);
      if (jsonEncode(nodeAbilitySettings(node)) != abilityBefore) applyNodeAbilitySettings(character, node);
    } else if (nodeRank(node) > 0 && node['addToAbilities'] == true && !syncNodeAbility(character, node)) {
      _message('Já existe uma habilidade com esse nome; ela não foi alterada.');
    }
  }

  /// Escolha exclusiva: o nó e os escolhidos ficam no mesmo grupo.
  void _applyExclusive(Character character, Map<String, dynamic> node, Map<String, dynamic> result) {
    final selected = {...(result['exclusive'] as List).cast<String>()};
    final current = nodeGroup(node);
    for (final other in character.skillTree) {
      if (current.isNotEmpty && nodeGroup(other) == current && !selected.contains(nodeId(other))) other.remove('exclusiveGroup');
    }
    if (selected.isEmpty) {
      node.remove('exclusiveGroup');
    } else {
      final group = current.isNotEmpty ? current : 'escolha-${nodeId(node)}';
      node['exclusiveGroup'] = group;
      for (final other in character.skillTree) {
        if (selected.contains(nodeId(other))) other['exclusiveGroup'] = group;
      }
    }
    // Grupo com um só nó não é escolha.
    final counts = <String, int>{};
    for (final other in character.skillTree) {
      final g = nodeGroup(other);
      if (g.isNotEmpty) counts[g] = (counts[g] ?? 0) + 1;
    }
    for (final other in character.skillTree) {
      if ((counts[nodeGroup(other)] ?? 0) == 1) other.remove('exclusiveGroup');
    }
  }

  Future<void> _delete(Character character, Map<String, dynamic> node) async {
    // Sem "Adicionar às Habilidades" no sistema, não pergunta sobre a habilidade.
    final linked = _features(character).abilityLink ? linkedAbilityName(character, node) : null;
    var removeAbility = true;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          actionsOverflowDirection: VerticalDirection.up,
          title: const Text('Excluir habilidade?'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Excluir "${node['name'] ?? 'Habilidade'}"? Os ramos ligados a ela voltarão para o início da árvore.'),
            // A mesma pergunta do bloquear, na mesma janela (uma pergunta por ação).
            if (linked != null)
              CheckboxListTile(
                key: const ValueKey('delete-remove-ability'),
                contentPadding: EdgeInsets.zero,
                value: removeAbility,
                onChanged: (value) => setDialogState(() => removeAbility = value ?? false),
                title: Text('Remover também a habilidade $linked das Habilidades'),
              ),
          ]),
          actions: abyssDialogActions([
            OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            DangerButton(onPressed: () => Navigator.pop(dialogContext, true), label: 'Excluir'),
          ]),
        ),
      ),
    );
    if (accepted != true) return;

    if (linked != null && removeAbility) removeNodeAbility(character, node);
    // 1.3.87: excluir desfaz o bônus que o nó somou.
    removeNodeStatBonus(character, node);
    final id = node['id']?.toString() ?? '';
    character.skillTree.removeWhere((candidate) => candidate['id']?.toString() == id);
    for (final candidate in character.skillTree) {
      if (candidate['parentId']?.toString() == id) candidate['parentId'] = '';
    }
    await _save(character);
  }
}
