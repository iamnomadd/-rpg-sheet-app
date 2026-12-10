// Regras da Árvore de Habilidades (1.3.76): ramos, tipos (Talento, Façanha,
// Lenda), níveis de aprimoramento, escolhas exclusivas, requisito de atributo
// opcional e a ligação com as Habilidades da ficha.
//
// Formato do nó (todos os campos novos são OPCIONAIS; o padrão reproduz a
// árvore de antes):
//   id, name, description, parentId, level (profundidade), unlocked, template
//   rank            0..3 (padrão: unlocked ? 1 : 0); unlocked = rank > 0.
//                   1.3.78: o TIPO é o nível: 1 = Talento, 2 = Façanha,
//                   3 = Lenda (com o Aprimoramento ligado no sistema).
//   rankTexts       [texto de Talento, de Façanha, de Lenda] (opcional)
//   tier, maxRank   da 1.3.76: continuam no JSON dos nós antigos, sem efeito
//   branchId        id do ramo ('' = "Geral")
//   exclusiveGroup  nome do grupo de escolha exclusiva ('' = nenhum)
//   reqAttribute    atributo do requisito ('' = nenhum; só vale se o sistema
//   reqValue        valor mínimo           ligar treeAttributeRequirement)
//   addToAbilities  bool (padrão false): cria a habilidade ao desbloquear
//   ability         {category, damage, cost, resource, durationType, turns}
//   statBonus       1.3.87 (árvore do Pirata): {resource, perRank} soma
//                   perRank × nível no MÁXIMO (e no atual) do recurso;
//                   {resource: '', movementPerRank} soma deslocamento só na
//                   exibição. Nós com statBonus sobem até 3 níveis mesmo com o
//                   Aprimoramento desligado no sistema.
//   statBonusApplied quanto o nó já somou no máximo do recurso (para nunca
//                   somar duas vezes nem deixar bônus "fantasma").
//
// Ramo (character.skillTreeBranches): {id, name, color (ARGB int)}.

import 'package:flutter/material.dart';

import '../models/character.dart';
import '../models/rpg_system.dart';

/// Funções da árvore habilitadas pelo sistema da ficha (1.3.77). Sistema não
/// encontrado = tudo desligado. Desligar só esconde/ignora: os dados dos nós e
/// da ficha continuam guardados.
class SkillTreeFeatures {
  final bool branches;
  final bool ranks;
  final bool exclusive;
  final bool requirement;

  /// 1.3.101: a ligação com a aba Habilidades vale SEMPRE (a árvore é onde o
  /// jogador escolhe; a aba mostra o que foi escolhido). O campo
  /// treeAbilityLink do sistema continua salvo, mas não é mais usado.
  final bool abilityLink;

  const SkillTreeFeatures({
    this.branches = false,
    this.ranks = false,
    this.exclusive = false,
    this.requirement = false,
    this.abilityLink = true,
  });

  static const none = SkillTreeFeatures();

  factory SkillTreeFeatures.of(RpgSystem? system) => system == null
      ? none
      : SkillTreeFeatures(
          branches: system.treeBranches,
          // 1.3.78: "Tipos" foi unido ao Aprimoramento; um sistema salvo com
          // treeTiers ligado conta como Aprimoramento ligado.
          ranks: system.treeRanks || system.treeTiers,
          exclusive: system.treeExclusive,
          requirement: system.treeAttributeRequirement,
        );

  /// Alguma função de "Mais opções" ligada (Ramos fica no editor principal).
  /// 1.3.101: a ligação com habilidades não conta (ela fica sempre à mostra,
  /// fora de "Mais opções").
  bool get anyMoreOptions => ranks || exclusive || requirement;

  /// Visual de Talento/Façanha/Lenda: vem do Aprimoramento (1.3.78).
  bool get tiers => ranks;
}

/// Tipos de nó.
const skillTreeTiers = ['talento', 'facanha', 'lenda'];

/// Tipo pelo NÍVEL (1.3.78): 1 = Talento, 2 = Façanha, 3 ou mais = Lenda.
String skillTreeTierFor(int level) => level >= 3 ? 'lenda' : (level == 2 ? 'facanha' : 'talento');

/// Nome do tipo para o NÍVEL: 1 → "Talento", 2 → "Façanha", 3 → "Lenda".
String skillTreeTierLabel(int level) => switch (skillTreeTierFor(level)) {
      'facanha' => 'Façanha',
      'lenda' => 'Lenda',
      _ => 'Talento',
    };

/// Legenda do Aprimoramento.
const skillTreeRanksLegend = 'Cada habilidade sobe até 3 pontos: Talento → Façanha → Lenda.';

/// Máximo de níveis de aprimoramento (fixo, 1.3.78).
const skillTreeMaxRank = 3;

/// Cores dos ramos (contraste ≥ 3:1 sobre o card de todos os temas).
const skillTreeBranchColors = <Color>[
  Color(0xFFFF6B6B), // vermelho
  Color(0xFFFFA94D), // laranja
  Color(0xFFFFD43B), // amarelo
  Color(0xFF69DB7C), // verde
  Color(0xFF38D9A9), // verde-água
  Color(0xFF4DABF7), // azul
  Color(0xFFB197FC), // violeta
  Color(0xFFF783AC), // rosa
  // 2.5.0: mais 8 cores, depois das 8 de antes (que ficam nas mesmas
  // posições: os ramos existentes não mudam).
  Color(0xFFE03131), // carmesim
  Color(0xFFC8843C), // cobre
  Color(0xFFE8C872), // dourado
  Color(0xFFA9E34B), // lima
  Color(0xFF66D9E8), // ciano
  Color(0xFF748FFC), // índigo
  Color(0xFFDA77F2), // magenta
  Color(0xFFCED4DA), // prata
];

String _str(Object? value) => value?.toString() ?? '';

String nodeId(Map<String, dynamic> node) => _str(node['id']);
String nodeName(Map<String, dynamic> node) => _str(node['name']).isEmpty ? 'Habilidade' : _str(node['name']);

/// Tipo atual do nó: vem do nível (o campo `tier` salvo é ignorado).
String nodeTier(Map<String, dynamic> node) => skillTreeTierFor(nodeRank(node));

/// Máximo de níveis: 3 para todos (o campo `maxRank` salvo é ignorado).
int nodeMaxRank(Map<String, dynamic> node) => skillTreeMaxRank;

int nodeRank(Map<String, dynamic> node) {
  final rank = (node['rank'] as num?)?.toInt();
  if (rank == null) return node['unlocked'] == true ? 1 : 0;
  return rank.clamp(0, nodeMaxRank(node));
}

String nodeBranchId(Map<String, dynamic> node) => _str(node['branchId']);
String nodeGroup(Map<String, dynamic> node) => _str(node['exclusiveGroup']);

/// Texto do nível [rank] (1..max), ou ''.
String nodeRankText(Map<String, dynamic> node, int rank) {
  final texts = node['rankTexts'];
  if (texts is! List || rank < 1 || rank > texts.length) return '';
  return _str(texts[rank - 1]).trim();
}

/// Grava o nível e mantém unlocked coerente (unlocked = nível > 0).
void setNodeRank(Map<String, dynamic> node, int rank) {
  final value = rank.clamp(0, nodeMaxRank(node));
  node['rank'] = value;
  node['unlocked'] = value > 0;
}

Map<String, dynamic>? _byId(Character c, String id) {
  if (id.isEmpty) return null;
  for (final node in c.skillTree) {
    if (nodeId(node) == id) return node;
  }
  return null;
}

/// O pai está desbloqueado (nível ≥ 1), ou não há pai.
bool nodeParentReady(Character c, Map<String, dynamic> node) {
  final parent = _byId(c, _str(node['parentId']));
  return parent == null || nodeRank(parent) >= 1;
}

/// Filhos diretos do nó.
List<Map<String, dynamic>> nodeChildren(Character c, Map<String, dynamic> node) =>
    [for (final other in c.skillTree) if (_str(other['parentId']) == nodeId(node) && nodeId(node).isNotEmpty) other];

/// Algum filho direto está desbloqueado.
bool nodeHasUnlockedChild(Character c, Map<String, dynamic> node) => nodeChildren(c, node).any((child) => nodeRank(child) > 0);

/// O nó escolhido do mesmo grupo de escolha exclusiva que fecha [node], ou null.
Map<String, dynamic>? nodeClosedBy(Character c, Map<String, dynamic> node) {
  final group = nodeGroup(node);
  if (group.isEmpty) return null;
  for (final other in c.skillTree) {
    if (identical(other, node) || nodeId(other) == nodeId(node)) continue;
    if (nodeGroup(other) == group && nodeRank(other) > 0) return other;
  }
  return null;
}

/// Outros nós do mesmo grupo de escolha exclusiva.
List<Map<String, dynamic>> nodeGroupMates(Character c, Map<String, dynamic> node) {
  final group = nodeGroup(node);
  if (group.isEmpty) return const [];
  return [for (final other in c.skillTree) if (nodeId(other) != nodeId(node) && nodeGroup(other) == group) other];
}

/// Requisito de atributo que vale (sistema com o interruptor ligado e nó com
/// requisito), ou null.
({String attribute, int need, int have})? nodeRequirement(RpgSystem? system, Character c, Map<String, dynamic> node) {
  if (system == null || !system.treeAttributeRequirement) return null;
  final attribute = _str(node['reqAttribute']);
  final need = (node['reqValue'] as num?)?.toInt() ?? 0;
  if (attribute.isEmpty || need <= 0) return null;
  return (attribute: attribute, need: need, have: c.attributes[attribute] ?? 0);
}

String requirementText(({String attribute, int need, int have}) r) => 'Precisa de ${r.attribute} ${r.need} (você tem ${r.have})';

/// Nó das árvores das 8 classes do RPG pirata (1.3.101).
bool nodeIsClassTree(Map<String, dynamic> node) => node['classTree'] == true;

/// Nó do ramo "Início" (já nasce desbloqueado; é da especialidade).
bool nodeIsStartUnlocked(Map<String, dynamic> node) => node['startUnlocked'] == true;

/// Tier do nó das 8 classes (1.3.102): 1 no ramo "Início" e N no grupo
/// 'tierN'. Nós de outras árvores: null.
int? nodeClassTier(Map<String, dynamic> node) {
  if (!nodeIsClassTree(node)) return null;
  final match = RegExp(r'^tier(\d+)$').firstMatch(nodeGroup(node));
  return match == null ? 1 : int.parse(match.group(1)!);
}

/// O nó das 8 classes ainda não está liberado pelo nível do personagem
/// (1.3.102): nível do nó 0 e nível do personagem abaixo do tier. Um nó já
/// desbloqueado nunca fica preso (descer de nível não tira nada).
bool nodeLockedByLevel(Character c, Map<String, dynamic> node) {
  final tier = nodeClassTier(node);
  return tier != null && nodeRank(node) == 0 && c.level < tier;
}

/// "Libera no nível N" (sem ponto, para o cartão).
String nodeLevelLockText(Map<String, dynamic> node) => 'Libera no nível ${nodeClassTier(node) ?? 1}';

/// A escolha exclusiva vale para o nó: nas 8 classes sempre (como o statBonus
/// do Pirata); nos outros nós, só com a opção ligada no sistema (1.3.101).
bool nodeUsesExclusive(Map<String, dynamic> node, SkillTreeFeatures features) => features.exclusive || nodeIsClassTree(node);

/// Nível máximo que o nó alcança com as funções do sistema: 3 com o
/// Aprimoramento ligado (ou nó com [nodeHasStatBonus], 1.3.87); senão 1. Nós
/// das 8 classes têm um nível só (1.3.101).
int nodeMaxRankFor(Map<String, dynamic> node, SkillTreeFeatures features) =>
    !nodeIsClassTree(node) && (features.ranks || nodeHasStatBonus(node)) ? nodeMaxRank(node) : 1;

/// O nó tem os níveis de Talento/Façanha/Lenda ativos (sistema ou statBonus).
bool nodeUsesRanks(Map<String, dynamic> node, SkillTreeFeatures features) => !nodeIsClassTree(node) && (features.ranks || nodeHasStatBonus(node));

/// Mensagem do porquê não dá para desbloquear/aprimorar, ou null se dá.
String? nodeRaiseBlock(RpgSystem? system, Character c, Map<String, dynamic> node) {
  final features = SkillTreeFeatures.of(system);
  // 1.3.102: tier acima do nível do personagem (8 classes).
  if (nodeLockedByLevel(c, node)) return '${nodeLevelLockText(node)}.';
  // Sem Aprimoramento, desbloqueada já é o máximo (menos nós com statBonus).
  if (nodeRank(node) >= nodeMaxRankFor(node, features)) return 'Já está no nível máximo.';
  final closer = nodeUsesExclusive(node, features) ? nodeClosedBy(c, node) : null;
  if (closer != null) return 'Fechado pela escolha: ${nodeName(closer)}';
  if (!nodeParentReady(c, node)) return 'Desbloqueie primeiro a habilidade anterior deste ramo.';
  final requirement = nodeRequirement(system, c, node);
  if (requirement != null && requirement.have < requirement.need) return requirementText(requirement);
  return null;
}

/// Mensagem do porquê não dá para reduzir, ou null se dá. Só impede voltar a
/// 0 com um filho desbloqueado (decisão do dono, 1.3.76). Sem Aprimoramento
/// no [system], reduzir é bloquear (vai direto a 0).
String? nodeLowerBlock(Character c, Map<String, dynamic> node, {RpgSystem? system}) {
  final rank = nodeRank(node);
  if (rank <= 0) return 'Esta habilidade já está bloqueada.';
  // 1.3.101: o ramo "Início" das 8 classes não pode ser bloqueado.
  if (nodeIsStartUnlocked(node)) return skillTreeStartNodeHint;
  final toZero = rank == 1 || !nodeUsesRanks(node, SkillTreeFeatures.of(system));
  if (toZero && nodeHasUnlockedChild(c, node)) return 'Bloqueie primeiro as habilidades que dependem desta.';
  return null;
}

/// Nível depois de reduzir: −1 com Aprimoramento (ou statBonus); sem ele, 0.
int nodeLoweredRank(Map<String, dynamic> node, RpgSystem? system) =>
    nodeUsesRanks(node, SkillTreeFeatures.of(system)) ? nodeRank(node) - 1 : 0;

// ------------------------------------------------ troca de classe (1.3.90)

/// Dica do botão de diminuir nos nós do ramo "Início" (1.3.101).
const skillTreeStartNodeHint = 'Faz parte da especialidade';

/// "Árvore sem uso": tem nós, TODOS vieram de um modelo (campo 'template') e
/// nenhum tem nível > 0. Árvore vazia não conta. 1.3.101: os nós do Início
/// ('startUnlocked') não contam como progresso.
bool skillTreeIsUntouchedTemplate(Character c) =>
    c.skillTree.isNotEmpty && c.skillTree.every((node) => node.containsKey('template') && (nodeRank(node) == 0 || nodeIsStartUnlocked(node)));

/// Cria a habilidade de cada nó desbloqueado com 'addToAbilities' que ainda
/// não tem habilidade ligada (1.3.101): logo depois de gerar uma árvore (o
/// Início já nasce desbloqueado) e, uma vez, ao abrir a ficha (correção dos
/// desbloqueados antes da ligação sempre ligada). Uma habilidade com o mesmo
/// nome criada à mão não é alterada. Devolve true se algo mudou.
bool syncUnlockedTreeAbilities(Character c) {
  var changed = false;
  for (final node in c.skillTree) {
    if (nodeRank(node) <= 0 || node['addToAbilities'] != true) continue;
    if (linkedAbilityName(c, node) != null) continue;
    if (syncNodeAbility(c, node)) changed = true;
  }
  return changed;
}

/// Remove a árvore (nós e ramos), desfazendo antes o que os nós aplicaram na
/// ficha: o bônus de recurso (Pirata) e as habilidades vindas da árvore
/// ('fromTree'). Habilidades criadas à mão ficam.
void clearSkillTree(Character c) {
  for (final node in List<Map<String, dynamic>>.from(c.skillTree)) {
    removeNodeStatBonus(c, node);
    removeNodeAbility(c, node);
  }
  c.skillTree = [];
  c.skillTreeBranches = [];
}

// ------------------------------------------------- bônus de recurso (1.3.87)

/// O `statBonus` do nó, ou null.
Map<String, dynamic>? nodeStatBonus(Map<String, dynamic> node) {
  final raw = node['statBonus'];
  return raw is Map ? Map<String, dynamic>.from(raw) : null;
}

bool nodeHasStatBonus(Map<String, dynamic> node) => nodeStatBonus(node) != null;

/// Recurso que recebe o bônus ('' = nenhum).
String nodeBonusResource(Map<String, dynamic> node) => _str(nodeStatBonus(node)?['resource']);

/// Bônus no máximo do recurso por nível (0 sem recurso).
int nodeBonusPerRank(Map<String, dynamic> node) =>
    nodeBonusResource(node).isEmpty ? 0 : ((nodeStatBonus(node)?['perRank'] as num?)?.toInt() ?? 0).clamp(0, 99);

/// Metros de deslocamento por nível (0 se não houver).
double nodeMovementPerRank(Map<String, dynamic> node) =>
    nodeBonusResource(node).isNotEmpty ? 0 : ((nodeStatBonus(node)?['movementPerRank'] as num?)?.toDouble() ?? 0);

/// Soma [delta] no máximo do recurso: subir soma no máximo e no atual; descer
/// tira do máximo (nunca abaixo de 0) e limita o atual ao máximo. Mantém
/// hp/energy como o resto do app ('vida' → hp, 'energia' → energy).
void shiftResourceMax(Character c, String resource, int delta) {
  if (resource.isEmpty || delta == 0) return;
  var max = c.resourceMaxValues[resource] ?? 0;
  var current = c.resourceValues[resource] ?? 0;
  if (delta > 0) {
    max += delta;
    current += delta;
  } else {
    max = (max + delta) < 0 ? 0 : max + delta;
    if (current > max) current = max;
  }
  c.resourceMaxValues[resource] = max;
  c.resourceValues[resource] = current;
  final key = resource.toLowerCase();
  if (key == 'vida') {
    c.maxHp = max;
    c.hp = current;
  }
  if (key == 'energia') {
    c.maxEnergy = max;
    c.energy = current;
  }
}

/// Deixa o bônus do nó igual a nível × bônus por nível. O quanto já foi
/// somado fica em `statBonusApplied`, então chamar de novo não soma duas
/// vezes; nível 0 (ou bônus 0) tira tudo o que foi somado.
void syncNodeStatBonus(Character c, Map<String, dynamic> node) {
  if (!nodeHasStatBonus(node)) return;
  final resource = nodeBonusResource(node);
  final applied = (node['statBonusApplied'] as num?)?.toInt() ?? 0;
  final target = resource.isEmpty ? 0 : nodeRank(node) * nodeBonusPerRank(node);
  shiftResourceMax(c, resource, target - applied);
  if (target == 0) {
    node.remove('statBonusApplied');
  } else {
    node['statBonusApplied'] = target;
  }
}

/// Desfaz tudo o que o nó somou (antes de excluir o nó).
void removeNodeStatBonus(Character c, Map<String, dynamic> node) {
  final applied = (node['statBonusApplied'] as num?)?.toInt() ?? 0;
  shiftResourceMax(c, nodeBonusResource(node), -applied);
  node.remove('statBonusApplied');
}

/// Deslocamento a mais vindo da árvore (nível × metros por nível).
double skillTreeMovementBonus(Character c) {
  var total = 0.0;
  for (final node in c.skillTree) {
    if (!nodeHasStatBonus(node)) continue;
    total += nodeRank(node) * nodeMovementPerRank(node);
  }
  return total;
}

/// "9", "10,5", "1,5" (vírgula decimal, sem zeros sobrando).
String formatMeters(double value) {
  final rounded = (value * 100).round() / 100;
  if (rounded == rounded.roundToDouble()) return rounded.toInt().toString();
  var text = rounded.toStringAsFixed(2);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  return text.replaceAll('.', ',');
}

/// Deslocamento digitado no diálogo da ficha: "9", "9,5" e "9.5" valem;
/// vazio = sem deslocamento (null); fora de 0–999 fica no limite; texto
/// inválido mantém [previous].
double? parseMovementInput(String text, double? previous) {
  final value = text.trim().replaceAll(',', '.');
  if (value.isEmpty) return null;
  final parsed = double.tryParse(value);
  if (parsed == null || parsed.isNaN || parsed.isInfinite) return previous;
  return parsed.clamp(0, 999).toDouble();
}

/// Deslocamento mostrado: o digitado + o bônus da árvore (calculado na hora;
/// o valor salvo nunca muda). null sem deslocamento digitado.
double? displayedMovement(Character c) => c.movement == null ? null : c.movement! + skillTreeMovementBonus(c);

/// Linha curtíssima do bônus para o cartão compacto (1.3.88): "total +15 PV"
/// ou "+4,5 m"; null no nível 0 ou sem bônus numérico.
String? nodeStatBonusShort(Map<String, dynamic> node) {
  if (!nodeHasStatBonus(node)) return null;
  final rank = nodeRank(node);
  if (rank <= 0) return null;
  final resource = nodeBonusResource(node);
  if (resource.isNotEmpty) {
    final per = nodeBonusPerRank(node);
    return per <= 0 ? null : 'total +${rank * per} $resource';
  }
  final perMeters = nodeMovementPerRank(node);
  return perMeters <= 0 ? null : '+${formatMeters(rank * perMeters)} m';
}

/// Nível mostrado no cartão (1.3.88): nos nós com statBonus, o NÍVEL do ponto
/// (0 a 3); nos outros, a profundidade no ramo (`level`), como antes.
int? nodeShownLevel(Map<String, dynamic> node) => nodeHasStatBonus(node) ? nodeRank(node) : (node['level'] as num?)?.toInt();

/// Linha curta do bônus no cartão do nó, ou null.
String? nodeStatBonusLine(Character c, Map<String, dynamic> node) {
  if (!nodeHasStatBonus(node)) return null;
  final rank = nodeRank(node);
  final resource = nodeBonusResource(node);
  if (resource.isNotEmpty) {
    final per = nodeBonusPerRank(node);
    if (per <= 0) return null;
    return rank > 0 ? '+$per $resource por nível • total +${rank * per} $resource' : '+$per $resource por nível';
  }
  final perMeters = nodeMovementPerRank(node);
  if (perMeters <= 0) return null;
  if (rank == 0) return '+${formatMeters(perMeters)} m de deslocamento por nível';
  final bonus = rank * perMeters;
  final base = c.movement;
  if (base == null) return '+${formatMeters(bonus)} m de deslocamento';
  return 'Deslocamento: ${formatMeters(base)} m + ${formatMeters(bonus)} m = ${formatMeters(base + bonus)} m';
}

// ------------------------------------------------------------------ ramos

/// Ramo do nó (null = "Geral").
Map<String, dynamic>? nodeBranch(Character c, Map<String, dynamic> node) {
  final id = nodeBranchId(node);
  if (id.isEmpty) return null;
  for (final branch in c.skillTreeBranches) {
    if (_str(branch['id']) == id) return branch;
  }
  return null;
}

Color branchColor(Map<String, dynamic> branch) {
  final raw = branch['color'];
  final value = raw is num ? raw.toInt() : int.tryParse(_str(raw));
  return value == null ? skillTreeBranchColors.first : Color(value);
}

/// Cria um ramo com a próxima cor da lista.
Map<String, dynamic> addSkillTreeBranch(Character c, {String? name, String? id}) {
  final branch = <String, dynamic>{
    'id': id ?? 'ramo-${DateTime.now().microsecondsSinceEpoch}',
    'name': (name ?? '').trim().isEmpty ? 'Ramo ${c.skillTreeBranches.length + 1}' : name!.trim(),
    'color': skillTreeBranchColors[c.skillTreeBranches.length % skillTreeBranchColors.length].toARGB32(),
  };
  c.skillTreeBranches.add(branch);
  return branch;
}

/// Apaga o ramo; os nós dele vão para "Geral" (nenhum nó é apagado).
void removeSkillTreeBranch(Character c, String branchId) {
  c.skillTreeBranches.removeWhere((b) => _str(b['id']) == branchId);
  for (final node in c.skillTree) {
    if (nodeBranchId(node) == branchId) node['branchId'] = '';
  }
}

/// Grupos de nós por ramo, na ordem dos ramos e com "Geral" (null) primeiro.
/// Ramo sem nós não aparece.
List<({Map<String, dynamic>? branch, List<Map<String, dynamic>> nodes})> skillTreeSections(Character c, {bool enabled = true}) {
  // Ramos desligados no sistema: uma coluna única (os branchId ficam guardados).
  if (!enabled) return [if (c.skillTree.isNotEmpty) (branch: null, nodes: c.skillTree)];
  final known = {for (final b in c.skillTreeBranches) _str(b['id'])};
  final general = [for (final n in c.skillTree) if (!known.contains(nodeBranchId(n))) n];
  return [
    if (general.isNotEmpty) (branch: null, nodes: general),
    for (final b in c.skillTreeBranches)
      if (c.skillTree.any((n) => nodeBranchId(n) == _str(b['id'])))
        (branch: b, nodes: [for (final n in c.skillTree) if (nodeBranchId(n) == _str(b['id'])) n]),
  ];
}

// ------------------------------------------------------------ habilidades

/// Campos da habilidade criada pelo nó (mesmo formato do editor de habilidades).
/// 1.3.101: 'durationType' gravado vazio ('') = sem duração; ausente continua
/// 'instant' (nós antigos).
Map<String, dynamic> nodeAbilitySettings(Map<String, dynamic> node) {
  final raw = node['ability'];
  final map = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  final noDuration = map.containsKey('durationType') && _str(map['durationType']).isEmpty;
  return {
    'category': _str(map['category']).isEmpty ? 'Habilidade' : _str(map['category']),
    'damage': _str(map['damage']),
    'cost': (map['cost'] as num?)?.toInt() ?? 0,
    'resource': _str(map['resource']),
    'durationType': noDuration ? '' : (_str(map['durationType']).isEmpty ? 'instant' : _str(map['durationType'])),
    'turns': _str(map['turns']),
  };
}

/// Descrição da habilidade: a do nó mais o texto do nível atual.
String nodeAbilityDescription(Map<String, dynamic> node) {
  final description = _str(node['description']).trim();
  final rankText = nodeRankText(node, nodeRank(node));
  return [if (description.isNotEmpty) description, if (rankText.isNotEmpty) rankText].join('\n\n');
}

/// Nome da habilidade da ficha que veio deste nó, ou null.
String? linkedAbilityName(Character c, Map<String, dynamic> node) {
  for (final name in c.abilities) {
    if (_str(c.abilityDetails[name]?['fromTree']) == nodeId(node) && nodeId(node).isNotEmpty) return name;
  }
  return null;
}

/// Cria (ou atualiza) a habilidade do nó. Devolve false se já existe uma
/// habilidade com o mesmo nome que NÃO veio deste nó (ela não é alterada).
bool syncNodeAbility(Character c, Map<String, dynamic> node) {
  final name = nodeName(node);
  final linked = linkedAbilityName(c, node);
  if (linked == null && c.abilities.contains(name)) return false;
  final key = linked ?? name;
  if (linked == null) c.abilities.add(key);
  final settings = nodeAbilitySettings(node);
  final passive = settings['category'] == 'Passiva';
  c.abilityDescriptions[key] = nodeAbilityDescription(node);
  c.abilityDetails[key] = {
    ...?c.abilityDetails[key],
    'category': settings['category'],
    'damage': passive ? '' : settings['damage'],
    'durationType': passive ? '' : settings['durationType'],
    'turns': passive || settings['durationType'] != 'turns' ? '' : settings['turns'],
    'quantity': null,
    'ammo': null,
    'ammoMax': null,
    'ammoItem': '',
    'effectResource': '',
    'effectValue': 0,
    'cost': passive ? null : settings['cost'],
    'resource': passive ? '' : settings['resource'],
    'showInScene': c.abilityDetails[key]?['showInScene'] == true,
    'fromTree': nodeId(node),
  };
  return true;
}

/// Copia para a habilidade vinda do nó os campos de categoria, custo,
/// recurso, dano e duração (só quando eles mudaram no editor do nó).
void applyNodeAbilitySettings(Character c, Map<String, dynamic> node) {
  final linked = linkedAbilityName(c, node);
  if (linked == null) return;
  final settings = nodeAbilitySettings(node);
  final passive = settings['category'] == 'Passiva';
  c.abilityDetails[linked] = {
    ...?c.abilityDetails[linked],
    'category': settings['category'],
    'damage': passive ? '' : settings['damage'],
    'durationType': passive ? '' : settings['durationType'],
    'turns': passive || settings['durationType'] != 'turns' ? '' : settings['turns'],
    'cost': passive ? null : settings['cost'],
    'resource': passive ? '' : settings['resource'],
  };
}

/// Atualiza só a descrição da habilidade vinda do nó (novo nível).
void refreshNodeAbilityDescription(Character c, Map<String, dynamic> node) {
  final linked = linkedAbilityName(c, node);
  if (linked != null) c.abilityDescriptions[linked] = nodeAbilityDescription(node);
}

/// Remove a habilidade vinda do nó (só se ainda for dela).
void removeNodeAbility(Character c, Map<String, dynamic> node) {
  final linked = linkedAbilityName(c, node);
  if (linked == null) return;
  c.abilities.remove(linked);
  c.abilityDescriptions.remove(linked);
  c.abilityDetails.remove(linked);
}

/// Renomeia a habilidade vinda do nó para o nome novo do nó. Devolve false
/// se o nome novo já é de outra habilidade (nada muda).
bool renameNodeAbility(Character c, Map<String, dynamic> node) {
  final linked = linkedAbilityName(c, node);
  final name = nodeName(node);
  if (linked == null || linked == name) return true;
  if (c.abilities.contains(name)) return false;
  final index = c.abilities.indexOf(linked);
  c.abilities[index] = name;
  final description = c.abilityDescriptions.remove(linked);
  if (description != null) c.abilityDescriptions[name] = description;
  final details = c.abilityDetails.remove(linked);
  if (details != null) c.abilityDetails[name] = details;
  return true;
}
