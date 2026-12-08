// Regras puras do personagem 2D: pose por vida e sprite por tema.

import 'dart:ui' show FilterQuality;

/// Pose do personagem: 'incapacitated', 'critical', 'agony' ou 'normal'.
String characterPoseFor({required int life, required int lifeMax, required bool hasNegativeStatus}) {
  final lifeRatio = lifeMax > 0 ? (life / lifeMax).clamp(0.0, 1.0) : 1.0;
  if (life <= 0) return 'incapacitated';
  if (lifeRatio <= .30) return 'critical';
  if (lifeRatio <= .40) return 'agony';
  if (hasNegativeStatus) return 'agony';
  return 'normal';
}

const _defaultCharacterSprites = <String, String>{
  'incapacitated': 'assets/character2d/incapacitated.png',
  'critical': 'assets/character2d/critical.png',
  'agony': 'assets/character2d/agony.png',
  'normal': 'assets/character2d/normal.png',
};

/// Sprites próprios por tema (4 poses cada). Temas fora deste mapa usam
/// [_defaultCharacterSprites].
const _themeCharacterSprites = <String, Map<String, String>>{
  'vampire': {
    'incapacitated': 'assets/character2d/vampiric_incapacitated.png',
    'critical': 'assets/character2d/vampiric_critical.png',
    'agony': 'assets/character2d/vampiric_agony.png',
    'normal': 'assets/character2d/vampiric_normal.png',
  },
  'cyberpunk': {
    'incapacitated': 'assets/character2d/cyberpunk_incapacitated.png',
    'critical': 'assets/character2d/cyberpunk_critical.png',
    'agony': 'assets/character2d/cyberpunk_agony.png',
    'normal': 'assets/character2d/cyberpunk_normal.png',
  },
  // 2.2.0: Pirata = pirata esqueleto, em arte pintada. Os pirate_*.webp
  // antigos ficam no repositório, sem uso.
  'parchment': {
    'incapacitated': 'assets/character2d/pirate_skeleton_incapacitated.png',
    'critical': 'assets/character2d/pirate_skeleton_critical.png',
    'agony': 'assets/character2d/pirate_skeleton_agony.png',
    'normal': 'assets/character2d/pirate_skeleton_normal.png',
  },
  // 2.1.0: Arcano (mago), em arte pintada (ver [characterArtStyleFor]).
  'arcane': {
    'incapacitated': 'assets/character2d/arcane_incapacitated.png',
    'critical': 'assets/character2d/arcane_critical.png',
    'agony': 'assets/character2d/arcane_agony.png',
    'normal': 'assets/character2d/arcane_normal.png',
  },
};

/// 2.1.0: estilo da arte do personagem 2D do tema.
/// - [pixel]: pixel art (sem suavização; crítico só em pixels inteiros).
/// - [painted]: arte pintada (suavizada; crítico com respiração leve).
enum CharacterArtStyle { pixel, painted }

/// Estilo por tema. Temas fora deste mapa usam [CharacterArtStyle.pixel].
/// Para trocar o estilo de um tema, mude este mapa junto com os sprites novos
/// (a renderização segue o estilo sozinha).
const _themeCharacterArtStyles = <String, CharacterArtStyle>{
  'arcane': CharacterArtStyle.painted,
  'parchment': CharacterArtStyle.painted,
};

/// Estilo da arte do personagem 2D no tema [themeId] (padrão: pixel).
CharacterArtStyle characterArtStyleFor(String themeId) => _themeCharacterArtStyles[themeId] ?? CharacterArtStyle.pixel;

/// 2.2.0: área do personagem no card (todos os temas e as imagens próprias):
/// 260 de largura (limitada pela largura do card) por 212 de altura, com o
/// desenho em contain e alinhado embaixo (pés na mesma linha).
const characterSpriteAreaWidth = 260.0;
const characterSpriteAreaHeight = 212.0;

/// Se o tema tem sprites próprios.
bool characterUsesSpecialSprite(String themeId) => _themeCharacterSprites.containsKey(themeId);

/// Caminho do sprite do personagem para o tema e a pose.
String characterSpritePath({required String themeId, required String pose}) {
  final sprites = _themeCharacterSprites[themeId] ?? _defaultCharacterSprites;
  return sprites[pose] ?? sprites['normal']!;
}

/// 2.1.0: qualidade do filtro do sprite do tema: pixel = none (pixels
/// nítidos); pintada = medium (suavizada).
FilterQuality characterSpriteFilterQuality(CharacterArtStyle style) => style == CharacterArtStyle.painted ? FilterQuality.medium : FilterQuality.none;

/// 2.1.0: anti-aliasing do sprite do tema: só na arte pintada.
bool characterSpriteAntiAlias(CharacterArtStyle style) => style == CharacterArtStyle.painted;
