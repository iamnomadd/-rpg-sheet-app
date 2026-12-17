part of 'campaigns_screen.dart';

// Aba Jogadores do Mestre: vínculo por código, HUD dos jogadores vinculados
// (master_player_hud.dart) e fichas locais.
// 2.15.0: o Mestre não edita mais a ficha do jogador ("Atualizar ficha…" e
// "Enviar ao jogador" saíram, e o app não chama mais set_rpg_master_patch).
extension _MasterPlayers on _MasterScreenState {
  Widget _players(BuildContext context, AppState state, Campaign c, {int hudPageSize = 1, bool hudShowAll = false}) =>
      LazyListView(key: const PageStorageKey('master-players'), padding: const EdgeInsets.all(16), children: [
        Card(
            child: ListTile(
                leading: AbyssArtIcon(abyssMasterArt('master_players')),
                title: const Text('Vincular ficha por código'),
                subtitle: const Text(
                    'Solicite acesso seguro à ficha de outro jogador.'),
                trailing: Wrap(children: [
                  IconButton(
                      tooltip: 'Atualizar vínculos',
                      onPressed: () => _refreshRemotePlayers(context, c),
                      icon: const Icon(Icons.sync)),
                  const Icon(Icons.chevron_right)
                ]),
                onTap: () => _linkByCode(context, c))),
        if (c.linkedCharacters.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Row(children: [
            Expanded(child: AbyssTabTitle('Vínculos remotos', compact: true)),
          ]),
          _PlayerHud(
            key: ValueKey('player-hud-${c.id}'),
            links: c.linkedCharacters,
            systems: state.systems,
            onOpen: (link) => _showPlayerSummary(context, link),
            onUnlink: (link) => _unlinkRemote(context, c, link),
            pageSize: hudPageSize,
            showAll: hudShowAll,
            initialIndex: _hudIndex[c.id] ?? 0,
            onIndexChanged: (i) => _hudIndex[c.id] = i,
          ),
        ],
        Row(children: [
          const Expanded(
              child: AbyssTabTitle('Jogadores locais', compact: true)),
          IconButton(
              tooltip: 'Selecionar fichas locais',
              onPressed: () => _pickLocalPlayers(context, state, c),
              icon: const Icon(Icons.person_add_alt_1))
        ]),
        if (c.characterIds.isEmpty)
          const Card(
              child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Nenhum jogador vinculado a esta campanha.'))),
        LazyItems(c.characterIds, (_, id) {
          final found = state.characters.where((x) => x.id == id);
          if (found.isEmpty) return const SizedBox.shrink();
          final ch = found.first;
          return Card(
              margin: cardSpacingMargin,
              child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  leading: AbyssArtIcon(abyssMasterArt('master_players')),
                  title: Text(ch.name),
                  subtitle: Text(ch.resourceValues.entries
                      .map((e) =>
                          '${e.key}: ${e.value}/${ch.resourceMaxValues[e.key] ?? e.value}')
                      .take(3)
                      .join(' • ')),
                  trailing: ch.conditions.isEmpty
                      ? null
                      : Text('${ch.conditions.length} status')));
        }),
      ]);

  Future<void> _linkByCode(BuildContext context, Campaign c) async {
    final ctrl = TextEditingController();
    final code = await showSurgeDialog<String>(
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
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (_) => StatefulBuilder(
            builder: (context, setLocal) => AlertDialog(
                    actionsOverflowDirection: VerticalDirection.up,
                    title: const Text('Jogadores da campanha'),
                    content: SizedBox(
                        width: double.maxFinite,
                        child: state.characters.isEmpty
                            ? const Text('Nenhuma ficha criada neste aparelho.')
                            : LazyListView(
                                shrinkWrap: true,
                                children: [LazyItems(state.characters, (_, ch) => CheckboxListTile(
                                        value: selected.contains(ch.id),
                                        title: Text(ch.name),
                                        onChanged: (v) => setLocal(() =>
                                            v == true
                                                ? selected.add(ch.id)
                                                : selected.remove(ch.id))))])),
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
