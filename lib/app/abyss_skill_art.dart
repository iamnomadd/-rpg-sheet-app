// Ícones ilustrados das perícias (1.3.83): o nome da perícia escolhe a arte
// de assets/icons/skills/. Mesmo padrão de abyss_attribute_art.dart: toda a
// lógica fica aqui; as telas só usam o SkillArtIcon. A arte já tem cor
// própria (sem tint).
import 'package:flutter/material.dart';
import 'abyss_icon_cache.dart';

/// Pasta das 34 ilustrações de perícia.
const abyssSkillArtFolder = 'assets/icons/skills/';

/// Arquivo usado quando nenhuma regra casa.
const abyssSkillGeneric = 'skill_generic';

/// Regras em ordem (a primeira que casar vence); os termos compostos vêm
/// antes dos simples. Cada termo casa só com o nome inteiro, com uma PALAVRA
/// inteira do nome ou, se tiver espaço, com a mesma sequência de palavras —
/// nunca por pedaço de palavra ("Curandeirismo" não é Cura; "Artesanato" não
/// é Arte; "Lutador" não é Luta).
const abyssSkillRules = <(String, List<String>)>[
  ('skill_animal_handling', ['lidar com animais', 'adestramento', 'adestrar', 'animal handling']),
  ('skill_acrobatics', ['acrobacia', 'acrobacias', 'acrobatics']),
  ('skill_mysticism', ['misticismo', 'arcanismo', 'ocultismo', 'arcana', 'occultism']),
  ('skill_athletics', ['atletismo', 'athletics']),
  ('skill_performance', ['atuacao', 'artes', 'arte', 'performance']),
  ('skill_deception', ['enganacao', 'blefe', 'deception']),
  ('skill_stealth', ['furtividade', 'stealth']),
  ('skill_knowledge', ['conhecimento', 'historia', 'history']),
  ('skill_intimidation', ['intimidacao', 'intimidation']),
  ('skill_insight', ['sentir motivacao', 'intuicao', 'insight']),
  ('skill_investigation', ['investigacao', 'investigation']),
  ('skill_medicine', ['primeiros socorros', 'medicina', 'cura', 'medicine']),
  ('skill_nature', ['natureza', 'nature']),
  ('skill_perception', ['percepcao', 'perception']),
  ('skill_diplomacy', ['diplomacia', 'persuasao', 'persuasion']),
  ('skill_thievery', ['sleight of hand', 'ladinagem', 'prestidigitacao', 'crime']),
  ('skill_religion', ['religiao', 'religion']),
  ('skill_survival', ['sobrevivencia', 'survival']),
  ('skill_riding', ['cavalgar', 'montaria']),
  ('skill_fortitude', ['fortitude']),
  ('skill_war', ['guerra', 'tatica']),
  ('skill_initiative', ['iniciativa', 'initiative']),
  ('skill_gambling', ['jogos de azar', 'jogatina']),
  ('skill_fight', ['luta', 'briga']),
  ('skill_nobility', ['nobreza', 'etiqueta']),
  ('skill_craft', ['oficio', 'profissao']),
  ('skill_piloting', ['pilotagem', 'conducao']),
  ('skill_aim', ['pontaria']),
  ('skill_reflexes', ['reflexos']),
  ('skill_will', ['vontade']),
  ('skill_current_events', ['atualidades']),
  ('skill_science', ['ciencias', 'ciencia']),
  ('skill_technology', ['tecnologia']),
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

/// Tipo da perícia pelo nome (ex.: 'skill_stealth'); `skill_generic` se
/// nenhuma regra casar.
String abyssSkillKind(String skillName) {
  final normalized = _normalize(skillName);
  final words = normalized.split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return abyssSkillGeneric;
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

  for (final (file, terms) in abyssSkillRules) {
    if (terms.any(matches)) return file;
  }
  return abyssSkillGeneric;
}

/// Caminho da ilustração da perícia pelo nome (genérica se não casar).
String abyssSkillArt(String skillName) => '$abyssSkillArtFolder${abyssSkillKind(skillName)}.webp';

/// Ícone ilustrado da perícia, sem tint. Se a imagem falhar, fica um espaço
/// vazio do mesmo tamanho.
class SkillArtIcon extends StatelessWidget {
  final String name;
  final double size;

  const SkillArtIcon(this.name, {super.key, this.size = 32});

  @override
  Widget build(BuildContext context) => Image.asset(
        abyssSkillArt(name),
        key: ValueKey('skill-art-$name'),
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
