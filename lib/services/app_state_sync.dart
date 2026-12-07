part of 'app_state.dart';

// Sincronização com a nuvem.
// Movido de app_state.dart na 1.3.105, sem mudança de comportamento.
mixin _AppStateSync on _AppStateBase {
  Map<String, dynamic> cloudPayload() => {
        'backupSchema': 5,
        'appVersion': appVersion,
        'characters': characters.map((e) => e.toJson()).toList(),
        'systems': systems.map((e) => e.toJson()).toList(),
        'campaigns': campaigns.map((e) => e.toJson()).toList(),
        'preferences': {
          'themeId': themeId,
          'largeText': largeText,
          'compactMode': compactMode,
          'reduceAnimations': reduceAnimations,
          'masterToolsEnabled': masterToolsEnabled,
        },
        'localChangedAt': lastLocalChangeUtc?.toIso8601String(),
        'deletedItems': deletedItems,
      };

  /// Aparelho sem fichas e sem campanhas.
  bool get isLocalEmpty => characters.isEmpty && campaigns.isEmpty;

  /// O envio substituiria um backup da nuvem com dados por um aparelho vazio.
  bool wouldOverwriteCloudWithEmpty(Map<String, dynamic>? cloudPayload) {
    if (!isLocalEmpty || cloudPayload == null) return false;
    final counts = AppState.backupCounts(cloudPayload);
    return counts.characters > 0 || counts.campaigns > 0;
  }

  /// Liga/desliga a marca de "aparelho apagado, nuvem a restaurar" e grava.
  Future<void> setCloudRestorePending(bool value) async {
    cloudRestorePending = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('cloud_restore_pending', value);
  }

  /// Sincroniza juntando por item (1.3.68): baixa a nuvem; sem backup, envia
  /// o aparelho; com backup, calcula a junção ([mergeBackups]), aplica no
  /// aparelho se mudou algo (sem marcar alteração local nova) e envia se a
  /// nuvem precisar. Se o envio esbarrar num conflito (a nuvem mudou no meio),
  /// refaz o ciclo uma vez.
  ///
  /// [automatic] (a sincronização ao abrir o app e a do salvamento): com o
  /// aparelho sem nada para guardar e sem sessão salva, não cria uma conta
  /// anônima nova (não chama ensureSession).
  @override
  Future<String> syncNow({bool silent = false, bool automatic = false}) async {
    if (_syncing) return syncStatus;
    if (!CloudService.configured) {
      syncStatus = 'Nuvem não configurada';
      if (!silent) notifyListeners();
      return syncStatus;
    }
    if (automatic && !hasDataToKeep && await CloudService.loadSession() == null) {
      syncStatus = 'Nada para sincronizar ainda';
      if (!silent) notifyListeners();
      return syncStatus;
    }
    _syncing = true;
    syncStatus = 'Sincronizando…';
    if (!silent) notifyListeners();
    try {
      for (var attempt = 1;; attempt++) {
        try {
          await _syncOnce();
          break;
        } on AppMessageException catch (e) {
          // Conflito no envio: a nuvem mudou entre o download e o envio.
          if (attempt >= 2 || !AppState._isCloudConflict(e)) rethrow;
        }
      }
      lastSyncUtc = DateTime.now().toUtc();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_sync_utc', lastSyncUtc!.toIso8601String());
      if (lastLocalChangeUtc != null) await prefs.setString('last_local_change_utc', lastLocalChangeUtc!.toIso8601String());
    } catch (e) {
      syncStatus = 'Falha na sincronização';
      // 2.0.0: mensagem genérica (tipo do erro e código HTTP, sem conteúdo).
      // 2.0.1: falta de internet não é reportada.
      if (!CloudService.isConnectionError(e)) ErrorReporter.report('manual', 'Falha na sincronização (${e.runtimeType}${e is CloudRequestException && e.statusCode != null ? ' ${e.statusCode}' : ''})', null);
      if (!silent) rethrow;
    } finally {
      _syncing = false;
      notifyListeners();
    }
    return syncStatus;
  }

  /// Há algo deste aparelho para guardar na nuvem (fichas, campanhas ou
  /// sistemas personalizados).
  bool get hasDataToKeep => characters.isNotEmpty || campaigns.isNotEmpty || systems.any((s) => !AppState._builtInSystemIds.contains(s.id));

  Future<void> _syncOnce() async {
    final revisionAtStart = _localRevision;
    final session = await CloudService.ensureSession();
    final cloud = await CloudService.downloadSnapshot(session);
    if (cloud == null) {
      // Nada a proteger na nuvem: envia o aparelho.
      if (cloudRestorePending) await setCloudRestorePending(false);
      await CloudService.uploadBackup(session, cloudPayload());
      syncStatus = 'Enviado para a nuvem';
      return;
    }
    final wasLocalEmpty = isLocalEmpty;
    // Aparelho vazio SEM exclusões registradas = "Apagar todos os dados" (ou
    // aparelho novo): não envia por cima da nuvem. Com exclusões (por exemplo,
    // a última ficha foi excluída), envia a junção normalmente.
    final blockEmptyUpload = wasLocalEmpty && deletedItems.isEmpty;
    final local = cloudPayload();
    final merged = mergeBackups(local, cloud.payload, localTime: lastLocalChangeUtc, cloudTime: cloud.updatedAt);
    final changesLocal = !AppState._sameData(merged, local);
    final changesCloud = !AppState._sameData(merged, cloud.payload);
    if (changesLocal || changesCloud) {
      // Alteração local durante a requisição: não sobrescreve o aparelho; a
      // próxima sincronização junta com segurança.
      if (revisionAtStart != _localRevision) {
        syncStatus = 'Alterações locais preservadas';
        return;
      }
    }
    if (changesLocal) {
      _applyingCloud = true;
      try {
        await replaceFromBackup(merged);
      } finally {
        _applyingCloud = false;
      }
    }
    var uploaded = false;
    var keptUnreadable = false;
    var unreadable = const <({String list, Object? item})>[];
    if (changesCloud) {
      if (blockEmptyUpload && AppState.backupHasData(cloud.payload)) {
        // Proteção da 1.3.66: um aparelho vazio nunca envia sozinho por cima de
        // um backup com dados (ele só recebe a nuvem neste ciclo).
      } else {
        // 1.3.95: algum item da nuvem (não excluído) não pôde ser lido neste
        // aparelho e sumiria do backup: não envia (a nuvem fica como está).
        // 1.3.96: guarda uma cópia de cada um e lista na Sincronização; só o
        // botão "Enviar mesmo assim" envia sem eles, e só com a cópia guardada.
        unreadable = AppState.cloudItemsMissingList(cloud.payload, cloudPayload(), deletedItems);
        final copied = unreadable.isEmpty || await _keepCloudUnreadableCopies(unreadable);
        if (unreadable.isNotEmpty && !(_sendWithoutUnreadable && copied)) {
          keptUnreadable = true;
        } else {
          await CloudService.uploadBackup(session, cloudPayload(), expectedCloudUpdatedAt: cloud.updatedAt);
          uploaded = true;
        }
      }
    }
    if (!keptUnreadable && cloudUnreadableItems.isNotEmpty) {
      cloudUnreadableItems = [];
      cloudUnreadableCopied = false;
    }
    // Depois do "Apagar todos os dados", a junção já trouxe a nuvem.
    if (cloudRestorePending) await setCloudRestorePending(false);
    syncStatus = uploaded
        ? 'Alterações enviadas'
        : keptUnreadable
            ? AppState.unreadableStatus(unreadable.length)
        : changesLocal
            ? 'Atualizado pela nuvem'
            : wasLocalEmpty && changesCloud
                ? 'Nada enviado: este aparelho está vazio'
                : 'Tudo sincronizado';
  }

  /// Guarda o JSON original de cada item da nuvem que não pôde ser lido (nas
  /// chaves de cópia da 1.3.95, sem gravar por cima) e lista os itens em
  /// [cloudUnreadableItems]. Devolve true se todas as cópias foram guardadas.
  Future<bool> _keepCloudUnreadableCopies(List<({String list, Object? item})> items) async {
    var ok = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final list in const ['characters', 'systems', 'campaigns']) {
        final ofList = [for (final entry in items) if (entry.list == list) entry.item];
        if (ofList.isEmpty) continue;
        if (await _keepUnreadableCopy(prefs, list, jsonEncode(ofList)) == null) ok = false;
      }
    } catch (_) {
      ok = false;
    }
    cloudUnreadableItems = [for (final entry in items) AppState.unreadableItemLabel(entry.list, entry.item)];
    cloudUnreadableCopied = ok;
    return ok;
  }

  /// "Manter na nuvem": não envia nada; só esconde a lista até a próxima
  /// sincronização encontrar os itens de novo.
  void keepUnreadableInCloud() {
    cloudUnreadableItems = [];
    notifyListeners();
  }

  /// "Enviar mesmo assim" (só pelo botão): sincroniza enviando o aparelho sem
  /// os itens da nuvem que não puderam ser lidos, desde que a cópia de cada um
  /// tenha sido guardada. Devolve a mensagem para mostrar.
  Future<String> sendWithoutUnreadable() async {
    _sendWithoutUnreadable = true;
    try {
      await syncNow(silent: true);
    } finally {
      _sendWithoutUnreadable = false;
    }
    if (cloudUnreadableItems.isNotEmpty && !cloudUnreadableCopied) {
      return 'Não foi possível guardar a cópia neste aparelho. Nada foi enviado.';
    }
    return syncStatus;
  }

  Future<void> setAutoSync(bool value) async {
    autoSync = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_sync', value);
    notifyListeners();
    if (value) await syncNow(silent: true);
  }
}
