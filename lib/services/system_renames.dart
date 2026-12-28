// 2.18.0 — renomeações do editor de sistema aplicadas de uma vez (trocar dois
// nomes entre si não perde valores) nas fichas e nas fichas de NPC que usam o
// sistema: atributos, recursos, seções, perícias, requisito de atributo da
// árvore e os recursos citados em habilidades, itens e nós da árvore.
import '../models/character.dart';
import '../models/rpg_system.dart';

/// As renomeações que mudam algo (sem "A → A").
Map<String, String> effectiveRenames(Map<String, String> renames) => {
      for (final e in renames.entries)
        if (e.key != e.value) e.key: e.value,
    };

/// Renomeia as chaves de [map] de uma vez. Se o nome novo já existir como
/// sobra de um item excluído (chave que não foi renomeada), vale o valor do
/// item renomeado.
Map<String, V> renameKeysAtOnce<V>(Map<String, V> map, Map<String, String> renames) {
  final targets = {
    for (final key in map.keys)
      if (renames[key] case final to?) to,
  };
  final result = <String, V>{};
  for (final MapEntry(:key, :value) in map.entries) {
    final to = renames[key];
    if (to != null) {
      result[to] = value;
    } else if (!targets.contains(key)) {
      result.putIfAbsent(key, () => value);
    }
  }
  return result;
}

/// Valor renomeado (de uma vez: cada valor é olhado uma única vez).
String renameValue(String value, Map<String, String> renames) => renames[value] ?? value;

/// O recurso de uma habilidade ou item com custo e sem recurso guardado é a
/// "Energia" (como a tela mostra e usa).
const defaultCostResource = 'Energia';

void _renameDetailResource(Map<String, dynamic> details, String field, Map<String, String> renames, {bool costDefaultsToEnergy = false}) {
  final raw = details[field]?.toString() ?? '';
  if (raw.isEmpty) {
    if (!costDefaultsToEnergy) return;
    final cost = details['cost'];
    final hasCost = (cost is num ? cost : num.tryParse('${cost ?? ''}') ?? 0) > 0;
    if (hasCost && renames.containsKey(defaultCostResource)) details[field] = renames[defaultCostResource];
    return;
  }
  final to = renames[raw];
  if (to != null) details[field] = to;
}

/// Aplica as renomeações e os campos novos do [system] numa ficha (jogador
/// ou NPC). Devolve a ficha (a mesma instância).
Character applySystemToSheet(
  Character character,
  RpgSystem system, {
  Map<String, String> attributeRenames = const {},
  Map<String, String> skillRenames = const {},
  Map<String, String> resourceRenames = const {},
  Map<String, String> sectionRenames = const {},
}) {
  final attributes = effectiveRenames(attributeRenames);
  final skills = effectiveRenames(skillRenames);
  final resources = effectiveRenames(resourceRenames);
  final sections = effectiveRenames(sectionRenames);

  if (attributes.isNotEmpty) character.attributes = renameKeysAtOnce(character.attributes, attributes);
  if (resources.isNotEmpty) {
    character.resourceValues = renameKeysAtOnce(character.resourceValues, resources);
    character.resourceMaxValues = renameKeysAtOnce(character.resourceMaxValues, resources);
  }
  if (sections.isNotEmpty) character.sectionNotes = renameKeysAtOnce(character.sectionNotes, sections);
  if (skills.isNotEmpty) character.skills = character.skills.map((s) => renameValue(s, skills)).toSet().toList();

  for (final node in character.skillTree) {
    // Requisito de atributo da árvore acompanha o nome novo (1.3.76).
    final req = node['reqAttribute'];
    if (req is String && attributes.containsKey(req)) node['reqAttribute'] = attributes[req];
    if (resources.isEmpty) continue;
    // 2.18.0: recurso da habilidade criada pelo nó e do bônus de recurso.
    for (final field in const ['ability', 'statBonus']) {
      final raw = node[field];
      if (raw is Map) {
        final map = Map<String, dynamic>.from(raw);
        _renameDetailResource(map, 'resource', resources);
        node[field] = map;
      }
    }
  }

  if (resources.isNotEmpty) {
    // 2.18.0: custo das habilidades e itens, e o recurso que o consumível
    // recupera. Com custo e sem recurso guardado, conta como "Energia".
    for (final details in [...character.abilityDetails.values, ...character.inventoryDetails.values]) {
      _renameDetailResource(details, 'resource', resources, costDefaultsToEnergy: true);
      _renameDetailResource(details, 'effectResource', resources);
    }
  }

  for (final attribute in system.attributes) {
    character.attributes.putIfAbsent(attribute, () => system.initialAttributeValue);
  }
  for (final resource in system.resources) {
    character.resourceValues.putIfAbsent(resource, () => resource.toLowerCase() == 'vida' ? 10 : 0);
    character.resourceMaxValues.putIfAbsent(resource, () => resource.toLowerCase() == 'vida' ? 10 : 0);
  }
  for (final section in system.sections) {
    character.sectionNotes.putIfAbsent(section, () => '');
  }
  return character;
}
