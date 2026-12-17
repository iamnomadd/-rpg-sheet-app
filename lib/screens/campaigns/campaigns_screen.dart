import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import '../../widgets/abyss_dropdown.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../app/abyss_art_icon.dart';
import '../../app/abyss_resource_art.dart';
import '../../app/abyss_skill_art.dart';
import '../../app/abyss_tab_art.dart';
import '../../app/abyss_theme.dart';
import '../../app/wide_layout.dart';
import '../../widgets/grid_rows.dart';
import '../../app/condition_presets.dart';
import '../../models/campaign.dart';
import '../../models/character.dart';
import '../../services/app_state.dart';
import '../../services/app_state_select.dart';
import '../../services/cloud_service.dart';
import '../../models/rpg_system.dart';
import '../character/character_screen.dart';
import '../character/character_share_image.dart' show shareCardSubtitle, shareCardAbilities, ShareAbilityKind;
import 'condition_rounds.dart';
import 'initiative_tools.dart';
import '../character/resource_quick_adjust.dart';
import '../../widgets/confirm_delete_dialog.dart';
import '../../widgets/card_spacing.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/danger_button.dart';
import '../../widgets/count_badge.dart';
import '../../widgets/wide_button.dart';
import '../../widgets/short_buttons.dart';
import '../../widgets/keyboard_form.dart';
import '../../widgets/lazy_list.dart';
import '../../widgets/surge_dialog.dart';
import '../../widgets/filter_swap.dart';

part 'master_screen.dart';
part 'master_layout.dart';
part 'master_summary.dart';
part 'master_players.dart';
part 'master_npcs.dart';
part 'master_session.dart';
part 'master_player_hud.dart';
part 'master_player_summary.dart';
part 'master_combat.dart';
part 'master_conditions.dart';

/// Tamanho da arte nos estados vazios do Mestre (1.3.88).
const _emptyStateArtSize = 56.0;

/// Ícone do tipo do NPC no selo da arte (1.3.88); null = sem selo (NPC comum).
IconData? _npcKindBadgeIcon(String kind) => switch (kind) {
      'Monstro' => Icons.bug_report_outlined,
      'Chefe' => Icons.workspace_premium_outlined,
      'Aliado' => Icons.shield_outlined,
      _ => null,
    };

/// Arte do NPC (master_npcs) com um selo pequeno do tipo no canto inferior
/// direito: círculo de ~14 px na cor do card, com borda e o ícone do tipo.
Widget _npcArt(BuildContext context, String kind) {
  final icon = _npcKindBadgeIcon(kind);
  final art = AbyssArtIcon(abyssMasterArt('master_npcs'));
  if (icon == null) return art;
  final theme = Theme.of(context);
  return SizedBox.square(
    dimension: abyssArtListSize,
    child: Stack(clipBehavior: Clip.none, children: [
      art,
      Positioned(
        right: -2,
        bottom: -2,
        child: Container(
          key: ValueKey('npc-kind-badge-$kind'),
          width: 14,
          height: 14,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.cardTheme.color ?? theme.colorScheme.surface,
            border: Border.all(color: theme.colorScheme.outline),
          ),
          child: Icon(icon, size: 9),
        ),
      ),
    ]),
  );
}

/// Arte da sessão: ativa opaca, pausada com opacidade .5 (1.3.88).
/// 2.7.0: a transparência vai na própria imagem (sem camada de Opacity).
Widget _sessionArt(bool active, {double size = abyssArtListSize}) => KeyedSubtree(
      key: ValueKey('session-art-${active ? 'ativo' : 'pausado'}'),
      child: AbyssArtIcon(abyssMasterArt('master_session'), size: size, opacity: active ? 1 : .5),
    );

/// Vínculo remoto (com shareCode) do jogador com esse id, se houver.
Map<String, dynamic>? _remoteLink(Campaign campaign, String id) {
  for (final link in campaign.linkedCharacters) {
    final snapshot = link['snapshot'];
    if (snapshot is Map &&
        '${snapshot['id']}' == id &&
        '${link['shareCode'] ?? ''}'.isNotEmpty) {
      return link;
    }
  }
  return null;
}

/// Condições exibidas para o participante. A ficha do jogador é a fonte da
/// verdade: local mostra só character.conditions; remoto mostra o snapshot
/// com as pendências do mestre (entry['conditions'] = adições,
/// entry['conditionsRemoved'] = remoções). NPC/avulso ou jogador sem ficha:
/// entry['conditions'] como lista definitiva.
List<String> _participantConditions(
    AppState state, Campaign campaign, Map<String, dynamic> entry) {
  if (entry['type'] != 'player') return initiativeConditions(entry);
  final id = '${entry['id'] ?? ''}';
  final local = state.characters.where((c) => c.id == id);
  if (local.isNotEmpty) return conditionsFromRaw(local.first.conditions);
  final link = _remoteLink(campaign, id);
  if (link == null) return initiativeConditions(entry);
  return playerDisplayConditions(
    conditionsFromRaw((link['snapshot'] as Map)['conditions']),
    initiativeConditions(entry),
    conditionsFromRaw(entry['conditionsRemoved']),
  );
}

/// Publica o estado de combate da campanha (rodada, turno e iniciativa).
Future<void> _syncCombatState(Campaign campaign) async {
  try {
    final session = await CloudService.ensureSession();
    await CloudService.publishSessionState(session, campaign.id, {
      'round': campaign.sessionRound,
      'active': campaign.combatActive,
      'current_index': campaign.currentTurnIndex,
      'initiative': campaign.initiative,
    });
  } catch (_) {}
}
