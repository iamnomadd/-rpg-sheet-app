part of 'campaigns_screen.dart';

class SessionToolsScreen extends StatelessWidget {
  final String campaignId;
  const SessionToolsScreen({super.key, required this.campaignId});

  @override
  Widget build(BuildContext context) {
    // 2.9.0: observa só os dados do app (ver app_state_select.dart).
    final state = context.watchAppData();
    final matches = state.campaigns.where((c) => c.id == campaignId);
    if (matches.isEmpty) {
      return const Scaffold(
          body: Center(child: Text('Campanha não encontrada.')));
    }
    final campaign = matches.first;
    final participants = [...campaign.initiative]..sort((a, b) =>
        ((b['value'] ?? 0) as int).compareTo((a['value'] ?? 0) as int));
    final activeIndex = participants.isEmpty
        ? 0
        : campaign.currentTurnIndex.clamp(0, participants.length - 1);

    return Scaffold(
      appBar: AppBar(title: Text('Sessão • ${campaign.name}')),
      body: CenteredContent(child: ListView(
        padding: const EdgeInsets.all(16),
        children: spacedCards([
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  AbyssArtIcon(abyssMasterArt('master_session'),
                      size: abyssArtTitleSize),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(campaign.combatActive ? 'COMBATE ATIVO' : 'SESSÃO',
                            style: Theme.of(context).textTheme.labelMedium),
                        Text('Rodada ${campaign.sessionRound}',
                            style: Theme.of(context).textTheme.titleLarge),
                      ])),
                  IconButton(
                    tooltip: 'Voltar rodada',
                    onPressed: campaign.sessionRound > 1
                        ? () => _changeRound(context, campaign, -1)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  IconButton(
                    tooltip: 'Avançar rodada',
                    onPressed: () => _changeRound(context, campaign, 1),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                  IconButton(
                    tooltip: 'Reiniciar',
                    onPressed: () => _resetRound(context, campaign),
                    icon: const Icon(Icons.restart_alt),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    AbyssArtIcon(abyssSkillArt('Iniciativa'),
                        size: abyssArtTitleSize),
                    const SizedBox(width: 8),
                    const Expanded(
                        child: AbyssTabTitle('Iniciativa', compact: true)),
                    // Flexible: com texto grande o rótulo quebra em vez de estourar.
                    if (!campaign.combatActive)
                      Flexible(
                        child: FilledButton.tonalIcon(
                          onPressed: () => _rollInitiative(context, campaign),
                          icon: AbyssArtIcon(abyssSkillArt('Iniciativa'), size: 24),
                          label: const Text('Rolar iniciativa'),
                        ),
                      ),
                  ]),
                  if (participants.isEmpty)
                    const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('Nenhum participante na iniciativa.')),
                  ...participants.asMap().entries.map((indexed) {
                    final index = indexed.key;
                    final entry = indexed.value;
                    final done = entry['done'] == true;
                    final current =
                        campaign.combatActive && index == activeIndex && !done;
                    final status = current
                        ? 'Turno atual'
                        : (campaign.combatActive &&
                                index == activeIndex + 1 &&
                                !done
                            ? 'Próximo'
                            : null);
                    final vida = _vidaBar(context, state, campaign, entry);
                    // Jogador: a ficha é a fonte da verdade (+ pendências do mestre).
                    final conditions =
                        _participantConditions(state, campaign, entry);
                    return ListTile(
                      dense: true,
                      selected: current,
                      leading: Checkbox(
                        value: done,
                        onChanged: campaign.combatActive
                            ? (_) => _finishTurn(
                                context, campaign, participants, index)
                            : null,
                      ),
                      title: Text((entry['name'] ?? 'Participante').toString()),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (status != null) Text(status),
                          if (vida != null) vida,
                          Wrap(
                            spacing: 4,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ...conditions.map((condition) => InputChip(
                                    avatar: conditionArtFor(condition) == null
                                        ? null
                                        : ConditionIcon(condition),
                                    label: Text(condition),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    tooltip: 'Remover $condition',
                                    onPressed: () =>
                                        _removeParticipantCondition(context,
                                            campaign, entry, condition),
                                    onDeleted: () =>
                                        _removeParticipantCondition(context,
                                            campaign, entry, condition),
                                    deleteButtonTooltipMessage:
                                        'Remover $condition',
                                  )),
                              IconButton(
                                tooltip:
                                    'Adicionar condição a ${entry['name'] ?? 'participante'}',
                                onPressed: () => _addParticipantCondition(
                                    context, campaign, entry),
                                icon: const Icon(Icons.healing_outlined,
                                    size: 18),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                    minWidth: 36, minHeight: 36),
                              ),
                            ],
                          ),
                        ],
                      ),
                      trailing: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // 2.5.0: número encaixado no círculo (sem corte).
                          CountBadge('${entry['value'] ?? 0}', size: 40, fontSize: 20),
                          IconButton(
                            tooltip: 'Editar iniciativa',
                            onPressed: () =>
                                _editInitiativeValue(context, campaign, entry),
                            icon: const EditIcon(),
                          ),
                          IconButton(
                            tooltip: 'Remover do combate',
                            onPressed: () =>
                                _removeInitiative(context, campaign, entry),
                            icon: const Icon(Icons.person_remove_outlined),
                          ),
                        ],
                      ),
                    );
                  }),
                  if (campaign.combatActive) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: WideButton(
                        onPressed: () =>
                            _addInitiativeParticipant(context, campaign),
                        icon: const Icon(Icons.person_add_alt_1),
                        label: 'Adicionar participante',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: WideButton(
                        kind: WideButtonKind.danger,
                        onPressed: () => _endCombat(context, campaign),
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: 'Encerrar combate',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          _resourceCard(context, state, campaign),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    AbyssArtIcon(abyssMasterArt('master_conditions'),
                        size: abyssArtTitleSize),
                    const SizedBox(width: 8),
                    const Expanded(
                        child: AbyssTabTitle('Condições gerais', compact: true)),
                    IconButton(
                        onPressed: () => _addCondition(context, campaign),
                        icon: const Icon(Icons.add)),
                  ]),
                  if (campaign.conditions.isEmpty)
                    const Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('Nenhuma condição registrada.')),
                  ...campaign.conditions.asMap().entries.map((e) => ListTile(
                        dense: true,
                        leading: ConditionIcon(e.value,
                            size: 24, fallback: Icons.warning_amber_rounded),
                        title: Text(e.value),
                        trailing: IconButton(
                          onPressed: () =>
                              _removeCondition(context, campaign, e.key),
                          icon: const Icon(Icons.close),
                        ),
                      )),
                ],
              ),
            ),
          ),
          if (campaign.sessionLog.isNotEmpty)
            Card(
                child: ExpansionTile(
              leading: const AbyssArtIcon('assets/icons/action/item_scroll.webp'),
              title: const Text('Histórico do combate'),
              subtitle: Text('${campaign.sessionLog.length} eventos'),
              children: campaign.sessionLog.reversed
                  .take(20)
                  .map((event) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.chevron_right),
                      title: Text(event)))
                  .toList(),
            )),
          Card(
            child: ListTile(
              leading: const AbyssArtIcon('assets/icons/action/item_scroll.webp'),
              title: const Text('Notas rápidas da sessão'),
              subtitle: Text(
                campaign.sessionNotes.isEmpty
                    ? 'Nenhuma nota rápida'
                    : campaign.sessionNotes,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _sessionNotes(context, campaign),
            ),
          ),
        ]),
      )),
    );
  }

  Widget _resourceCard(
      BuildContext context, AppState state, Campaign campaign) {
    final chars = campaign.characterIds
        .map((id) => state.characters.where((c) => c.id == id))
        .where((m) => m.isNotEmpty)
        .map((m) => m.first)
        .toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              AbyssArtIcon(abyssResourceArt('Vida')!, size: abyssArtTitleSize),
              const SizedBox(width: 8),
              const Expanded(
                  child: AbyssTabTitle('Recursos rápidos', compact: true)),
            ]),
            if (chars.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('Nenhuma ficha vinculada à campanha.')),
            ...chars.map((character) => ExpansionTile(
                  title: Text(character.name),
                  children: character.resourceValues.keys.map((resource) {
                    final current = character.resourceValues[resource] ?? 0;
                    final max = character.resourceMaxValues[resource] ?? 0;
                    return ListTile(
                      dense: true,
                      leading: abyssResourceArt(resource) == null
                          ? null
                          : AbyssArtIcon(abyssResourceArt(resource)!),
                      title: Text(resource),
                      subtitle: Text(max > 0 ? '$current / $max' : '$current'),
                      trailing: Wrap(spacing: 4, children: [
                        IconButton(
                          tooltip: '-1',
                          onPressed: () => _changeResource(
                              context, state, character.id, resource, -1),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        IconButton(
                          tooltip: '+1',
                          onPressed: () => _changeResource(
                              context, state, character.id, resource, 1),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ]),
                    );
                  }).toList(),
                )),
          ],
        ),
      ),
    );
  }

  /// Ficha de um NPC da campanha pelo id (sem o prefixo 'npc:').
  ({Map<String, dynamic> npc, Character sheet})? _npcSheet(
      Campaign campaign, String npcId) {
    for (final npc in campaign.npcSheets) {
      final raw = npc['sheet'];
      if ('${npc['id']}' != npcId || raw is! Map) continue;
      try {
        return (
          npc: npc,
          sheet: Character.fromJson(Map<String, dynamic>.from(raw))
        );
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// Ficha do jogador, local ou do snapshot do vínculo remoto, só para leitura.
  Character? _playerSheet(AppState state, Campaign campaign, String id) {
    final local = state.characters.where((ch) => ch.id == id);
    if (local.isNotEmpty) return local.first;
    for (final link in campaign.linkedCharacters) {
      final raw = link['snapshot'];
      if (raw is Map && '${raw['id']}' == id) {
        try {
          return Character.fromJson(Map<String, dynamic>.from(raw));
        } catch (_) {
          return null;
        }
      }
    }
    return null;
  }

  Widget _vidaLine(BuildContext context, ({int current, int max}) vida) {
    final ratio =
        vida.max > 0 ? (vida.current / vida.max).clamp(0.0, 1.0) : 0.0;
    return Row(children: [
      AbyssArtIcon(abyssResourceArt('Vida')!, size: 16),
      const SizedBox(width: 6),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(value: ratio, minHeight: 6),
        ),
      ),
      const SizedBox(width: 8),
      Text('${vida.current} / ${vida.max}',
          style: Theme.of(context).textTheme.bodySmall),
    ]);
  }

  /// Vida do participante: NPC local pode ser ajustado pelo mestre; jogador
  /// aparece só para leitura (a vida do jogador é dele); avulso não tem barra.
  Widget? _vidaBar(BuildContext context, AppState state, Campaign campaign,
      Map<String, dynamic> entry) {
    final id = '${entry['id'] ?? ''}';
    if (entry['type'] == 'npc' && id.startsWith('npc:')) {
      final found = _npcSheet(campaign, id.substring(4));
      if (found == null) return null;
      return ResourceBarTapTarget(
        label: 'vida de ${entry['name'] ?? found.sheet.name}',
        onTap: () => _editNpcVida(context, campaign, entry),
        child: _vidaLine(context, readVida(found.sheet)),
      );
    }
    if (entry['type'] == 'player') {
      final sheet = _playerSheet(state, campaign, id);
      if (sheet == null) return null;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: _vidaLine(context, readVida(sheet)),
      );
    }
    return null;
  }

  Future<void> _editNpcVida(BuildContext context, Campaign campaign,
      Map<String, dynamic> entry) async {
    final id = '${entry['id'] ?? ''}';
    if (!id.startsWith('npc:')) return;
    final found = _npcSheet(campaign, id.substring(4));
    if (found == null) return;
    final state = context.read<AppState>();
    final before = readVida(found.sheet);
    final result = await showResourceQuickAdjust(context,
        name: 'Vida', current: before.current, max: before.max);
    if (result == null || !context.mounted) return;
    applyVida(found.sheet, result);
    final after = readVida(found.sheet);
    if (after == before) return;
    found.npc['sheet'] = found.sheet.toJson();
    campaign.addSessionLog(
        '${entry['name'] ?? found.sheet.name}: vida ${before.current}/${before.max} → ${after.current}/${after.max}');
    try {
      await state.updateCampaign(campaign);
    } catch (_) {
      if (context.mounted) {
        showGrimorioNotice(context, 'Não foi possível salvar a vida.', kind: GrimorioNoticeKind.error);
      }
    }
  }

  Future<void> _sessionNotes(BuildContext context, Campaign campaign) async {
    final controller = TextEditingController(text: campaign.sessionNotes);
    final ok = await showSurgeDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Notas rápidas da sessão'),
        contentPadding: kKeyboardFormDialogPadding,
        content: KeyboardFormContent(child: TextField(
          textCapitalization: TextCapitalization.sentences,
          controller: controller,
          minLines: 6,
          maxLines: 12,
          decoration: const InputDecoration(
              hintText:
                  'Turnos, acontecimentos, lembretes e decisões rápidas...'),
        )),
        actions: abyssDialogActions([
          OutlinedButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Salvar')),
        ]),
      ),
    );
    if (ok == true && context.mounted) {
      campaign.sessionNotes = controller.text;
      await context.read<AppState>().updateCampaign(campaign);
    }
  }

  Future<void> _changeResource(BuildContext context, AppState state,
      String characterId, String resource, int delta) async {
    final matches = state.characters.where((c) => c.id == characterId);
    if (matches.isEmpty) return;
    final character = matches.first;
    final current = character.resourceValues[resource] ?? 0;
    final max = character.resourceMaxValues[resource] ?? 0;
    var next = current + delta;
    if (next < 0) next = 0;
    if (max > 0 && next > max) next = max;
    character.resourceValues[resource] = next;
    await context.read<AppState>().updateCharacter(character);
  }
}
