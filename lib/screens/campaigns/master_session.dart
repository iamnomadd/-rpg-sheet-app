part of 'campaigns_screen.dart';

// Abas Sessão e Notas do Mestre.
// 2.15.0: a Sessão reúne o que ficava na tela duplicada de sessão
// (iniciativa, condições e histórico; master_combat.dart e
// master_conditions.dart). Sem "Recursos rápidos" (a HUD dos jogadores
// substitui) e sem "Notas rápidas da sessão" (as notas ficam só na aba Notas).
extension _MasterSession on _MasterScreenState {
  Widget _session(BuildContext context, AppState state, Campaign c) {
    final participants = [...c.initiative]..sort((a, b) =>
        ((b['value'] ?? 0) as int).compareTo((a['value'] ?? 0) as int));
    final activeIndex = participants.isEmpty
        ? 0
        : c.currentTurnIndex.clamp(0, participants.length - 1);
    final current =
        c.combatActive && participants.isNotEmpty ? participants[activeIndex] : null;
    final done = participants.where((e) => e['done'] == true).length;
    return ListView(
        key: const PageStorageKey('master-session'),
        padding: const EdgeInsets.all(16),
        children: spacedCards([
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          _sessionArt(c.combatActive, size: abyssArtTitleSize),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(c.combatActive ? 'COMBATE ATIVO' : 'SESSÃO',
                                    style: Theme.of(context).textTheme.labelMedium),
                                Text('Rodada ${c.sessionRound}',
                                    key: const ValueKey('session-round'),
                                    style: Theme.of(context).textTheme.titleLarge),
                              ])),
                          IconButton(
                            key: const ValueKey('session-round-back'),
                            tooltip: 'Voltar rodada',
                            onPressed: c.sessionRound > 1
                                ? () => _changeRound(context, c, -1)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          IconButton(
                            key: const ValueKey('session-round-next'),
                            tooltip: 'Avançar rodada',
                            onPressed: () => _changeRound(context, c, 1),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                          IconButton(
                            tooltip: 'Reiniciar',
                            onPressed: () => _resetRound(context, c),
                            icon: const Icon(Icons.restart_alt),
                          ),
                        ]),
                        if (current != null) ...[
                          const SizedBox(height: 12),
                          Text('TURNO ATUAL',
                              style: Theme.of(context).textTheme.labelMedium),
                          const SizedBox(height: 4),
                          Text('${current['name']}',
                              style: Theme.of(context).textTheme.headlineSmall),
                          Text(
                              'Iniciativa ${current['value']} • $done/${participants.length} concluídos'),
                          if (_participantConditions(state, c, current)
                              case final currentConditions
                              when currentConditions.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(spacing: 6, runSpacing: 4, children: [
                              for (final condition in currentConditions)
                                Chip(
                                    label: Text(conditionLabel(condition,
                                        conditionRoundsLeft(current, condition))),
                                    visualDensity: VisualDensity.compact),
                            ]),
                          ],
                        ],
                      ]))),
          _initiativeCard(context, state, c, participants, activeIndex),
          _generalConditionsCard(context, c),
          _historyCard(context, c),
        ]));
  }

  Widget _initiativeCard(BuildContext context, AppState state, Campaign c,
          List<Map<String, dynamic>> participants, int activeIndex) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                AbyssArtIcon(abyssSkillArt('Iniciativa'), size: abyssArtTitleSize),
                const SizedBox(width: 8),
                const Expanded(child: AbyssTabTitle('Iniciativa', compact: true)),
                // Flexible: com texto grande o rótulo quebra em vez de estourar.
                if (!c.combatActive)
                  Flexible(
                    child: FilledButton.tonalIcon(
                      onPressed: () => _rollInitiative(context, c),
                      icon: AbyssArtIcon(abyssSkillArt('Iniciativa'), size: 24),
                      label: const Text('Rolar iniciativa'),
                    ),
                  ),
              ]),
              if (participants.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Nenhum participante na iniciativa.')),
              for (final (index, entry) in participants.indexed)
                _participantTile(context, state, c, participants, index, activeIndex, entry),
              if (c.combatActive) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: WideButton(
                    onPressed: () => _addInitiativeParticipant(context, c),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: 'Adicionar participante',
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: WideButton(
                    kind: WideButtonKind.danger,
                    onPressed: () => _endCombat(context, c),
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: 'Encerrar combate',
                  ),
                ),
              ],
            ],
          ),
        ),
      );

  Widget _participantTile(
      BuildContext context,
      AppState state,
      Campaign c,
      List<Map<String, dynamic>> participants,
      int index,
      int activeIndex,
      Map<String, dynamic> entry) {
    final done = entry['done'] == true;
    final current = c.combatActive && index == activeIndex && !done;
    final status = current
        ? 'Turno atual'
        : (c.combatActive && index == activeIndex + 1 && !done ? 'Próximo' : null);
    final isPlayer = entry['type'] == 'player';
    final id = '${entry['id'] ?? ''}';
    final isNpc = entry['type'] == 'npc' && id.startsWith('npc:');
    final vida = _vidaBar(context, state, c, entry);
    // Jogador: a ficha é a fonte da verdade (+ o que o Mestre aplicou).
    final conditions = _participantConditions(state, c, entry);
    return ListTile(
      key: ValueKey('session-participant-$id'),
      dense: true,
      selected: current,
      leading: Checkbox(
        value: done,
        onChanged: c.combatActive
            ? (_) => _finishTurn(context, c, participants, index)
            : null,
      ),
      title: Text((entry['name'] ?? 'Participante').toString()),
      // 2.15.0: tocar abre o resumo do jogador ou a ficha do NPC.
      onTap: isPlayer
          ? () => _showCombatPlayer(context, c, entry)
          : isNpc
              ? () => _openNpc(context, c, id.substring(4))
              : null,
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
              ...conditions.map((condition) {
                final label = conditionLabel(condition, conditionRoundsLeft(entry, condition));
                return InputChip(
                  key: ValueKey('participant-condition-$id-$condition'),
                  avatar: conditionArtFor(condition) == null ? null : ConditionIcon(condition),
                  label: Text(label),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  tooltip: 'Remover $condition',
                  onPressed: () => _removeParticipantCondition(context, c, entry, condition),
                  onDeleted: () => _removeParticipantCondition(context, c, entry, condition),
                  deleteButtonTooltipMessage: 'Remover $condition',
                );
              }),
              IconButton(
                tooltip: 'Adicionar condição a ${entry['name'] ?? 'participante'}',
                onPressed: () => _addParticipantCondition(context, c, entry),
                icon: const Icon(Icons.healing_outlined, size: 18),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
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
            onPressed: () => _editInitiativeValue(context, c, entry),
            icon: const EditIcon(),
          ),
          IconButton(
            tooltip: 'Remover do combate',
            onPressed: () => _removeInitiative(context, c, entry),
            icon: const Icon(Icons.person_remove_outlined),
          ),
        ],
      ),
    );
  }

  Widget _generalConditionsCard(BuildContext context, Campaign c) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                AbyssArtIcon(abyssMasterArt('master_conditions'), size: abyssArtTitleSize),
                const SizedBox(width: 8),
                const Expanded(child: AbyssTabTitle('Condições gerais', compact: true)),
                IconButton(
                    tooltip: 'Adicionar condição geral',
                    onPressed: () => _addCondition(context, c),
                    icon: const Icon(Icons.add)),
              ]),
              if (c.conditions.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Nenhuma condição registrada.')),
              for (final (i, condition) in c.conditions.indexed)
                ListTile(
                  dense: true,
                  leading: ConditionIcon(condition, size: 24, fallback: Icons.warning_amber_rounded),
                  title: Text(condition),
                  trailing: IconButton(
                    onPressed: () => _removeCondition(context, c, i),
                    icon: const Icon(Icons.close),
                  ),
                ),
            ],
          ),
        ),
      );

  /// Histórico da sessão (registrar e limpar vieram do antigo Painel do Mestre).
  Widget _historyCard(BuildContext context, Campaign c) => Card(
        key: const ValueKey('session-history'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const AbyssArtIcon('assets/icons/action/item_scroll.webp'),
                const SizedBox(width: 8),
                const Expanded(child: AbyssTabTitle('Histórico', compact: true)),
                IconButton(
                    tooltip: 'Registrar acontecimento',
                    onPressed: () => _addLog(context, c),
                    icon: const Icon(Icons.add)),
              ]),
              if (c.sessionLog.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Nenhum acontecimento registrado.')),
              ...c.sessionLog.reversed.take(20).map((x) => ListTile(
                  dense: true,
                  leading: const AbyssArtIcon('assets/icons/action/item_scroll.webp'),
                  title: Text(x))),
              if (c.sessionLog.isNotEmpty)
                Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                        onPressed: () => _clearLog(context, c),
                        icon: const Icon(Icons.delete_sweep_outlined),
                        label: const Text('Limpar registro'))),
            ],
          ),
        ),
      );

  Future<void> _addLog(BuildContext context, Campaign c) async {
    final controller = TextEditingController();
    final value = await showSurgeDialog<String>(
        context: context,
        builder: (_) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Registrar acontecimento'),
                contentPadding: kKeyboardFormDialogPadding,
                content: KeyboardFormContent(child: TextField(
                    textCapitalization: TextCapitalization.sentences,
                    controller: controller,
                    autofocus: true,
                    minLines: 3,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        hintText: 'O que aconteceu na sessão?'))),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () =>
                          Navigator.pop(context, controller.text.trim()),
                      child: const Text('Registrar'))
                ])));
    if (value != null && value.isNotEmpty && context.mounted) {
      c.addSessionLog(value);
      await context.read<AppState>().updateCampaign(c);
    }
  }

  Future<void> _clearLog(BuildContext context, Campaign c) async {
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Limpar registro?'),
                content: const Text(
                    'Os acontecimentos registrados serão removidos.'),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar')),
                  DangerButton(
                      onPressed: () => Navigator.pop(context, true),
                      label: 'Limpar')
                ])));
    if (ok == true && context.mounted) {
      c.sessionLog.clear();
      await context.read<AppState>().updateCampaign(c);
    }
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
    final ratio = vida.max > 0 ? (vida.current / vida.max).clamp(0.0, 1.0) : 0.0;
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
      Text('${vida.current} / ${vida.max}', style: Theme.of(context).textTheme.bodySmall),
    ]);
  }

  /// Vida do participante: NPC pode ser ajustado pelo Mestre; jogador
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

  // 2.15.0: as notas ficam só aqui. O texto das antigas "Notas rápidas da
  // sessão" foi migrado para as notas privadas (Campaign.fromJson).
  Widget _notes(BuildContext context, Campaign c) =>
      ListView(key: const PageStorageKey('master-notes'), padding: const EdgeInsets.all(16), children: [
        Card(
            margin: cardSpacingMargin,
            child: ListTile(
                key: const ValueKey('notes-private'),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                leading: const Icon(Icons.lock_outline),
                title: const Text('Notas privadas do Mestre'),
                subtitle: Text(
                    c.masterNotes.isEmpty
                        ? 'Nenhuma nota privada.'
                        : c.masterNotes,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis),
                trailing: const EditIcon(),
                onTap: () => _editNotes(context, c, true))),
        Card(
            margin: cardSpacingMargin,
            child: ListTile(
                key: const ValueKey('notes-campaign'),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                leading: AbyssArtIcon(abyssSectionArt('sections')!),
                title: const Text('Notas da campanha'),
                subtitle: Text(c.notes.isEmpty ? 'Nenhuma nota.' : c.notes,
                    maxLines: 4, overflow: TextOverflow.ellipsis),
                trailing: const EditIcon(),
                onTap: () => _editNotes(context, c, false))),
      ]);

  Future<void> _editNotes(
      BuildContext context, Campaign c, bool private) async {
    final ctrl = TextEditingController(text: private ? c.masterNotes : c.notes);
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: Text(
                    private ? 'Notas privadas do Mestre' : 'Notas da campanha'),
                contentPadding: kKeyboardFormDialogPadding,
                content: KeyboardFormContent(child: TextField(controller: ctrl, minLines: 6, maxLines: 12)),
                actions: abyssDialogActions([
                  OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Salvar'))
                ])));
    if (ok == true && context.mounted) {
      if (private) {
        c.masterNotes = ctrl.text;
      } else {
        c.notes = ctrl.text;
      }
      await context.read<AppState>().updateCampaign(c);
    }
  }
}
