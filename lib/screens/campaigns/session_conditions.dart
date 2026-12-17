part of 'campaigns_screen.dart';

// Condições das ferramentas da sessão (da cena e dos participantes).
// Movido de session_tools_screen.dart na 1.3.108, sem mudança de comportamento.
extension _SessionConditions on SessionToolsScreen {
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
    await _syncCombat(campaign);
  }

  /// Seletor de condição do participante: condições pré-definidas (o nome
  /// salvo é o do preset) e "Outra..." com a entrada livre.
  Future<String?> _pickParticipantCondition(
      BuildContext context, List<String> current) async {
    const other = '\u0000outra';
    final picked = await showSurgeDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Adicionar condição'),
        children: [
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
    );
    if (picked != other) return picked;
    if (!context.mounted) return null;
    final typed = await _askConditionName(context);
    if (typed == null || typed.isEmpty) return typed;
    return conditionPresetFor(typed)?.name ?? typed;
  }

  /// Leva a mudança de condição para a ficha do jogador: local grava em
  /// character.conditions; remota envia patch só com 'conditions' (nunca
  /// vida/recursos). Devolve false se não foi possível sincronizar.
  Future<bool> _syncPlayerCondition(BuildContext context, AppState state,
      Campaign campaign, Map<String, dynamic> entry,
      {String? add, String? remove}) async {
    final id = '${entry['id'] ?? ''}';
    final local = state.characters.where((c) => c.id == id);
    try {
      if (local.isNotEmpty) {
        final character = local.first;
        character.conditions =
            patchedConditions(character.conditions, add: add, remove: remove);
        await state.updateCharacter(character);
        return true;
      }
      final link = _remoteLink(campaign, id);
      if (link == null) return true;
      final session = await CloudService.ensureSession();
      final code = '${link['shareCode']}';
      // Base atual: patch pendente do mestre (se já tiver condições) ou o
      // snapshot mais recente da ficha; o patch substitui o anterior.
      final shared = await CloudService.sharedCharacterByCode(session, code);
      final pending = shared?['master_patch'];
      final snapshot = shared?['snapshot'] is Map
          ? shared!['snapshot'] as Map
          : link['snapshot'] as Map;
      final base = pending is Map && pending['conditions'] is List
          ? conditionsFromRaw(pending['conditions'])
          : conditionsFromRaw(snapshot['conditions']);
      final next = patchedConditions(base, add: add, remove: remove);
      await CloudService.updateSharedCharacterPatch(
          session, code, {'conditions': next});
      // O snapshot só muda pela sincronização real; até lá a exibição usa as
      // pendências guardadas no item da iniciativa.
      return true;
    } catch (_) {
      if (context.mounted) {
        showGrimorioNotice(context, 'Não foi possível enviar a condição para a ficha do jogador. Verifique a conexão e tente de novo.', kind: GrimorioNoticeKind.error);
      }
      return false;
    }
  }

  Future<void> _addParticipantCondition(BuildContext context, Campaign campaign,
      Map<String, dynamic> entry) async {
    final state = context.read<AppState>();
    final current = _participantConditions(state, campaign, entry);
    final value = await _pickParticipantCondition(context, current);
    if (value == null || value.isEmpty || !context.mounted) return;
    if (current.any((c) => sameCondition(c, value))) return;
    final id = '${entry['id'] ?? ''}';
    final isPlayer = entry['type'] == 'player';
    final isLocal = isPlayer && state.characters.any((c) => c.id == id);
    final isRemote = isPlayer && !isLocal && _remoteLink(campaign, id) != null;
    if (isPlayer &&
        !await _syncPlayerCondition(context, state, campaign, entry,
            add: value)) {
      return;
    }
    if (isRemote) {
      // Pendente até o snapshot do jogador confirmar.
      entry['conditions'] =
          patchedConditions(initiativeConditions(entry), add: value);
      entry['conditionsRemoved'] = patchedConditions(
          conditionsFromRaw(entry['conditionsRemoved']),
          remove: value);
    } else if (!isLocal) {
      entry['conditions'] =
          patchedConditions(initiativeConditions(entry), add: value);
    }
    campaign
        .addSessionLog('${entry['name'] ?? 'Participante'} ficou com $value.');
    if (!context.mounted) return;
    await _saveCombatChange(context, state, campaign);
  }

  Future<void> _removeParticipantCondition(BuildContext context,
      Campaign campaign, Map<String, dynamic> entry, String condition) async {
    final state = context.read<AppState>();
    final conditions = initiativeConditions(entry);
    final id = '${entry['id'] ?? ''}';
    final isPlayer = entry['type'] == 'player';
    final isLocal = isPlayer && state.characters.any((c) => c.id == id);
    final isRemote = isPlayer && !isLocal && _remoteLink(campaign, id) != null;
    if (isLocal || isRemote) {
      if (!await _syncPlayerCondition(context, state, campaign, entry,
          remove: condition)) {
        return;
      }
      if (isRemote) {
        // Pendente até o snapshot do jogador confirmar.
        entry['conditionsRemoved'] = patchedConditions(
            conditionsFromRaw(entry['conditionsRemoved']),
            add: condition);
        entry['conditions'] = patchedConditions(conditions, remove: condition);
      }
    } else {
      if (!conditions.remove(condition)) return;
      entry['conditions'] = conditions;
    }
    campaign.addSessionLog(
        '${entry['name'] ?? 'Participante'} não está mais com $condition.');
    if (!context.mounted) return;
    await _saveCombatChange(context, state, campaign);
  }

  Future<void> _removeCondition(
      BuildContext context, Campaign campaign, int index) async {
    if (index < 0 || index >= campaign.conditions.length) return;
    campaign.conditions.removeAt(index);
    await context.read<AppState>().updateCampaign(campaign);
  }
}
