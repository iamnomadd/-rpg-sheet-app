import 'character.dart';

class Campaign {
  final String id;
  String name;
  String description;
  List<String> characterIds;
  List<String> hiddenCharacterIds;
  List<Map<String, dynamic>> npcSheets;
  List<String> locations;
  String notes;
  String masterNotes;
  int sessionRound;
  List<Map<String, dynamic>> initiative;
  List<String> conditions;
  String masterScene;
  List<String> masterObjectives;
  List<String> sessionLog;
  List<Map<String, dynamic>> linkedCharacters;
  bool combatActive;
  int currentTurnIndex;

  /// 2.15.0 (teste das condições com duração): estado das condições antes de
  /// cada avanço de rodada, para "Voltar rodada" restaurar. Só os mais
  /// recentes ficam (condition_rounds.dart).
  List<Map<String, dynamic>> roundHistory;

  /// Última alteração feita pelo usuário (ISO 8601 UTC), usada para juntar a
  /// sincronização por item. Dados antigos: null.
  String? updatedAt;

  /// Limite do registro de sessão: ao entrar um registro novo, ficam só os
  /// [sessionLogLimit] mais recentes.
  static const sessionLogLimit = 300;

  Campaign({
    required this.id,
    required this.name,
    this.description = '',
    List<String>? characterIds,
    List<String>? hiddenCharacterIds,
    List<Map<String, dynamic>>? npcSheets,
    List<String>? locations,
    this.notes = '',
    this.masterNotes = '',
    this.sessionRound = 1,
    List<Map<String, dynamic>>? initiative,
    List<String>? conditions,
    this.masterScene = '',
    List<String>? masterObjectives,
    List<String>? sessionLog,
    List<Map<String, dynamic>>? linkedCharacters,
    this.combatActive = false,
    this.currentTurnIndex = 0,
    List<Map<String, dynamic>>? roundHistory,
    this.updatedAt,
  })  : characterIds = characterIds ?? [],
        hiddenCharacterIds = hiddenCharacterIds ?? [],
        npcSheets = npcSheets ?? [],
        locations = locations ?? [],
        initiative = initiative ?? [],
        conditions = conditions ?? [],
        masterObjectives = masterObjectives ?? [],
        sessionLog = sessionLog ?? [],
        linkedCharacters = linkedCharacters ?? [],
        roundHistory = roundHistory ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'characterIds': characterIds,
        'hiddenCharacterIds': hiddenCharacterIds,
        'npcSheets': npcSheets,
        'locations': locations,
        'notes': notes,
        'masterNotes': masterNotes,
        'sessionRound': sessionRound,
        'initiative': initiative,
        'conditions': conditions,
        'masterScene': masterScene,
        'masterObjectives': masterObjectives,
        'sessionLog': sessionLog,
        'linkedCharacters': linkedCharacters,
        'combatActive': combatActive,
        'currentTurnIndex': currentTurnIndex,
        if (roundHistory.isNotEmpty) 'roundHistory': roundHistory,
        if (updatedAt != null) 'updatedAt': updatedAt,
      };

  /// Acrescenta um registro ao histórico da sessão e mantém só os
  /// [sessionLogLimit] mais recentes (os antigos só saem quando um novo entra).
  void addSessionLog(String entry) {
    sessionLog.add(entry);
    if (sessionLog.length > sessionLogLimit) {
      sessionLog.removeRange(0, sessionLog.length - sessionLogLimit);
    }
  }

  factory Campaign.fromJson(Map<String, dynamic> json) => migrateLegacyCampaign(json, Campaign._fromJson(json));

  factory Campaign._fromJson(Map<String, dynamic> json) => Campaign(
        id: json['id'] ?? '',
        name: json['name'] ?? 'Campanha',
        description: json['description'] ?? '',
        characterIds: List<String>.from(json['characterIds'] ?? []),
        hiddenCharacterIds: List<String>.from(json['hiddenCharacterIds'] ?? []),
        npcSheets: (json['npcSheets'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(),
        locations: List<String>.from(json['locations'] ?? []),
        notes: json['notes'] ?? '',
        masterNotes: json['masterNotes'] ?? '',
        sessionRound: json['sessionRound'] ?? 1,
        initiative: (json['initiative'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e))
            .toList(),
        conditions: List<String>.from(json['conditions'] ?? []),
        masterScene: json['masterScene'] ?? '',
        masterObjectives: List<String>.from(json['masterObjectives'] ?? []),
        sessionLog: List<String>.from(json['sessionLog'] ?? []),
        linkedCharacters: (json['linkedCharacters'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(),
        combatActive: json['combatActive'] == true,
        currentTurnIndex: json['currentTurnIndex'] is int ? json['currentTurnIndex'] : 0,
        roundHistory: (json['roundHistory'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(),
        updatedAt: json['updatedAt']?.toString(),
      );
}


/// Título que separa, nas notas privadas do Mestre, o texto migrado das antigas
/// "Notas rápidas da sessão" (2.15.0).
const legacySessionNotesHeader = 'Notas rápidas da sessão (antigas):';

/// Id da ficha criada para o NPC antigo de índice [index] (2.15.0). É sempre o
/// mesmo para a mesma campanha, para dois aparelhos migrarem igual.
String legacyNpcId(String campaignId, int index) => 'legacy-npc-$campaignId-$index';

/// 2.15.0 — migra o formato antigo da campanha ao carregar (idempotente):
/// - `npcs` (List<String>, só o nome): cada nome vira um NPC em `npcSheets`
///   com `Character(name, player: 'Mestre')`; a lista antiga deixa de existir
///   e as entradas da iniciativa `legacyNpc:i` passam a apontar para o NPC novo;
/// - `sessionNotes` ("Notas rápidas da sessão"): o texto vai para o fim das
///   notas privadas do Mestre (aba Notas), com um título.
Campaign migrateLegacyCampaign(Map<String, dynamic> json, Campaign campaign) {
  final legacy = json['npcs'];
  if (legacy is List) {
    for (var i = 0; i < legacy.length; i++) {
      final name = '${legacy[i] ?? ''}'.trim();
      if (name.isEmpty) continue;
      final id = legacyNpcId(campaign.id, i);
      if (!campaign.npcSheets.any((npc) => '${npc['id']}' == id)) {
        campaign.npcSheets.add({
          'id': id,
          'name': name,
          'kind': 'NPC',
          'source': 'legacy',
          'sheet': Character(id: id, name: name, player: 'Mestre').toJson(),
        });
      }
      for (final entry in campaign.initiative) {
        if ('${entry['id']}' == 'legacyNpc:$i') entry['id'] = 'npc:$id';
      }
    }
  }
  final sessionNotes = '${json['sessionNotes'] ?? ''}';
  if (sessionNotes.trim().isNotEmpty) {
    final block = '$legacySessionNotesHeader\n$sessionNotes';
    // 2.16.0: um aparelho na versão antiga pode salvar de novo o mesmo
    // sessionNotes; se o bloco já está nas notas, não duplica.
    if (!campaign.masterNotes.contains(block)) {
      campaign.masterNotes = campaign.masterNotes.trim().isEmpty ? block : '${campaign.masterNotes}\n\n$block';
    }
  }
  return campaign;
}
