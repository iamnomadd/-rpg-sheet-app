import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'action_art.dart';

// 2.14.0 — silhuetas da árvore de habilidades (assets/skill_silhouettes/).
// A escolha é a do ActionArt ([ActionArtResolver.resolveFile]): o arquivo da
// silhueta tem o mesmo nome da arte escolhida.

const skillSilhouetteFolder = 'assets/skill_silhouettes/';

/// Os 51 arquivos (sem a pasta e sem '.png').
const skillSilhouetteFiles = <String>{
  'ability_passive', 'ability_technique', 'res_fury', 'skill_aim', 'skill_animal_handling', 'skill_athletics',
  'skill_deception', 'skill_diplomacy', 'skill_intimidation', 'skill_investigation', 'skill_medicine', 'skill_mysticism',
  'skill_reflexes', 'skill_religion', 'skill_stealth', 'skill_war', 'skill_will', 'spell_arcane',
  'spell_bind', 'spell_blessing', 'spell_blood', 'spell_cloud', 'spell_curse', 'spell_death',
  'spell_dispel', 'spell_earth', 'spell_enchanted_weapon', 'spell_fear', 'spell_fire', 'spell_flight',
  'spell_gravity', 'spell_heal', 'spell_ice', 'spell_invisibility', 'spell_light', 'spell_lightning',
  'spell_magic_generic', 'spell_mind', 'spell_nature', 'spell_poison', 'spell_portal', 'spell_shadow',
  'spell_shield', 'spell_sleep', 'spell_sound', 'spell_summon', 'spell_time', 'spell_transform',
  'spell_vision', 'spell_water', 'spell_wind',
};

/// Reserva quando a arte escolhida não tem silhueta.
const skillSilhouetteFallback = 'ability_technique';

/// Nome do arquivo da arte → caminho da silhueta ('skills/skill_aim' →
/// assets/skill_silhouettes/skill_aim.png).
String skillSilhouetteForArt(String? artFile) {
  final base = (artFile ?? skillSilhouetteFallback).split('/').last;
  return '$skillSilhouetteFolder${skillSilhouetteFiles.contains(base) ? base : skillSilhouetteFallback}.png';
}

/// Silhueta do nó: nome do nó, categoria da habilidade ligada e descrição
/// (a do nó ou, sem ela, a da habilidade), pelo detector único.
String skillSilhouettePath(Map<String, dynamic> node) {
  final ability = node['ability'];
  final category = ability is Map ? '${ability['category'] ?? ''}' : '';
  final own = '${node['description'] ?? ''}'.trim();
  final description = own.isNotEmpty || ability is! Map ? own : '${ability['description'] ?? ''}';
  return skillSilhouetteForArt(ActionArtResolver.resolveFile(
    kind: ActionArtKind.ability,
    name: '${node['name'] ?? ''}',
    description: description,
    category: category,
  ));
}

/// A silhueta (branca com alfa) pintada em [color] (srcIn: a transparência
/// fica), no tamanho [size].
class SkillSilhouette extends StatelessWidget {
  final String path;
  final double size;
  final Color color;

  const SkillSilhouette({super.key, required this.path, required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    return Image.asset(
      path,
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      cacheWidth: math.min(256, (size * ratio).ceil()),
      excludeFromSemantics: true,
    );
  }
}
