part of 'campaigns_screen.dart';

// Condições da aba Sessão (da cena e dos participantes).
// 2.15.0: veio da tela duplicada de sessão (session_conditions.dart, apagada).
// O Mestre não envia mais nada à ficha do jogador remoto: o que ele aplica a
// um jogador remoto fica só no item da iniciativa (como pendência exibida).
// Condições com duração em rodadas (teste): condition_rounds.dart.
extension _MasterConditions on _MasterScreenState {
  /// Seletor de condição (entrada livre), o mesmo das condições gerais.
  Future<String?> _askConditionName(BuildContext context) {
    final controller = TextEditingController();
    return showSurgeDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Adicionar condição'),
        contentPadding: kKeyboardFormDialogPadding,
        content: KeyboardFormContent(child: TextField(
            textCapitalization: TextCapitalization.sentences,
            controller: controller,
            autofocus: true,
            decoration:
                const InputDecoration(hintText: 'Ex.: Envenenado — Goblin'))),
        actions: abyssDialogActions([
          OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Adicionar')),
        ]),
      ),
    );
  }

  Future<void> _addCondition(BuildContext context, Campaign campaign) async {
    final value = await _askConditionName(context);
    if (value != null && value.isNotEmpty && context.mounted) {
      campaign.conditions.add(value);
      await context.read<AppState>().updateCampaign(campaign);
    }
  }

  Future<void> _saveCombatChange(
      BuildContext context, AppState state, Campaign campaign) async {
    try {
      await state.updateCampaign(campaign);
    } catch (_) {
      if (context.mounted) {
        showGrimorioNotice(context, 'Não foi possível salvar.', kind: GrimorioNoticeKind.error);
      }
      return;
    }
    await _syncCombatState(campaign);
  }

  /// Seletor de condição do participante: duração opcional em rodadas (−/+,
  /// 0 = sem prazo), as condições pré-definidas (o nome salvo é o do preset)
  /// e "Outra..." com a entrada livre.
  Future<({String name, int? rounds})?> _pickParticipantCondition(
      BuildContext context, List<String> current) async {
    const other = '\u0000outra';
    var rounds = 0;
    final picked = await showSurgeDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => SimpleDialog(
          title: const Text('Adicionar condição'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 16, 8),
              child: Row(children: [
                const Expanded(child: Text('Duração')),
                IconButton(
                  key: const ValueKey('condition-rounds-minus'),
                  tooltip: 'Menos uma rodada',
                  onPressed: rounds > 0 ? () => setDialog(() => rounds--) : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                SizedBox(
                  width: 92,
                  child: Text(
                    rounds == 0 ? 'Sem prazo' : '$rounds rodada${rounds == 1 ? '' : 's'}',
                    key: const ValueKey('condition-rounds-value'),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  key: const ValueKey('condition-rounds-plus'),
                  tooltip: 'Mais uma rodada',
                  onPressed: rounds < 99 ? () => setDialog(() => rounds++) : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ]),
            ),
            ...conditionPresets
                .where((p) => !current.any((c) => sameCondition(c, p.name)))
                .map((p) => SimpleDialogOption(
                      onPressed: () => Navigator.pop(dialogContext, p.name),
                      child: Row(children: [
                        ConditionIcon(p.name, size: 24),
                        const SizedBox(width: 10),
                        Text(p.name)
                      ]),
                    )),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, other),
              child: const Row(children: [
                Icon(Icons.add),
                SizedBox(width: 10),
                Text('Outra...')
              ]),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return null;
    final duration = rounds > 0 ? rounds : null;
    if (picked != other) return (name: picked, rounds: duration);
    if (!context.mounted) return null;
    final typed = await _askConditionName(context);
    if (typed == null || typed.isEmpty) return null;
    return (name: conditionPresetFor(typed)?.name ?? typed, rounds: duration);
  }

  /// Ficha local do jogador desse participante (null para NPC, avulso e remoto).
  Character? _localPlayerOf(AppState state, Map<String, dynamic> entry) {
    if (entry['type'] != 'player') return null;
    final id = '${entry['id'] ?? ''}';
    return state.characters.where((c) => c.id == id).firstOrNull;
  }

  /// Fichas locais dos jogadores da iniciativa, por id.
  Map<String, Character> _localPlayers(AppState state, Campaign campaign) => {
        for (final entry in campaign.initiative)
          if (_localPlayerOf(state, entry) case final player?) player.id: player,
      };

  Future<void> _addParticipantCondition(BuildContext context, Campaign campaign,
      Map<String, dynamic> entry) async {
    final state = context.read<AppState>();
    final current = _participantConditions(state, campaign, entry);
    final picked = await _pickParticipantCondition(context, current);
    if (picked == null || picked.name.isEmpty || !context.mounted) return;
    final value = picked.name;
    if (current.any((c) => sameCondition(c, value))) return;
    final local = _localPlayerOf(state, entry);
    final remote = local == null &&
        entry['type'] == 'player' &&
        _remoteLink(campaign, '${entry['id'] ?? ''}') != null;
    if (local != null) {
      // Jogador com ficha neste aparelho: a condição vai para a ficha.
      local.conditions = patchedConditions(local.conditions, add: value);
      await state.updateCharacter(local);
    } else {
      entry['conditions'] =
          patchedConditions(initiativeConditions(entry), add: value);
      if (remote) {
        entry['conditionsRemoved'] = patchedConditions(
            conditionsFromRaw(entry['conditionsRemoved']),
            remove: value);
      }
    }
    setConditionRounds(entry, value, picked.rounds);
    campaign.addSessionLog(
        '${entry['name'] ?? 'Participante'} ficou com ${conditionLabel(value, picked.rounds)}.');
    if (!context.mounted) return;
    await _saveCombatChange(context, state, campaign);
  }

  Future<void> _removeParticipantCondition(BuildContext context,
      Campaign campaign, Map<String, dynamic> entry, String condition) async {
    final state = context.read<AppState>();
    final local = _localPlayerOf(state, entry);
    final remote = local == null &&
        entry['type'] == 'player' &&
        _remoteLink(campaign, '${entry['id'] ?? ''}') != null;
    if (local != null) {
      local.conditions = patchedConditions(local.conditions, remove: condition);
      await state.updateCharacter(local);
    } else if (remote) {
      // A ficha do jogador não muda: a condição só deixa de aparecer aqui.
      entry['conditionsRemoved'] = patchedConditions(
          conditionsFromRaw(entry['conditionsRemoved']),
          add: condition);
      entry['conditions'] =
          patchedConditions(initiativeConditions(entry), remove: condition);
    } else {
      final conditions = initiativeConditions(entry);
      if (!conditions.any((c) => sameCondition(c, condition))) return;
      entry['conditions'] = patchedConditions(conditions, remove: condition);
    }
    setConditionRounds(entry, condition, null);
    campaign.addSessionLog(
        '${entry['name'] ?? 'Participante'} não está mais com $condition.');
    if (!context.mounted) return;
    await _saveCombatChange(context, state, campaign);
  }

  /// Avança a rodada com as durações: as condições que chegam a 0 saem e
  /// aparece "Atordoado terminou em Borin". Quem chama grava a campanha.
  Future<void> _advanceRound(
      BuildContext context, AppState state, Campaign campaign) async {
    final players = _localPlayers(state, campaign);
    final before = {for (final p in players.values) p.id: List<String>.from(p.conditions)};
    final expired = advanceCampaignRound(campaign, localPlayers: players);
    for (final player in players.values) {
      if (!listEquals(before[player.id], player.conditions)) {
        await state.updateCharacter(player);
      }
    }
    for (final e in expired) {
      campaign.addSessionLog('${e.condition} terminou em ${e.name}.');
    }
    if (expired.isNotEmpty && context.mounted) {
      showGrimorioNotice(
          context,
          expired.length == 1
              ? '${expired.single.condition} terminou em ${expired.single.name}'
              : expired.map((e) => '${e.condition} terminou em ${e.name}').join(' • '));
    }
  }

  /// Volta a rodada restaurando as condições de antes do último avanço
  /// (inclusive as que tinham terminado). Quem chama grava a campanha.
  Future<void> _rewindRound(AppState state, Campaign campaign) async {
    final players = _localPlayers(state, campaign);
    final before = {for (final p in players.values) p.id: List<String>.from(p.conditions)};
    rewindCampaignRound(campaign, localPlayers: players);
    for (final player in players.values) {
      if (!listEquals(before[player.id], player.conditions)) {
        await state.updateCharacter(player);
      }
    }
  }

  Future<void> _removeCondition(
      BuildContext context, Campaign campaign, int index) async {
    if (index < 0 || index >= campaign.conditions.length) return;
    campaign.conditions.removeAt(index);
    await context.read<AppState>().updateCampaign(campaign);
  }
}
