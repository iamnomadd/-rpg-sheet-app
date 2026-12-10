// Ícones ilustrados dos atributos (1.3.82): o nome do atributo escolhe a
// arte de assets/icons/attributes/. Toda a lógica fica aqui; as telas só
// usam o AttributeArtIcon. A arte já tem cor própria (sem tint).
import 'package:flutter/material.dart';
import 'abyss_icon_cache.dart';

/// Pasta das 13 ilustrações de atributo (1.3.89: + Malícia, o camaleão).
const abyssAttributeArtFolder = 'assets/icons/attributes/';

/// Arquivo usado quando nenhuma regra casa.
const abyssAttributeGeneric = 'attr_generic';

/// Regras em ordem (a primeira que casar vence). Cada termo casa só com o
/// nome inteiro, com uma PALAVRA inteira do nome ou, se tiver espaço, com a
/// mesma sequência de palavras — nunca por pedaço de palavra ("Fortuna" não
/// é Força; "Conhecimento" não é Constituição). "Força de Vontade" vem antes
/// de Força para não cair nela.
const abyssAttributeRules = <(String, List<String>)>[
  ('attr_will', ['forca de vontade', 'von', 'vontade', 'will', 'willpower', 'determinacao', 'espirito']),
  // 1.3.88: 'tempera' (Têmpera) → touro.
  ('attr_strength', ['for', 'forca', 'str', 'strength', 'potencia', 'tempera']),
  ('attr_dexterity', ['destreza manual', 'des', 'dex', 'destreza', 'dexterity']),
  ('attr_agility', ['agi', 'agilidade', 'agility', 'reflexos']),
  ('attr_constitution', ['con', 'constituicao', 'constitution', 'resistencia', 'fortitude']),
  ('attr_vigor', ['vig', 'vigor']),
  // 1.3.88: 'engenho' e 'engenharia' → polvo.
  ('attr_intelligence', ['int', 'inteligencia', 'intelecto', 'intellect', 'intelligence', 'raciocinio', 'engenho', 'engenharia']),
  ('attr_wisdom', ['sab', 'sabedoria', 'wis', 'wisdom']),
  ('attr_charisma', ['car', 'cha', 'carisma', 'charisma']),
  ('attr_presence', ['pre', 'presenca', 'presence']),
  ('attr_perception', ['per', 'percepcao', 'perception', 'prontidao']),
  // 1.3.89: Malícia → camaleão.
  ('attr_malice', ['malicia']),
];

String _normalize(String value) {
  const accents = {'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'é': 'e', 'ê': 'e', 'è': 'e', 'ë': 'e', 'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n'};
  final lower = value.toLowerCase();
  final buffer = StringBuffer();
  for (final char in lower.split('')) {
    buffer.write(accents[char] ?? char);
  }
  return buffer.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// O nome casa com algum dos [terms] pela regra dos atributos: nome inteiro,
/// palavra inteira ou sequência de palavras (1.3.91: também usada pelas
/// descrições do Códice).
bool abyssAttributeMatchesAny(String attributeName, List<String> terms) {
  final normalized = _normalize(attributeName);
  final words = normalized.split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return false;
  return terms.any((term) => _matches(normalized, words, term));
}

bool _matches(String normalized, List<String> words, String term) {
  if (normalized == term) return true;
  final termWords = term.split(' ');
  for (var i = 0; i + termWords.length <= words.length; i++) {
    var all = true;
    for (var j = 0; j < termWords.length; j++) {
      if (words[i + j] != termWords[j]) {
        all = false;
        break;
      }
    }
    if (all) return true;
  }
  return false;
}

/// Tipo do atributo pelo nome (ex.: 'attr_strength'); `attr_generic` se
/// nenhuma regra casar.
String abyssAttributeKind(String attributeName) {
  final normalized = _normalize(attributeName);
  final words = normalized.split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return abyssAttributeGeneric;
  bool matches(String term) {
    if (normalized == term) return true;
    final termWords = term.split(' ');
    for (var i = 0; i + termWords.length <= words.length; i++) {
      var all = true;
      for (var j = 0; j < termWords.length; j++) {
        if (words[i + j] != termWords[j]) {
          all = false;
          break;
        }
      }
      if (all) return true;
    }
    return false;
  }

  for (final (file, terms) in abyssAttributeRules) {
    if (terms.any(matches)) return file;
  }
  return abyssAttributeGeneric;
}

/// Caminho da ilustração do atributo pelo nome (genérica se não casar).
String abyssAttributeArt(String attributeName) => '$abyssAttributeArtFolder${abyssAttributeKind(attributeName)}.webp';

/// Ícone ilustrado do atributo, sem tint. Se a imagem falhar, fica um espaço
/// vazio do mesmo tamanho (sem ícone e sem mudar a altura do card).
class AttributeArtIcon extends StatelessWidget {
  final String name;
  final double size;

  const AttributeArtIcon(this.name, {super.key, this.size = 32});

  @override
  Widget build(BuildContext context) => Image.asset(
        abyssAttributeArt(name),
        key: ValueKey('attribute-art-$name'),
        width: size,
        height: size,
        // 2.9.0: decodificado no tamanho exibido.
        cacheWidth: abyssIconCacheSizeOf(context, size),
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => SizedBox.square(dimension: size),
      );
}
