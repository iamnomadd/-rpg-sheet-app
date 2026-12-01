/// Atributo base padrão de cada perícia do D&D 5e.
const dnd5eSkillAttributes = <String, String>{
  'Acrobacia': 'Destreza',
  'Arcanismo': 'Inteligência',
  'Atletismo': 'Força',
  'Atuação': 'Carisma',
  'Enganação': 'Carisma',
  'Furtividade': 'Destreza',
  'História': 'Inteligência',
  'Intimidação': 'Carisma',
  'Intuição': 'Sabedoria',
  'Investigação': 'Inteligência',
  'Lidar com Animais': 'Sabedoria',
  'Medicina': 'Sabedoria',
  'Natureza': 'Inteligência',
  'Percepção': 'Sabedoria',
  'Persuasão': 'Carisma',
  'Prestidigitação': 'Destreza',
  'Religião': 'Inteligência',
  'Sobrevivência': 'Sabedoria',
};

/// Mantém só os vínculos cuja perícia está em [skills] e cujo atributo está
/// em [attributes].
Map<String, String> pruneSkillAttributes({
  required List<String> skills,
  required List<String> attributes,
  required Map<String, String> links,
}) {
  return {
    for (final entry in links.entries)
      if (skills.contains(entry.key) && attributes.contains(entry.value)) entry.key: entry.value,
  };
}

/// Vínculos com a perícia [oldSkill] renomeada para [newSkill].
Map<String, String> renameSkillInLinks(Map<String, String> links, String oldSkill, String newSkill) => {
      for (final entry in links.entries) (entry.key == oldSkill ? newSkill : entry.key): entry.value,
    };

/// Vínculos que apontavam para [oldAttribute] passam a apontar para [newAttribute].
Map<String, String> renameAttributeInLinks(Map<String, String> links, String oldAttribute, String newAttribute) => {
      for (final entry in links.entries) entry.key: (entry.value == oldAttribute ? newAttribute : entry.value),
    };

/// Vínculos sem a perícia [skill].
Map<String, String> removeSkillFromLinks(Map<String, String> links, String skill) => {
      for (final entry in links.entries)
        if (entry.key != skill) entry.key: entry.value,
    };

/// Vínculos sem os que apontavam para [attribute].
Map<String, String> removeAttributeFromLinks(Map<String, String> links, String attribute) => {
      for (final entry in links.entries)
        if (entry.value != attribute) entry.key: entry.value,
    };

class RpgSystem {
  final String id;
  String name;
  String description;
  List<String> attributes;
  List<String> skills;
  List<String> resources;
  List<String> sections;
  List<int> dice;

  /// Atributo base opcional de cada perícia (perícia → atributo).
  Map<String, String> skillAttributes;

  /// Árvore de Habilidades: exigir atributo mínimo para desbloquear (1.3.76).
  /// Padrão false: o requisito salvo nos nós é ignorado.
  bool treeAttributeRequirement;

  /// Funções da Árvore de Habilidades que o sistema habilita (1.3.77). Todas
  /// começam desligadas; desligar só esconde/ignora (nada é apagado).
  bool treeBranches;
  bool treeTiers;
  bool treeRanks;
  bool treeExclusive;
  bool treeAbilityLink;

  /// Modo dos atributos (1.3.90): 'value' (padrão, como sempre) ou 'dice'
  /// (os pontos do atributo viram dados; rola e fica com o maior).
  String attributeMode;

  /// Dado do modo 'dice': 6, 8, 10, 12 ou 20 (padrão 12).
  int attributeDie;

  /// Máximo de pontos por atributo no modo 'dice' (1 a 10, padrão 4).
  int attributeMaxPoints;

  /// Último número da faixa de Falha e da faixa "Com problema". O crítico é a
  /// face máxima; o sucesso vai de [attributePartialMax] + 1 até face − 1.
  int attributeFailMax;
  int attributePartialMax;

  /// Pontos para distribuir entre os atributos; 0 = livre (padrão).
  int attributePointsTotal;

  /// Última alteração feita pelo usuário (ISO 8601 UTC), usada para juntar a
  /// sincronização por item. Dados antigos: null.
  String? updatedAt;

  /// Dados aceitos no modo 'dice'.
  static const attributeDice = [6, 8, 10, 12, 20];

  /// Faixas padrão (Falha até, Com problema até) de cada dado.
  static const attributeDieDefaults = <int, (int, int)>{6: (2, 4), 8: (3, 6), 10: (4, 7), 12: (5, 9), 20: (8, 15)};

  /// O sistema usa o modo de atributos por dados.
  bool get attributeDiceMode => attributeMode == 'dice';

  /// 1.3.94 — valor inicial de um atributo numa ficha/NPC novo (ou de um
  /// atributo novo do sistema): modo valor 10; modo dados com pontos para
  /// distribuir 0 (o jogador distribui); modo dados sem total 1.
  int get initialAttributeValue => !attributeDiceMode ? 10 : (attributePointsTotal > 0 ? 0 : 1);

  static int _validDie(int? die) => attributeDice.contains(die) ? die! : 12;

  /// Faixas válidas para o dado: 1 ≤ falha < problema ≤ face − 2; senão, as
  /// padrão do dado.
  static (int, int) validRanges(int die, int? fail, int? partial) {
    final defaults = attributeDieDefaults[die]!;
    if (fail == null || partial == null) return defaults;
    if (fail < 1 || fail >= partial || partial > die - 2) return defaults;
    return (fail, partial);
  }

  RpgSystem({
    required this.id,
    required this.name,
    this.description = '',
    List<String>? attributes,
    List<String>? skills,
    List<String>? resources,
    List<String>? sections,
    List<int>? dice,
    Map<String, String>? skillAttributes,
    this.treeAttributeRequirement = false,
    this.treeBranches = false,
    this.treeTiers = false,
    this.treeRanks = false,
    this.treeExclusive = false,
    this.treeAbilityLink = false,
    String attributeMode = 'value',
    int? attributeDie,
    int? attributeMaxPoints,
    int? attributeFailMax,
    int? attributePartialMax,
    int? attributePointsTotal,
    this.updatedAt,
  })  : attributeMode = attributeMode == 'dice' ? 'dice' : 'value',
        attributeDie = _validDie(attributeDie),
        attributeMaxPoints = attributeMaxPoints != null && attributeMaxPoints >= 1 && attributeMaxPoints <= 10 ? attributeMaxPoints : 4,
        attributeFailMax = validRanges(_validDie(attributeDie), attributeFailMax, attributePartialMax).$1,
        attributePartialMax = validRanges(_validDie(attributeDie), attributeFailMax, attributePartialMax).$2,
        attributePointsTotal = attributePointsTotal != null && attributePointsTotal >= 0 && attributePointsTotal <= 999 ? attributePointsTotal : 0,
        attributes = attributes ?? [],
        skills = skills ?? [],
        resources = resources ?? [],
        sections = sections ?? [],
        dice = dice ?? [4, 6, 8, 10, 12, 20, 100],
        skillAttributes = skillAttributes ?? <String, String>{};

  /// Cópia profunda (listas e mapa novos), opcionalmente com outro id, nome ou
  /// descrição.
  RpgSystem copyWith({String? id, String? name, String? description}) => RpgSystem(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        attributes: List<String>.from(attributes),
        skills: List<String>.from(skills),
        resources: List<String>.from(resources),
        sections: List<String>.from(sections),
        dice: List<int>.from(dice),
        skillAttributes: Map<String, String>.from(skillAttributes),
        treeAttributeRequirement: treeAttributeRequirement,
        treeBranches: treeBranches,
        treeTiers: treeTiers,
        treeRanks: treeRanks,
        treeExclusive: treeExclusive,
        treeAbilityLink: treeAbilityLink,
        attributeMode: attributeMode,
        attributeDie: attributeDie,
        attributeMaxPoints: attributeMaxPoints,
        attributeFailMax: attributeFailMax,
        attributePartialMax: attributePartialMax,
        attributePointsTotal: attributePointsTotal,
        updatedAt: updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'attributes': attributes,
        'skills': skills,
        'resources': resources,
        'sections': sections,
        'dice': dice,
        'skillAttributes': skillAttributes,
        // Só grava quando ligado (sistemas de antes ficam com o JSON de antes).
        if (treeAttributeRequirement) 'treeAttributeRequirement': true,
        if (treeBranches) 'treeBranches': true,
        if (treeTiers) 'treeTiers': true,
        if (treeRanks) 'treeRanks': true,
        if (treeExclusive) 'treeExclusive': true,
        if (treeAbilityLink) 'treeAbilityLink': true,
        // 1.3.90: atributos por dados — só o que difere do padrão.
        if (attributeMode != 'value') 'attributeMode': attributeMode,
        if (attributeDie != 12) 'attributeDie': attributeDie,
        if (attributeMaxPoints != 4) 'attributeMaxPoints': attributeMaxPoints,
        if (attributeFailMax != attributeDieDefaults[attributeDie]!.$1) 'attributeFailMax': attributeFailMax,
        if (attributePartialMax != attributeDieDefaults[attributeDie]!.$2) 'attributePartialMax': attributePartialMax,
        if (attributePointsTotal != 0) 'attributePointsTotal': attributePointsTotal,
        if (updatedAt != null) 'updatedAt': updatedAt,
      };

  factory RpgSystem.fromJson(Map<String, dynamic> json) {
    final id = json['id'] ?? '';
    final attributes = List<String>.from(json['attributes'] ?? []);
    final skills = List<String>.from(json['skills'] ?? []);
    final Map<String, String> skillAttributes;
    if (json.containsKey('skillAttributes')) {
      final raw = json['skillAttributes'];
      skillAttributes = <String, String>{
        if (raw is Map)
          for (final entry in raw.entries)
            if (entry.key is String && entry.value is String) entry.key as String: entry.value as String,
      };
    } else if (id == 'dnd5e') {
      // Dado antigo, de antes do vínculo existir: preenche o padrão do D&D 5e.
      skillAttributes = pruneSkillAttributes(skills: skills, attributes: attributes, links: dnd5eSkillAttributes);
    } else {
      skillAttributes = <String, String>{};
    }
    return RpgSystem(
      id: id,
      name: json['name'] ?? 'Sistema sem nome',
      description: json['description'] ?? '',
      attributes: attributes,
      skills: skills,
      resources: List<String>.from(json['resources'] ?? []),
      sections: List<String>.from(json['sections'] ?? []),
      dice: (json['dice'] as List?)?.map((e) => int.tryParse(e.toString()) ?? 0).where((e) => e > 0).toList(),
      skillAttributes: skillAttributes,
      treeAttributeRequirement: json['treeAttributeRequirement'] == true,
      treeBranches: json['treeBranches'] == true,
      treeTiers: json['treeTiers'] == true,
      treeRanks: json['treeRanks'] == true,
      treeExclusive: json['treeExclusive'] == true,
      treeAbilityLink: json['treeAbilityLink'] == true,
      attributeMode: json['attributeMode']?.toString() ?? 'value',
      attributeDie: (json['attributeDie'] as num?)?.toInt(),
      attributeMaxPoints: (json['attributeMaxPoints'] as num?)?.toInt(),
      attributeFailMax: (json['attributeFailMax'] as num?)?.toInt(),
      attributePartialMax: (json['attributePartialMax'] as num?)?.toInt(),
      attributePointsTotal: (json['attributePointsTotal'] as num?)?.toInt(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }
}
