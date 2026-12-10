part of 'campaigns_screen.dart';

// Ações da aba Jogadores do Mestre: vínculo por código, fichas remotas e locais.
// Movido de master_screen.dart na 1.3.106, sem mudança de comportamento.
extension _MasterPlayers on _MasterScreenState {
  Future<void> _linkByCode(BuildContext context, Campaign c) async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
        context: context,
        builder: (_) => AlertDialog(
              actionsOverflowDirection: VerticalDirection.up,
              title: const Text('Vincular ficha'),
              contentPadding: kKeyboardFormDialogPadding,
              content: KeyboardFormContent(child: TextField(
                  controller: ctrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                      labelText: 'Código da ficha', hintText: 'AB12-CD34'))),
              actions: abyssDialogActions([
                OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () =>
                        Navigator.pop(context, ctrl.text.trim().toUpperCase()),
                    child: const Text('Solicitar acesso'))
              ]),
            ));
    if (code == null || code.isEmpty || !context.mounted) return;
    try {
      final session = await CloudService.ensureSession();
      final shared = await CloudService.lookupSharedCharacter(session, code);
      if (shared == null) throw Exception('Código de ficha não encontrado.');
      await CloudService.requestCharacterLink(session, shared, c.id);
      c.linkedCharacters.removeWhere((e) => e['shareCode'] == code);
      c.linkedCharacters.add({
        'shareCode': code,
        'status': 'pending',
        'snapshot': <String, dynamic>{
          'id': shared['character_id'],
          'name': shared['display_name'] ?? 'Ficha'
        },
        'ownerId': shared['owner_id']
      });
      await context.read<AppState>().updateCampaign(c);
      if (!context.mounted) return;
      showGrimorioNotice(context, 'Solicitação enviada ao jogador.', kind: GrimorioNoticeKind.success);
    } catch (e) {
      debugPrint('Vincular ficha falhou: $e');
      if (!context.mounted) return;
      showGrimorioNotice(context, 'Não foi possível vincular a ficha. Confira o código e a conexão.', kind: GrimorioNoticeKind.error);
    }
  }

  /// Desfaz o vínculo com uma ficha remota: primeiro na nuvem; só se der
  /// certo, tira da campanha e da iniciativa.
  Future<void> _unlinkRemote(
      BuildContext context, Campaign c, Map<String, dynamic> link) async {
    final snap = link['snapshot'] is Map ? link['snapshot'] as Map : const {};
    final name = '${snap['name'] ?? 'Ficha'}';
    if (!await confirmDelete(context,
        title: 'Desvincular ficha?',
        message:
            '"$name" sairá da campanha e da iniciativa. Para vincular de novo, o jogador precisará aprovar um novo pedido.',
        confirmLabel: 'Desvincular')) {
      return;
    }
    if (!context.mounted) return;
    final state = context.read<AppState>();
    final code = '${link['shareCode'] ?? ''}';
    try {
      final session = await CloudService.ensureSession();
      if (link['status'] == 'approved') {
        // Melhor esforço: o jogador não aplica depois um patch antigo do Mestre.
        try {
          await CloudService.updateSharedCharacterPatch(
              session, code, <String, dynamic>{});
        } catch (_) {}
      }
      final requestId = '${link['requestId'] ?? ''}';
      final deleted = requestId.isNotEmpty
          ? await CloudService.deleteLinkRequest(session, requestId)
          : await CloudService.deleteOwnLinkRequestByCode(session, c.id, code);
      // Nada apagado: se a linha já não existe (ex.: o jogador apagou a
      // ficha), é sucesso; se ainda existe, a falha é real.
      final stillExists = deleted
          ? null
          : await CloudService.linkRequestExists(session,
              requestId: requestId, campaignId: c.id, shareCode: code);
      if (!canRemoveLinkLocally(deleted: deleted, stillExists: stillExists)) {
        throw Exception(
            'o servidor ainda não permite desfazer vínculos. A atualização do banco (migration v150) precisa ser aplicada.');
      }
    } catch (e) {
      debugPrint('Desvincular falhou: $e');
      if (context.mounted) {
        showGrimorioNotice(context, 'Não foi possível desvincular. Verifique a conexão.', kind: GrimorioNoticeKind.error);
      }
      return;
    }
    final initiativeChanged = removeRemoteLink(c, link);
    await state.updateCampaign(c);
    if (initiativeChanged) await _syncCombatState(c);
  }

  Future<void> _editRemoteCharacter(
      BuildContext context, Campaign c, Map<String, dynamic> link) async {
    final snap = Map<String, dynamic>.from(link['snapshot'] as Map? ?? {});
    final resources =
        Map<String, dynamic>.from(snap['resourceValues'] as Map? ?? {});
    final conditions =
        (snap['conditions'] as List? ?? []).map((e) => e.toString()).toList();
    // A vida (Vida/PV) do jogador é só dele: o mestre não vê nem envia esse campo.
    final ctrls = {
      for (final e in resources.entries)
        if (!isLifeResourceKey(e.key))
          e.key: TextEditingController(text: '${e.value}')
    };
    final cond = TextEditingController(text: conditions.join(', '));
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
              actionsOverflowDirection: VerticalDirection.up,
              title: Text('Atualizar ${snap['name'] ?? 'ficha'}'),
              contentPadding: kKeyboardFormDialogPadding,
              content: KeyboardFormContent(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                ...ctrls.entries.map((e) => TextField(
                    controller: e.value,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: e.key))),
                TextField(
                    controller: cond,
                    decoration: const InputDecoration(
                        labelText: 'Condições',
                        hintText: 'Separadas por vírgula'),
                    maxLines: 2),
              ])),
              actions: abyssDialogActions([
                OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Enviar ao jogador'))
              ]),
            ));
    if (ok != true || !context.mounted) return;
    final values = <String, int>{};
    for (final e in ctrls.entries) {
      final v = int.tryParse(e.value.text.trim());
      if (v != null) values[e.key] = v;
    }
    final newConditions = cond.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    try {
      final session = await CloudService.ensureSession();
      await CloudService.updateSharedCharacterPatch(
          session,
          '${link['shareCode']}',
          {'resourceValues': values, 'conditions': newConditions});
    } catch (e) {
      debugPrint('Sincronizar vínculo falhou: $e');
      if (context.mounted) {
        showGrimorioNotice(context, 'Não foi possível sincronizar. Verifique a conexão.', kind: GrimorioNoticeKind.error);
      }
    }
  }

  /// Tira das pendências de condição dos jogadores remotos o que o snapshot
  /// novo já confirmou.
  void _pruneConfirmedConditions(Campaign c) {
    for (final entry in c.initiative) {
      if (entry['type'] != 'player') continue;
      final link = _remoteLink(c, '${entry['id'] ?? ''}');
      if (link == null) continue;
      final pruned = pruneConfirmed(
        conditionsFromRaw((link['snapshot'] as Map)['conditions']),
        initiativeConditions(entry),
        conditionsFromRaw(entry['conditionsRemoved']),
      );
      if (entry.containsKey('conditions') || pruned.add.isNotEmpty) {
        entry['conditions'] = pruned.add;
      }
      if (entry.containsKey('conditionsRemoved') || pruned.remove.isNotEmpty) {
        entry['conditionsRemoved'] = pruned.remove;
      }
    }
  }

  Future<bool> _refreshRemotePlayers(BuildContext context, Campaign c,
      {bool quiet = false}) async {
    // Capturado antes dos awaits: salva mesmo se a tela fechar durante a busca.
    final appState = context.read<AppState>();
    try {
      final session = await CloudService.ensureSession();
      final links = await CloudService.approvedLinksForCampaign(session, c.id);
      final approvedCodes = <String>{};
      final missingShared = <String>{};
      for (final link in links) {
        approvedCodes.add('${link['share_code']}');
        final shared = await CloudService.sharedCharacterByCode(
            session, '${link['share_code']}');
        if (shared == null) {
          // Ficha apagada pelo jogador: o vínculo sai da lista e, se o
          // servidor permitir, da nuvem também (melhor esforço).
          missingShared.add('${link['share_code']}');
          try {
            await CloudService.deleteLinkRequest(session, '${link['id']}');
          } catch (_) {}
          continue;
        }
        c.linkedCharacters
            .removeWhere((e) => e['shareCode'] == link['share_code']);
        c.linkedCharacters.add({
          'requestId': link['id'],
          'shareCode': link['share_code'],
          'status': 'approved',
          'snapshot': shared['snapshot'],
          'ownerId': shared['owner_id']
        });
      }
      var initiativeChanged = false;
      for (final stale in staleRemoteLinks(
          local: c.linkedCharacters,
          approvedCodes: approvedCodes,
          missingSharedCodes: missingShared)) {
        initiativeChanged = removeRemoteLink(c, stale) || initiativeChanged;
      }
      _pruneConfirmedConditions(c);
      await appState.updateCampaign(c);
      if (initiativeChanged) await _syncCombatState(c);
      return true;
    } catch (e) {
      debugPrint('Atualizar vínculos falhou: $e');
      if (!quiet && context.mounted) {
        showGrimorioNotice(context, 'Não foi possível atualizar os vínculos. Verifique a conexão.', kind: GrimorioNoticeKind.error);
      }
      return false;
    }
  }

  Future<void> _pickLocalPlayers(
      BuildContext context, AppState state, Campaign c) async {
    final selected = Set<String>.from(c.characterIds);
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => StatefulBuilder(
            builder: (context, setLocal) => AlertDialog(
                    actionsOverflowDirection: VerticalDirection.up,
                    title: const Text('Jogadores da campanha'),
                    content: SizedBox(
                        width: double.maxFinite,
                        child: state.characters.isEmpty
                            ? const Text('Nenhuma ficha criada neste aparelho.')
                            : ListView(
                                shrinkWrap: true,
                                children: state.characters
                                    .map((ch) => CheckboxListTile(
                                        value: selected.contains(ch.id),
                                        title: Text(ch.name),
                                        onChanged: (v) => setLocal(() =>
                                            v == true
                                                ? selected.add(ch.id)
                                                : selected.remove(ch.id))))
                                    .toList())),
                    actions: abyssDialogActions([
                      OutlinedButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancelar')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Salvar'))
                    ]))));
    if (ok == true && context.mounted) {
      c.characterIds = selected.toList();
      await context.read<AppState>().updateCampaign(c);
    }
  }
}
