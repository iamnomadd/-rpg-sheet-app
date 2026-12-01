// 1.3.91 — descrições curtas dos atributos para o Códice, detectadas pelo
// nome (mesma normalização e regra de palavra inteira do
// abyss_attribute_art.dart). Sem regra: sem descrição.
import 'abyss_attribute_art.dart';

/// Regras próprias (vêm ANTES das gerais).
const attributeDescriptionRules = <(String, List<String>)>[
  ('Corpo e resistência: força bruta, aguentar golpes, bloquear, lutar corpo a corpo e esforço físico.', ['tempera']),
  ('Mente e improviso: raciocinar, consertar e montar coisas, conhecimento, planos e usar o cenário a seu favor.', ['engenho', 'engenharia']),
  ('Esperteza e jeito: ler pessoas, mentir, enganar, roubar, esquivar, mirar e perícias em geral.', ['malicia']),
];

/// Descrições gerais pelo tipo da arte ([abyssAttributeKind]).
const attributeKindDescriptions = <String, String>{
  'attr_strength': 'Potência física: levantar, empurrar, golpes corpo a corpo e testes de músculo.',
  'attr_dexterity': 'Precisão e coordenação: mira, armas leves, furtividade e mãos rápidas.',
  'attr_agility': 'Velocidade e reflexos: esquivar, correr, iniciativa e acrobacias.',
  'attr_constitution': 'Saúde e resistência do corpo: aguentar dano, venenos, cansaço e doenças.',
  'attr_vigor': 'Fôlego e resistência física: aguentar esforço longo, dor e cansaço.',
  'attr_intelligence': 'Raciocínio e conhecimento: estudar, investigar, lembrar e resolver problemas.',
  'attr_wisdom': 'Intuição e bom senso: perceber, sentir intenções, sobreviver e decidir com calma.',
  'attr_charisma': 'Presença social: convencer, liderar, enganar e encantar.',
  'attr_presence': 'Força da personalidade: impor-se, resistir ao medo e ao sobrenatural.',
  'attr_perception': 'Atenção aos detalhes: notar perigos, pistas e o que está escondido.',
  'attr_will': 'Determinação: resistir ao medo, ao controle mental e às tentações.',
};

/// Descrição curta do atributo pelo nome, ou null (genérico: só o nome).
String? attributeDescription(String name) {
  for (final (description, terms) in attributeDescriptionRules) {
    if (abyssAttributeMatchesAny(name, terms)) return description;
  }
  return attributeKindDescriptions[abyssAttributeKind(name)];
}
