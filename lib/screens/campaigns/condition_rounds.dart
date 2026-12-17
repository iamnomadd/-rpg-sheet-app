import '../../models/campaign.dart';
import '../../models/character.dart';
import 'initiative_tools.dart';

// 2.15.0 — condições com duração em rodadas (é um teste; pode sair depois).
//
// A duração fica no item da iniciativa, em `conditionRounds` ({condição:
// rodadas restantes}). Condição sem entrada no mapa (inclusive as antigas,
// salvas sem duração) não tem prazo. Avançar a rodada diminui 1; ao chegar a
// 0 a condição sai. Antes de cada avanço, o estado das condições vai para
// `Campaign.roundHistory`; voltar a rodada restaura esse estado.

const conditionRoundsKey = 'conditionRounds';

/// Quantos avanços de rodada ficam guardados para "Voltar rodada".
const roundHistoryLimit = 30;

/// Rodadas restantes por condição (só valores > 0).
Map<String, int> conditionRoundsOf(Map<String, dynamic> entry) {
  final raw = entry[conditionRoundsKey];
  if (raw is! Map) return {};
  return {
    for (final e in raw.entries)
      if (e.value is num && (e.value as num).toInt() > 0) '${e.key}': (e.value as num).toInt(),
  };
}

/// Rodadas restantes de [condition] no participante (null = sem prazo).
int? conditionRoundsLeft(Map<String, dynamic> entry, String condition) {
  for (final e in conditionRoundsOf(entry).entries) {
    if (sameCondition(e.key, condition)) return e.value;
  }
  return null;
}

/// Define (ou tira, com null/0) a duração de [condition] no participante.
void setConditionRounds(Map<String, dynamic> entry, String condition, int? rounds) {
  final map = conditionRoundsOf(entry)..removeWhere((key, _) => sameCondition(key, condition));
  if (rounds != null && rounds > 0) map[condition] = rounds;
  if (map.isEmpty) {
    entry.remove(conditionRoundsKey);
  } else {
    entry[conditionRoundsKey] = map;
  }
}

/// Rótulo da condição: "Atordoado · 2" com prazo, só o nome sem prazo.
String conditionLabel(String condition, int? rounds) => rounds == null ? condition : '$condition · $rounds';

/// Uma condição que terminou ao avançar a rodada.
typedef ExpiredCondition = ({String name, String condition});

/// Ficha local do jogador desse participante (null para NPC, avulso e remoto).
Character? _localPlayer(Map<String, dynamic> entry, Map<String, Character> localPlayers) =>
    entry['type'] == 'player' ? localPlayers['${entry['id'] ?? ''}'] : null;

Map<String, dynamic> _copy(Map<String, dynamic> map) => {
      for (final e in map.entries) e.key: e.value is List ? List<dynamic>.from(e.value as List) : e.value is Map ? Map<String, dynamic>.from(e.value as Map) : e.value,
    };

/// Tira [condition] do participante: ficha local do jogador ou a lista do
/// item da iniciativa (NPC, avulso e as adições do Mestre ao jogador remoto).
void dropParticipantCondition(Map<String, dynamic> entry, String condition, {Character? localPlayer}) {
  if (localPlayer != null) {
    localPlayer.conditions = patchedConditions(localPlayer.conditions, remove: condition);
  } else if (entry.containsKey('conditions')) {
    entry['conditions'] = patchedConditions(initiativeConditions(entry), remove: condition);
  }
  setConditionRounds(entry, condition, null);
}

/// Avança uma rodada: guarda o estado das condições, soma 1 à rodada e
/// diminui as durações; as que chegam a 0 saem do participante. Devolve as
/// que terminaram (na ordem da iniciativa). [localPlayers] = fichas locais
/// dos jogadores por id (as condições delas mudam no lugar).
List<ExpiredCondition> advanceCampaignRound(Campaign campaign, {Map<String, Character> localPlayers = const {}}) {
  campaign.roundHistory.add({
    'round': campaign.sessionRound,
    'entries': {
      for (final entry in campaign.initiative)
        '${entry['id']}': _copy({
          for (final key in const ['conditions', 'conditionsRemoved', conditionRoundsKey])
            if (entry.containsKey(key)) key: entry[key],
        }),
    },
    'players': {
      for (final entry in campaign.initiative)
        if (_localPlayer(entry, localPlayers) case final player?) player.id: List<String>.from(player.conditions),
    },
  });
  if (campaign.roundHistory.length > roundHistoryLimit) {
    campaign.roundHistory.removeRange(0, campaign.roundHistory.length - roundHistoryLimit);
  }
  campaign.sessionRound += 1;
  final expired = <ExpiredCondition>[];
  for (final entry in campaign.initiative) {
    final rounds = conditionRoundsOf(entry);
    if (rounds.isEmpty) continue;
    final next = <String, int>{};
    for (final e in rounds.entries) {
      if (e.value - 1 > 0) {
        next[e.key] = e.value - 1;
      } else {
        expired.add((name: '${entry['name'] ?? 'Participante'}', condition: e.key));
        dropParticipantCondition(entry, e.key, localPlayer: _localPlayer(entry, localPlayers));
      }
    }
    if (next.isEmpty) {
      entry.remove(conditionRoundsKey);
    } else {
      entry[conditionRoundsKey] = next;
    }
  }
  return expired;
}

/// Volta uma rodada. Com o estado guardado do avanço, as condições (e as
/// durações) voltam como estavam, inclusive as que tinham terminado; sem ele,
/// só a rodada muda. Devolve true se restaurou as condições.
bool rewindCampaignRound(Campaign campaign, {Map<String, Character> localPlayers = const {}}) {
  if (campaign.sessionRound <= 1) return false;
  final target = campaign.sessionRound - 1;
  campaign.sessionRound = target;
  final index = campaign.roundHistory.lastIndexWhere((s) => s['round'] == target);
  if (index < 0) return false;
  final snapshot = campaign.roundHistory[index];
  campaign.roundHistory.removeRange(index, campaign.roundHistory.length);
  final entries = snapshot['entries'] is Map ? snapshot['entries'] as Map : const {};
  for (final entry in campaign.initiative) {
    final saved = entries['${entry['id']}'];
    if (saved is! Map) continue;
    for (final key in const ['conditions', 'conditionsRemoved', conditionRoundsKey]) {
      if (saved.containsKey(key)) {
        final value = saved[key];
        entry[key] = value is List ? List<dynamic>.from(value) : value is Map ? Map<String, dynamic>.from(value) : value;
      } else {
        entry.remove(key);
      }
    }
  }
  final players = snapshot['players'] is Map ? snapshot['players'] as Map : const {};
  for (final e in players.entries) {
    final player = localPlayers['${e.key}'];
    if (player != null) player.conditions = conditionsFromRaw(e.value);
  }
  return true;
}
