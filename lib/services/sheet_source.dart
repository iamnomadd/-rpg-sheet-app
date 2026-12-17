import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../models/campaign.dart';
import '../models/character.dart';
import 'app_state.dart';

/// 2.15.0 — de onde a ficha aberta vem e para onde ela é salva.
///
/// A ficha (CharacterScreen, árvore, abas e painéis) lê e grava só por aqui:
/// - [PlayerSheetSource]: ficha do jogador, em `state.characters`
///   (`updateCharacter`, como sempre);
/// - [CampaignNpcSheetSource]: NPC/monstro de uma campanha, guardado em
///   `npcSheets[i]['sheet']` (um Character em JSON). Nunca entra em
///   `state.characters`.
abstract class SheetSource {
  const SheetSource();

  /// Ficha de NPC da campanha (esconde o personagem 2D, compartilhar,
  /// exportar e a sincronização própria da ficha).
  bool get isNpc;

  /// A ficha, ou null se não existir mais.
  Character? find(AppState state);

  /// Grava a ficha (já alterada no lugar).
  Future<void> save(AppState state, Character character);
}

class PlayerSheetSource extends SheetSource {
  final String characterId;
  const PlayerSheetSource(this.characterId);

  @override
  bool get isNpc => false;

  @override
  Character? find(AppState state) {
    for (final c in state.characters) {
      if (c.id == characterId) return c;
    }
    return null;
  }

  @override
  Future<void> save(AppState state, Character character) => state.updateCharacter(character);

  @override
  bool operator ==(Object other) => other is PlayerSheetSource && other.characterId == characterId;

  @override
  int get hashCode => characterId.hashCode;
}

/// Ficha já lida de cada `npc['sheet']` (o mesmo objeto enquanto o JSON
/// guardado não muda; a ficha muda no lugar como a do jogador).
final Expando<Character> _npcSheetCache = Expando<Character>('npc-sheet');

class CampaignNpcSheetSource extends SheetSource {
  final String campaignId;
  final String npcId;
  const CampaignNpcSheetSource({required this.campaignId, required this.npcId});

  @override
  bool get isNpc => true;

  Campaign? campaign(AppState state) {
    for (final c in state.campaigns) {
      if (c.id == campaignId) return c;
    }
    return null;
  }

  Map<String, dynamic>? _entry(Campaign campaign) {
    for (final npc in campaign.npcSheets) {
      if ('${npc['id']}' == npcId) return npc;
    }
    return null;
  }

  @override
  Character? find(AppState state) {
    final c = campaign(state);
    if (c == null) return null;
    final npc = _entry(c);
    final raw = npc?['sheet'];
    if (npc == null || raw is! Map) return null;
    final cached = _npcSheetCache[raw];
    if (cached != null) return cached;
    try {
      final sheet = Character.fromJson(Map<String, dynamic>.from(raw));
      _npcSheetCache[raw] = sheet;
      return sheet;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(AppState state, Character character) async {
    final c = campaign(state);
    if (c == null) return;
    final npc = _entry(c);
    if (npc == null) return;
    final json = character.toJson();
    _npcSheetCache[json] = character;
    npc['sheet'] = json;
    npc['name'] = character.name;
    await state.updateCampaign(c);
  }

  @override
  bool operator ==(Object other) => other is CampaignNpcSheetSource && other.campaignId == campaignId && other.npcId == npcId;

  @override
  int get hashCode => Object.hash(campaignId, npcId);
}

/// Disponibiliza a [SheetSource] da ficha aberta para os widgets dela.
class SheetSourceScope extends InheritedWidget {
  final SheetSource source;
  const SheetSourceScope({super.key, required this.source, required super.child});

  static SheetSource? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<SheetSourceScope>()?.source;

  /// A ficha aberta é de NPC?
  static bool isNpc(BuildContext context) => maybeOf(context)?.isNpc ?? false;

  @override
  bool updateShouldNotify(SheetSourceScope oldWidget) => oldWidget.source != source;
}

/// Grava a ficha pela fonte da tela (sem tela de ficha acima: a do jogador).
Future<void> saveSheet(BuildContext context, Character character) {
  final source = SheetSourceScope.maybeOf(context) ?? PlayerSheetSource(character.id);
  return source.save(context.read<AppState>(), character);
}
