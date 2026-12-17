part of 'cloud_service.dart';

// 2.16.0: compartilhamento de fichas (tabela rpg_shared_characters e a função
// resolve_rpg_share_code), separado de cloud_service.dart sem mudar as
// requisições. O resto do app continua chamando CloudService.publishCharacter,
// lookupSharedCharacter, deleteSharedCharacter, sharedCharacterByCode e
// clearSharedCharacterPatch.
//
// 2.15.0: o Mestre não edita mais a ficha do jogador; o app não chama mais
// set_rpg_master_patch (a função continua no banco, sem mudança).
abstract final class _SharedCharacters {
  static Future<void> publish(CloudSession session, Map<String, dynamic> snapshot, String shareCode) async {
    await CloudService._request('POST', Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_shared_characters?on_conflict=owner_id,character_id'), headers: {
      'Authorization': 'Bearer ${session.accessToken}',
      'Prefer': 'resolution=merge-duplicates,return=minimal',
    }, body: {'owner_id': session.userId, 'character_id': snapshot['id'], 'share_code': shareCode, 'snapshot': snapshot, 'updated_at': DateTime.now().toUtc().toIso8601String()});
  }

  static Future<Map<String,dynamic>?> lookup(CloudSession session,String code) async {
    final decoded=await CloudService._rawRequest('POST',Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpc/resolve_rpg_share_code'),headers:{'Authorization':'Bearer ${session.accessToken}'},body:{'p_code':code.trim().toUpperCase()});
    if(decoded is! List || decoded.isEmpty) return null;
    return Map<String,dynamic>.from(decoded.first as Map);
  }

  static Future<void> delete(CloudSession session, String characterId) async {
    await CloudService._request('DELETE', Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_shared_characters?owner_id=eq.${Uri.encodeComponent(session.userId)}&character_id=eq.${Uri.encodeComponent(characterId)}'), headers: {
      'Authorization': 'Bearer ${session.accessToken}', 'Prefer': 'return=minimal',
    });
  }

  static Future<Map<String,dynamic>?> byCode(CloudSession session,String code) async {
    final uri=Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_shared_characters?share_code=eq.${Uri.encodeComponent(code)}&select=owner_id,character_id,share_code,snapshot,master_patch,master_patch_updated_at,updated_at&limit=1');
    final decoded=await CloudService._rawRequest('GET',uri,headers:{'Authorization':'Bearer ${session.accessToken}'});
    if(decoded is! List || decoded.isEmpty) return null;
    return Map<String,dynamic>.from(decoded.first as Map);
  }

  static Future<void> clearPatch(CloudSession session, String code) async {
    await CloudService._request('PATCH', Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_shared_characters?share_code=eq.${Uri.encodeComponent(code)}'), headers: {
      'Authorization': 'Bearer ${session.accessToken}', 'Prefer':'return=minimal',
    }, body: {'master_patch': <String,dynamic>{}, 'master_patch_updated_at': null});
  }
}
