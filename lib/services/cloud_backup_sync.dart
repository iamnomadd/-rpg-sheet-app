part of 'cloud_service.dart';

// 2.18.0 — sincronização mais leve do backup (rpg_cloud_backups):
// - o texto exato do updated_at do último download ou envio que deu certo
//   fica guardado neste aparelho, por usuário;
// - antes de baixar, consulta só o updated_at (sem o payload);
// - o envio sobre um backup que já existe é um PATCH condicional (user_id e
//   updated_at iguais ao esperado, devolvendo o updated_at novo). Nenhuma
//   linha devolvida = a nuvem mudou no meio (conflito).
// O servidor não muda: mesma tabela, mesmas políticas (select/insert/update).
class _BackupSync {
  static const stampKey = 'cloud_backup_synced_at';
  static const stampUserKey = 'cloud_backup_synced_user';

  static Uri _table(String query) => Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_cloud_backups?$query');

  static Map<String, String> _auth(CloudSession session) => {'Authorization': 'Bearer ${session.accessToken}'};

  /// updated_at (texto exato) da primeira linha de [decoded]; null sem linha.
  static String? _stampOf(Object? decoded) {
    if (decoded is! List || decoded.isEmpty || decoded.first is! Map) return null;
    final text = (decoded.first as Map)['updated_at']?.toString() ?? '';
    return text.isEmpty ? null : text;
  }

  /// O texto guardado para [userId] (null se não há, ou é de outro usuário).
  static Future<String?> savedStamp(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(stampUserKey) != userId) return null;
      final text = prefs.getString(stampKey) ?? '';
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  /// Guarda [text] para [userId]; null apaga.
  static Future<void> saveStamp(String userId, String? text) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (text == null || text.isEmpty) {
        await prefs.remove(stampKey);
        await prefs.remove(stampUserKey);
      } else {
        await prefs.setString(stampKey, text);
        await prefs.setString(stampUserKey, userId);
      }
    } catch (_) {}
  }

  /// Só o updated_at do backup. `exists` false = não há backup na nuvem.
  static Future<({bool exists, String? stamp})> remoteStamp(CloudSession session) async {
    if (!CloudService.configured) throw AppMessageException('Supabase ainda não configurado.');
    final decoded = await CloudService._rawRequest('GET',
        _table('user_id=eq.${Uri.encodeComponent(session.userId)}&select=updated_at&limit=1'),
        headers: _auth(session));
    if (decoded is! List || decoded.isEmpty) return (exists: false, stamp: null);
    return (exists: true, stamp: _stampOf(decoded));
  }

  /// Envia por cima do backup só se o updated_at na nuvem ainda for
  /// [expected] (texto exato). Devolve o updated_at novo (null se o servidor
  /// não devolveu). Sem linha atualizada: [CloudConflictException].
  static Future<String?> patchIfUnchanged(CloudSession session, Map<String, dynamic> payload, String expected) async {
    if (!CloudService.configured) throw AppMessageException('Supabase ainda não configurado neste site.');
    final decoded = await CloudService._rawRequest('PATCH',
        _table('user_id=eq.${Uri.encodeComponent(session.userId)}&updated_at=eq.${Uri.encodeComponent(expected)}&select=updated_at'),
        headers: {..._auth(session), 'Prefer': 'return=representation'},
        body: {'payload': payload, 'updated_at': DateTime.now().toUtc().toIso8601String()});
    if (decoded is! List || decoded.isEmpty) {
      throw const CloudConflictException('Há alterações mais recentes na nuvem. Sincronize novamente antes de enviar.');
    }
    return _stampOf(decoded);
  }

  /// Primeiro envio (não há backup): o mesmo upsert de antes, devolvendo o
  /// updated_at gravado (null se o servidor não devolveu).
  static Future<String?> insert(CloudSession session, Map<String, dynamic> payload) async {
    if (!CloudService.configured) throw AppMessageException('Supabase ainda não configurado neste site.');
    final decoded = await CloudService._rawRequest('POST', _table('on_conflict=user_id&select=updated_at'),
        headers: {..._auth(session), 'Prefer': 'resolution=merge-duplicates,return=representation'},
        body: {'user_id': session.userId, 'payload': payload, 'updated_at': DateTime.now().toUtc().toIso8601String()});
    return _stampOf(decoded);
  }
}
