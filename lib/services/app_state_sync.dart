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
  /// 2.18.0: com o updated_at guardado e a nuvem igual a ele (consulta só do
  /// updated_at), não baixa o backup; o envio é condicional (PATCH). Pedido
  /// feito durante uma sincronização (e o "Alterações locais preservadas")
  /// roda mais uma vez no fim, com o estado mais novo. Depois de uma falha,
  /// não tenta de novo na hora.
  ///
  /// [automatic] (a sincronização ao abrir o app e a do salvamento): com o
  /// aparelho sem nada para guardar e sem sessão salva, não cria uma conta
  /// anônima nova (não chama ensureSession).
  @override
  Future<String> syncNow({bool silent = false, bool automatic = false}) async {
    if (_syncing) {
      // 2.18.0: antes este pedido se perdia; agora roda no fim.
      _syncAgain = true;
      return syncStatus;
    }
    var status = await _syncCycle(silent: silent, automatic: automatic);
    final again = _syncAgain || status == AppState.localChangesKeptStatus;
    _syncAgain = false;
    if (again && _lastSyncSucceeded) {
      status = await _syncCycle(silent: true, automatic: automatic);
      _syncAgain = false;
    }
    return status;
  }

  Future<String> _syncCycle({required bool silent, required bool automatic}) async {
    _lastSyncSucceeded = false;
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
          await _syncOnce(full: attempt > 1);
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
      _lastSyncSucceeded = true;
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

  /// 2.18.0: agenda a sincronização automática depois de um salvamento: 4 s
  /// sem alterações, no máximo 20 s depois da primeira alteração pendente.
  void _scheduleAutoSync() {
    // O limite de 20 s conta da primeira alteração pendente (um timer só,
    // que não é reiniciado); a espera de 4 s recomeça a cada alteração.
    _autoSyncMaxTimer ??= Timer(AppState.autoSyncMaxWait, _runPendingAutoSync);
    _autoSyncDebounce?.cancel();
    _autoSyncDebounce = Timer(AppState.autoSyncIdle, _runPendingAutoSync);
  }

  void _runPendingAutoSync() {
    _autoSyncDebounce?.cancel();
    _autoSyncDebounce = null;
    _autoSyncMaxTimer?.cancel();
    _autoSyncMaxTimer = null;
    if (autoSync) syncNow(silent: true, automatic: true);
  }

  /// 2.18.0: o app foi para segundo plano: com alteração esperando a
  /// sincronização automática, tenta enviar na hora.
  Future<void> flushPendingSync() async {
    if (_autoSyncDebounce == null) return;
    _runPendingAutoSync();
  }

  /// 2.18.0: o app voltou para a frente depois de uma sincronização que
  /// falhou: tenta de novo (uma vez, nesta volta).
  void retrySyncAfterFailure() {
    if (!autoSync || !loaded || _syncing || syncStatus != 'Falha na sincronização') return;
    syncNow(silent: true, automatic: true);
  }

  /// Há algo deste aparelho para guardar na nuvem (fichas, campanhas ou
  /// sistemas personalizados).
  bool get hasDataToKeep => characters.isNotEmpty || campaigns.isNotEmpty || systems.any((s) => !AppState._builtInSystemIds.contains(s.id));

  /// 2.18.0: o caminho leve só vale sem nenhuma situação que precise da nuvem
  /// inteira (aparelho vazio, restauração pendente, itens ilegíveis da nuvem
  /// ou deste aparelho, imagens ilegíveis, "Enviar mesmo assim").
  bool get _lightSyncAllowed =>
      !cloudRestorePending && !isLocalEmpty && cloudUnreadableItems.isEmpty && !_sendWithoutUnreadable && loadWarning == null && _unreadableImages.isEmpty;

  /// Resumo (comprimento + dois hashes FNV-1a de 32 bits) dos dados de um
  /// backup, para saber se o aparelho mudou desde a última sincronização.
  static String _dataDigest(Map<String, dynamic> payload) {
    final text = jsonEncode(backupDataView(payload));
    var a = 0x811c9dc5, b = 0x01000193 ^ 0x5bd1e995;
    for (var i = 0; i < text.length; i++) {
      final c = text.codeUnitAt(i);
      a = ((((a ^ c) & 0xff) << 24) + (a ^ c) * 403) & 0xffffffff;
      b = (((((b ^ c) & 0xff) << 24) + (b ^ c) * 403) & 0xffffffff) ^ (i & 0xffff);
    }
    return '${text.length}:${a.toRadixString(16)}:${b.toRadixString(16)}';
  }

  /// Guarda o updated_at (texto exato) e o resumo dos dados que estão na
  /// nuvem; sem [stamp], apaga (a próxima sincronização baixa tudo).
  Future<void> _rememberCloud(CloudSession session, String? stamp, Map<String, dynamic>? data) async {
    final keep = stamp == null || data == null ? null : stamp;
    _knownCloudStamp = keep;
    await CloudService.saveBackupStamp(session.userId, keep);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (stamp == null || data == null) {
        await prefs.remove(AppState.syncedDigestKey);
      } else {
        await prefs.setString(AppState.syncedDigestKey, _dataDigest(data));
      }
    } catch (_) {}
  }

  /// Envia [payload] por cima do backup [cloud] (condicional) e devolve o
  /// updated_at novo.
  Future<String?> _uploadOver(CloudSession session, CloudSnapshot cloud, Map<String, dynamic> payload) async {
    final expected = cloud.updatedAtText;
    if (expected != null && expected.isNotEmpty) return CloudService.uploadBackupIfUnchanged(session, payload, expected);
    // Sem o texto do updated_at (não deve acontecer): o envio de antes.
    await CloudService.uploadBackup(session, payload, expectedCloudUpdatedAt: cloud.updatedAt);
    return null;
  }

  /// 2.18.0: caminho leve. Devolve true se a sincronização terminou aqui.
  Future<bool> _lightSync(CloudSession session) async {
    if (!_lightSyncAllowed) return false;
    final saved = await CloudService.savedBackupStamp(session.userId);
    // Outra aba (mesmo armazenamento) sincronizou depois: caminho completo.
    if (saved == null || saved != _knownCloudStamp) return false;
    String? digest;
    try {
      digest = (await SharedPreferences.getInstance()).getString(AppState.syncedDigestKey);
    } catch (_) {}
    if (digest == null) return false;
    final remote = await CloudService.backupStamp(session);
    if (!remote.exists || remote.stamp != saved) return false;
    // A nuvem é a mesma da última sincronização.
    final payload = cloudPayload();
    if (_dataDigest(payload) == digest) {
      syncStatus = 'Tudo sincronizado';
      return true;
    }
    final stamp = await CloudService.uploadBackupIfUnchanged(session, payload, saved);
    await _rememberCloud(session, stamp, payload);
    syncStatus = 'Alterações enviadas';
    return true;
  }

  Future<void> _syncOnce({bool full = false}) async {
    final revisionAtStart = _localRevision;
    final session = await CloudService.ensureSession();
    if (!full && await _lightSync(session)) return;
    final cloud = await CloudService.downloadSnapshot(session);
    if (cloud == null) {
      // Nada a proteger na nuvem: envia o aparelho.
      if (cloudRestorePending) await setCloudRestorePending(false);
      final payload = cloudPayload();
      final stamp = await CloudService.insertBackup(session, payload);
      await _rememberCloud(session, stamp, payload);
      syncStatus = 'Enviado para a nuvem';
      return;
    }
    final wasLocalEmpty = isLocalEmpty;
    // Aparelho vazio SEM exclusões registradas = "Apagar todos os dados" (ou
    // aparelho novo): não envia por cima da nuvem. Com exclusões (por exemplo,
    // a última ficha foi excluída), envia a junção normalmente.
    final blockEmptyUpload = wasLocalEmpty && deletedItems.isEmpty;
    // Rodada 1: chave de imagens ilegível com as imagens na nuvem: as da
    // nuvem voltam para o aparelho (e são gravadas).
    await _restoreUnreadableImagesFromCloud(cloud.payload);
    // 2.18.0: ficha com a chave de imagens ilegível leva as imagens da nuvem.
    final local = _keepCloudImagesOfUnreadable(cloudPayload(), cloud.payload);
    final merged = mergeBackups(local, cloud.payload, localTime: lastLocalChangeUtc, cloudTime: cloud.updatedAt);
    final changesLocal = !AppState._sameData(merged, local);
    final changesCloud = !AppState._sameData(merged, cloud.payload);
    if (changesLocal || changesCloud) {
      // Alteração local durante a requisição: não sobrescreve o aparelho; a
      // próxima sincronização junta com segurança.
      if (revisionAtStart != _localRevision) {
        await _rememberCloud(session, null, null);
        syncStatus = AppState.localChangesKeptStatus;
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
    var blocked = false;
    var unreadable = const <({String list, Object? item})>[];
    if (changesCloud) {
      if (blockEmptyUpload && AppState.backupHasData(cloud.payload)) {
        // Proteção da 1.3.66: um aparelho vazio nunca envia sozinho por cima de
        // um backup com dados (ele só recebe a nuvem neste ciclo).
        blocked = true;
      } else {
        // 1.3.95: algum item da nuvem (não excluído) não pôde ser lido neste
        // aparelho e sumiria do backup: não envia (a nuvem fica como está).
        // 1.3.96: guarda uma cópia de cada um e lista na Sincronização; só o
        // botão "Enviar mesmo assim" envia sem eles, e só com a cópia guardada.
        final payload = _keepCloudImagesOfUnreadable(cloudPayload(), cloud.payload);
        unreadable = AppState.cloudItemsMissingList(cloud.payload, payload, deletedItems);
        final copied = unreadable.isEmpty || await _keepCloudUnreadableCopies(unreadable);
        if (unreadable.isNotEmpty && !(_sendWithoutUnreadable && copied)) {
          keptUnreadable = true;
        } else {
          final stamp = await _uploadOver(session, cloud, payload);
          uploaded = true;
          await _rememberCloud(session, stamp, payload);
        }
      }
    }
    // 2.18.0: aparelho e nuvem iguais: guarda o updated_at da nuvem.
    if (!changesCloud) {
      await _rememberCloud(session, cloud.updatedAtText, merged);
    } else if (!uploaded || blocked || keptUnreadable) {
      await _rememberCloud(session, null, null);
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
