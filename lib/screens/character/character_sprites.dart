// Regras puras do personagem 2D: pose por vida e sprite por tema.

import 'dart:ui' show FilterQuality;

/// 2.3.0: pose por vida em terços (conta inteira, sem arredondamento):
/// - 'critical': vida em 1/3 do máximo ou menos (perdeu 2/3 ou mais);
/// - 'agony' ("ferido"): vida em 2/3 do máximo ou menos (perdeu 1/3 ou mais).
/// Com [lifeMax] <= 0, conta como vida cheia.
String characterLifePose({required int life, required int lifeMax}) {
  if (life <= 0) return 'incapacitated';
  if (lifeMax <= 0) return 'normal';
  if (life * 3 <= lifeMax) return 'critical';
  if (life * 3 <= lifeMax * 2) return 'agony';
  return 'normal';
}

/// Pose do personagem: 'incapacitated', 'critical', 'agony' ou 'normal'.
/// A vida decide primeiro ([characterLifePose]); condição negativa usa
/// 'agony' quando a vida não pede outra pose.
String characterPoseFor({required int life, required int lifeMax, required bool hasNegativeStatus}) {
  final pose = characterLifePose(life: life, lifeMax: lifeMax);
  if (pose == 'normal' && hasNegativeStatus) return 'agony';
  return pose;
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
  // 2.3.0: personagens pintados novos. Os sprites antigos (vampiric_*.png,
  // cyberpunk_*.png, pirate_skeleton_*.png e pirate_*.webp) ficam no
  // repositório, fora do pacote do app (2.7.0: o pubspec lista um a um só os
  // sprites em uso).
  'medieval': {
    'incapacitated': 'assets/character2d/knight_incapacitated.png',
    'critical': 'assets/character2d/knight_critical.png',
    'agony': 'assets/character2d/knight_agony.png',
    'normal': 'assets/character2d/knight_normal.png',
  },
  'vampire': {
    'incapacitated': 'assets/character2d/vampire_painted_incapacitated.png',
    'critical': 'assets/character2d/vampire_painted_critical.png',
    'agony': 'assets/character2d/vampire_painted_agony.png',
    'normal': 'assets/character2d/vampire_painted_normal.png',
  },
  'cyberpunk': {
    'incapacitated': 'assets/character2d/cyber_merc_incapacitated.png',
    'critical': 'assets/character2d/cyber_merc_critical.png',
    'agony': 'assets/character2d/cyber_merc_agony.png',
    'normal': 'assets/character2d/cyber_merc_normal.png',
  },
  'parchment': {
    'incapacitated': 'assets/character2d/pirate_captain_incapacitated.png',
    'critical': 'assets/character2d/pirate_captain_critical.png',
    'agony': 'assets/character2d/pirate_captain_agony.png',
    'normal': 'assets/character2d/pirate_captain_normal.png',
  },
  'infernal': {
    'incapacitated': 'assets/character2d/infernal_demon_incapacitated.png',
    'critical': 'assets/character2d/infernal_demon_critical.png',
    'agony': 'assets/character2d/infernal_demon_agony.png',
    'normal': 'assets/character2d/infernal_demon_normal.png',
  },
  // 2.8.0: Lobo Prata (lobisomem), em arte pintada.
  'ocean': {
    'incapacitated': 'assets/character2d/werewolf_silver_incapacitated.png',
    'critical': 'assets/character2d/werewolf_silver_critical.png',
    'agony': 'assets/character2d/werewolf_silver_agony.png',
    'normal': 'assets/character2d/werewolf_silver_normal.png',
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
  'medieval': CharacterArtStyle.painted,
  'vampire': CharacterArtStyle.painted,
  'cyberpunk': CharacterArtStyle.painted,
  'infernal': CharacterArtStyle.painted,
  'ocean': CharacterArtStyle.painted,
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

/// 2.7.0 — altura de decodificação do sprite: na arte pintada (PNGs de ~640
/// px exibidos em até [characterSpriteAreaHeight]), a altura da área × a
/// densidade da tela; na pixel art, null (a imagem inteira, sem reamostrar).
int? characterSpriteCacheHeight(CharacterArtStyle style, double devicePixelRatio) =>
    style == CharacterArtStyle.painted ? (characterSpriteAreaHeight * devicePixelRatio).ceil() : null;
