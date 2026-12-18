part of 'cloud_service.dart';

// 2.17.0: vínculos entre fichas e campanhas (tabela
// rpg_character_link_requests), separados de cloud_service.dart sem mudar as
// requisições. O resto do app continua chamando pelos mesmos nomes em
// CloudService.
abstract final class _LinkRequests {
  static Future<void> requestCharacterLink(CloudSession session, Map<String, dynamic> shared, String campaignId) async {
    await CloudService._request('POST', Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_character_link_requests'), headers: {
      'Authorization': 'Bearer ${session.accessToken}', 'Prefer': 'return=minimal',
    }, body: {'share_code': shared['share_code'], 'character_owner_id': shared['owner_id'], 'requester_id': session.userId, 'campaign_id': campaignId, 'status': 'pending'});
  }

  static Future<List<Map<String,dynamic>>> incomingLinkRequests(CloudSession session) async {
    final uri=Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_character_link_requests?character_owner_id=eq.${Uri.encodeComponent(session.userId)}&status=eq.pending&select=id,share_code,requester_id,campaign_id,status,created_at&order=created_at.desc');
    final decoded=await CloudService._rawRequest('GET',uri,headers:{'Authorization':'Bearer ${session.accessToken}'});
    return (decoded as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  }

  static Future<void> updateLinkStatus(CloudSession session, String requestId, String status) async {
    await CloudService._request('PATCH', Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_character_link_requests?id=eq.${Uri.encodeComponent(requestId)}'), headers: {
      'Authorization': 'Bearer ${session.accessToken}', 'Prefer': 'return=minimal',
    }, body: {'status': status, 'updated_at': DateTime.now().toUtc().toIso8601String()});
  }

  /// DELETE devolve 2xx mesmo quando o RLS não deixa apagar nada; com
  /// return=representation a resposta lista as linhas realmente apagadas.
  static Future<bool> deleteLinkRequest(CloudSession session, String requestId) async {
    final decoded=await CloudService._rawRequest('DELETE', Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_character_link_requests?id=eq.${Uri.encodeComponent(requestId)}'), headers: {
      'Authorization': 'Bearer ${session.accessToken}', 'Prefer': 'return=representation',
    });
    return decoded is List && decoded.isNotEmpty;
  }

  /// Vínculo do Mestre localizado pelo código (pedido pendente guarda só
  /// shareCode/ownerId, sem o id da linha).
  static Future<bool> deleteOwnLinkRequestByCode(CloudSession session, String campaignId, String shareCode) async {
    final decoded=await CloudService._rawRequest('DELETE', Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_character_link_requests?requester_id=eq.${Uri.encodeComponent(session.userId)}&campaign_id=eq.${Uri.encodeComponent(campaignId)}&share_code=eq.${Uri.encodeComponent(shareCode)}'), headers: {
      'Authorization': 'Bearer ${session.accessToken}', 'Prefer': 'return=representation',
    });
    return decoded is List && decoded.isNotEmpty;
  }

  /// O vínculo do Mestre ainda existe? Por id quando houver; senão pelo
  /// código (requester_id = usuário + campaign_id + share_code).
  static Future<bool> linkRequestExists(CloudSession session, {String requestId = '', required String campaignId, required String shareCode}) async {
    final filter=requestId.isNotEmpty
        ? 'id=eq.${Uri.encodeComponent(requestId)}'
        : 'requester_id=eq.${Uri.encodeComponent(session.userId)}&campaign_id=eq.${Uri.encodeComponent(campaignId)}&share_code=eq.${Uri.encodeComponent(shareCode)}';
    final decoded=await CloudService._rawRequest('GET',Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_character_link_requests?$filter&select=id&limit=1'),headers:{'Authorization':'Bearer ${session.accessToken}'});
    return decoded is List && decoded.isNotEmpty;
  }

  /// Vínculos do próprio jogador para um código (ficha apagada).
  static Future<bool> deleteLinkRequestsByShareCode(CloudSession session, String shareCode) async {
    final decoded=await CloudService._rawRequest('DELETE', Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_character_link_requests?character_owner_id=eq.${Uri.encodeComponent(session.userId)}&share_code=eq.${Uri.encodeComponent(shareCode)}'), headers: {
      'Authorization': 'Bearer ${session.accessToken}', 'Prefer': 'return=representation',
    });
    return decoded is List && decoded.isNotEmpty;
  }

  static Future<List<Map<String,dynamic>>> approvedLinksForCampaign(CloudSession session,String campaignId) async {
    final uri=Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_character_link_requests?requester_id=eq.${Uri.encodeComponent(session.userId)}&campaign_id=eq.${Uri.encodeComponent(campaignId)}&status=eq.approved&select=id,share_code,character_owner_id,campaign_id,status');
    final decoded=await CloudService._rawRequest('GET',uri,headers:{'Authorization':'Bearer ${session.accessToken}'});
    return (decoded as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  }

  static Future<List<Map<String,dynamic>>> approvedPlayerCampaigns(CloudSession session) async {
    final uri=Uri.parse('${CloudService.supabaseUrl}/rest/v1/rpg_character_link_requests?character_owner_id=eq.${Uri.encodeComponent(session.userId)}&status=eq.approved&share_code=not.is.null&select=campaign_id,share_code');
    final decoded=await CloudService._rawRequest('GET',uri,headers:{'Authorization':'Bearer ${session.accessToken}'});
    return (decoded as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  }
}
