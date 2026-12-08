part of 'skill_tree_screen.dart';

// Layout da árvore: estados, rótulos, constantes e cálculo das posições.
// Movido de skill_tree_screen.dart na 1.3.104, sem mudança de comportamento.

enum _NodeState { unlocked, available, locked, closed }

/// Legenda do cartão normal: "Nível N • Estado" como antes (1.3.78: sem
/// "2/3"; o tipo atual aparece no selo).
/// [bonusLine] (1.3.87): linha do bônus de recurso, embaixo do estado.
String skillNodeCardLabel(Map<String, dynamic> node, Object state, {bool ranks = true, String? bonusLine}) {
  final stateLabel = switch (state) {
    _NodeState.unlocked => 'Desbloqueada',
    _NodeState.available => 'Disponível',
    _NodeState.closed => 'Fechada',
    _ => 'Bloqueada',
  };
  // 1.3.88: nos nós com statBonus, o nível do ponto (0 a 3).
  final level = nodeShownLevel(node);
  final label = level == null ? stateLabel : 'Nível $level • $stateLabel';
  return bonusLine == null ? label : '$label\n$bonusLine';
}

/// Ícone do cartão (1.3.91): nos pontos do Pirata (com statBonus e id
/// `template_pirata_<ramo>`), um ícone simples do ramo — vida: coração;
/// recurso: gota; Vigor: raio; Resistência: escudo. Os outros nós: [fallback].
IconData skillNodeIcon(Map<String, dynamic> node, IconData fallback) {
  if (!nodeHasStatBonus(node)) return fallback;
  return switch (nodeId(node)) {
    'template_pirata_vida' => Icons.favorite,
    'template_pirata_recurso' => Icons.water_drop,
    'template_pirata_vigor' => Icons.bolt,
    'template_pirata_resistencia' => Icons.shield,
    _ => fallback,
  };
}

/// Algarismo romano de [n] (1 → I, 4 → IV, 12 → XII); '' se n < 1.
String skillTreeRoman(int n) {
  if (n < 1) return '';
  const values = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
  const symbols = ['M', 'CM', 'D', 'CD', 'C', 'XC', 'L', 'XL', 'X', 'IX', 'V', 'IV', 'I'];
  final out = StringBuffer();
  var rest = n;
  for (var i = 0; i < values.length; i++) {
    while (rest >= values[i]) {
      out.write(symbols[i]);
      rest -= values[i];
    }
  }
  return out.toString();
}

/// Tier do nó em romano (o `level`), usado no cabeçalho do tier (2.0.6; na
/// 2.0.5 era o selo do cartão). Nós com statBonus (Pirata): null.
String? skillNodeSealText(Map<String, dynamic> node) {
  if (nodeHasStatBonus(node)) return null;
  final level = (node['level'] as num?)?.toInt();
  return level == null || level < 1 ? null : skillTreeRoman(level);
}

/// Texto sem acento e em minúsculas (para as palavras-chave do ícone).
String _plain(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final lower = text.toLowerCase();
  final out = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    out.write(i < 0 ? ch : to[i]);
  }
  return out.toString();
}

/// Palavras-chave (início de palavra, sem acento) → ícone de traço.
final List<(RegExp, IconData)> _silhouetteKeywords = [
  (RegExp(r'\b(cura|curar|cure|curat|restaur|regenera)'), Icons.favorite_border),
  (RegExp(r'\b(escudo|defesa|defend|protec|protege|protetor)'), Icons.shield_outlined),
  (RegExp(r'\b(fogo|chama|incendi|labared)'), Icons.local_fire_department_outlined),
  (RegExp(r'\b(tiro|pistola|disparo|dispara|mosquete|bala)'), Icons.gps_fixed),
  (RegExp(r'\b(veneno|envenen)'), Icons.water_drop_outlined),
  (RegExp(r'\b(golpe|soco|cabecada|murro)'), Icons.sports_mma_outlined),
  (RegExp(r'\b(grito|grita|intimid)'), Icons.campaign_outlined),
  (RegExp(r'\b(agarr)'), Icons.back_hand_outlined),
  (RegExp(r'\b(furtiv|sombra)'), Icons.visibility_outlined),
];

/// Ícones por ramo (sem palavra-chave): um por ramo, escolhido pelo id.
const _branchSilhouettes = [
  Icons.auto_awesome_outlined,
  Icons.bolt_outlined,
  Icons.explore_outlined,
  Icons.psychology_outlined,
  Icons.diamond_outlined,
  Icons.spa_outlined,
];

IconData? _keywordSilhouette(String text) {
  final plain = _plain(text);
  for (final (pattern, icon) in _silhouetteKeywords) {
    if (pattern.hasMatch(plain)) return icon;
  }
  return null;
}

/// 2.0.6: ícone em silhueta (traço) do cartão, o mesmo estilo para todos:
/// 1) pontos do Pirata (statBonus): os ícones de [skillNodeIcon];
/// 2) palavra-chave no nome e depois na descrição do nó;
/// 3) a categoria da habilidade (Magia, Passiva);
/// 4) um ícone por ramo ([branch]: palavra-chave no nome do ramo, ou um da
///    lista pelo id); por último, a estrela.
IconData skillNodeSilhouette(Map<String, dynamic> node, {Map<String, dynamic>? branch}) {
  if (nodeHasStatBonus(node)) return skillNodeIcon(node, Icons.star_border);
  final byText = _keywordSilhouette(node['name']?.toString() ?? '') ?? _keywordSilhouette(node['description']?.toString() ?? '');
  if (byText != null) return byText;
  final ability = node['ability'];
  final category = ability is Map ? ability['category']?.toString() ?? '' : '';
  if (category == 'Magia') return Icons.auto_awesome_outlined;
  if (category == 'Passiva') return Icons.self_improvement_outlined;
  if (branch != null) {
    final byBranch = _keywordSilhouette(branch['name']?.toString() ?? '');
    if (byBranch != null) return byBranch;
    final id = branch['id']?.toString() ?? '';
    if (id.isNotEmpty) return _branchSilhouettes[id.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) & 0x7fffffff) % _branchSilhouettes.length];
  }
  return Icons.star_border;
}

/// Linha pequena do cartão compacto: "Nv N" como antes.
String? skillNodeCompactLabel(Map<String, dynamic> node, {bool ranks = true}) {
  final level = nodeShownLevel(node);
  return level == null ? null : 'Nv $level';
}

/// 2.0.6: cabeçalho de um tier na árvore (retângulo no desenho).
typedef SkillTreeTierHeader = ({int tier, Rect rect});

/// Posições calculadas da árvore (nada disso é gravado na ficha).
///
/// 2.0.7: lista por tier — cada tier tem o cabeçalho e, abaixo, os cartões
/// em linha (um por linha, na largura toda), de todos os ramos.
class SkillTreeLayout {
  final double width;
  final double height;
  final double nodeWidth;
  final double nodeHeight;
  final int columns;
  final Map<String, Offset> positions;

  /// Altura de cada cartão ([nodeHeight] + o que o texto dele pede).
  final Map<String, double> nodeHeights;

  /// 2.0.6: cabeçalhos dos tiers (I, II, III…), na ordem.
  final List<SkillTreeTierHeader> headers;

  /// 2.0.6: tela larga: tiers em colunas (lado a lado), cartões em lista.
  final bool lateral;

  /// 2.0.7: modo compacto do app (cartões de uma linha: ícone + nome).
  final bool compact;

  const SkillTreeLayout({
    required this.width,
    required this.height,
    required this.nodeWidth,
    required this.nodeHeight,
    required this.columns,
    required this.positions,
    this.nodeHeights = const {},
    this.headers = const [],
    this.lateral = false,
    this.compact = false,
  });
}

// Altura mínima do cartão em linha; a medição do texto
// ([_SkillTreeScreenState._cardGrowth]) faz o cartão crescer quando falta espaço.
const skillTreeCardHeight = 56.0;
const skillTreeCompactCardHeight = 40.0;

/// 2.0.6: a partir desta largura (da área da árvore), tiers em colunas.
const skillTreeLateralMinWidth = 1100.0;

/// 2.0.7: coluna mínima no modo lateral; abaixo disso, volta para o vertical.
const skillTreeLateralMinColumn = 220.0;

/// Altura do cabeçalho do tier com texto 1.0 (cresce com o texto).
const skillTreeTierHeaderHeight = 30.0;

/// Filete do ramo, à esquerda do cartão (2.0.7).
const skillTreeStripeWidth = 4.0;

const _skillNodePad = 10.0;
const _skillNodeCompactPad = 8.0;
const _skillNodeIcon = 28.0;
const _skillNodeCompactIcon = 22.0;
const _skillNodeIconGap = 10.0;
const _skillNodeDot = 7.0;
const _treePaddingX = 16.0;
const _treePaddingY = 24.0;
const _treeRowGap = 8.0;
const _treeGroupGap = 18.0;
const _treeHeaderGap = 10.0;
const _treeLateralGap = 24.0;

/// Quantas vezes o layout da árvore foi calculado (só para testes do cache).
@visibleForTesting
int skillTreeLayoutComputations = 0;

/// 2.0.2: layouts já calculados (os mais recentes). Recalcula quando mudam
/// os nós (ids, ramo, nome, tier e a ordem), a largura, o modo ou as alturas
/// a mais (que vêm da medição dos textos, com a escala do texto e o tema);
/// trocar de aba, desbloquear um nó ou mudar o nível não o recalcula.
final List<(List<Object?>, SkillTreeLayout)> _layoutCache = [];
const _layoutCacheMax = 16;

/// 2.0.3: quando as fontes terminam de carregar, as medidas guardadas (feitas
/// com a fonte provisória) são descartadas.
bool _watchingSystemFonts = false;

void _watchSystemFonts() {
  if (_watchingSystemFonts) return;
  _watchingSystemFonts = true;
  PaintingBinding.instance.systemFonts.addListener(_clearSkillTreeMeasureCaches);
}

void _clearSkillTreeMeasureCaches() {
  _layoutCache.clear();
  _SkillTreeScreenState._cardGrowthCache.clear();
}

/// Itens nos caches de medição da árvore (layouts + cartões), para testes.
@visibleForTesting
int get skillTreeMeasureCacheSize => _layoutCache.length + _SkillTreeScreenState._cardGrowthCache.length;

SkillTreeLayout _layoutFor(
  List<Map<String, dynamic>> nodes,
  double viewportWidth, {
  Map<String, double> extraHeightById = const {},
  double minHeight = 250,
  double headerHeight = skillTreeTierHeaderHeight,
  bool compact = false,
}) {
  _watchSystemFonts();
  // 2.0.6: o modo (vertical/lateral) e os tiers também entram na chave.
  final lateral = skillTreeUsesLateral(nodes, viewportWidth);
  final key = <Object?>[
    viewportWidth,
    lateral,
    compact,
    minHeight,
    headerHeight,
    for (final node in nodes) ...[node['id']?.toString(), node['branchId']?.toString(), node['name']?.toString(), _tierOf(node)],
    '\u0000',
    for (final entry in extraHeightById.entries) ...[entry.key, entry.value],
  ];
  for (var i = 0; i < _layoutCache.length; i++) {
    final (cachedKey, layout) = _layoutCache[i];
    if (listEquals(cachedKey, key)) {
      if (i != _layoutCache.length - 1) _layoutCache.add(_layoutCache.removeAt(i));
      return layout;
    }
  }
  final layout = computeSkillTreeLayout(nodes, viewportWidth, extraHeightById: extraHeightById, minHeight: minHeight, headerHeight: headerHeight, compact: compact);
  _layoutCache.add((key, layout));
  if (_layoutCache.length > _layoutCacheMax) _layoutCache.removeAt(0);
  return layout;
}

/// Tier do nó (o `level`, ≥ 1); null = sem tier (sem cabeçalho).
int? _tierOf(Map<String, dynamic> node) {
  final level = (node['level'] as num?)?.toInt();
  return level == null || level < 1 ? null : level;
}

/// Grupos de tier na ordem: primeiro os nós sem tier, depois I, II, III…
/// Dentro do grupo, a ordem de [nodes] (a tela passa os nós na ordem dos
/// ramos e, dentro do ramo, na ordem da árvore).
List<(int?, List<Map<String, dynamic>>)> _tierGroups(List<Map<String, dynamic>> nodes) {
  final byTier = <int?, List<Map<String, dynamic>>>{};
  for (final node in nodes) {
    if ((node['id']?.toString() ?? '').isEmpty) continue;
    byTier.putIfAbsent(_tierOf(node), () => []).add(node);
  }
  final keys = byTier.keys.toList()..sort((a, b) => a == null ? -1 : b == null ? 1 : a.compareTo(b));
  return [for (final k in keys) (k, byTier[k]!)];
}

/// 2.0.6: tiers em colunas? Só com largura ≥ [skillTreeLateralMinWidth], ao
/// menos 2 grupos e coluna ≥ [skillTreeLateralMinColumn] (2.0.7: 220).
bool skillTreeUsesLateral(List<Map<String, dynamic>> nodes, double viewportWidth) {
  if (viewportWidth < skillTreeLateralMinWidth) return false;
  final count = _tierGroups(nodes).length;
  if (count < 2) return false;
  final usable = viewportWidth - _treePaddingX * 2;
  return (usable - (count - 1) * _treeLateralGap) / count >= skillTreeLateralMinColumn;
}

/// 2.0.7: ordem da árvore por tier: os ramos na ordem da árvore ("Geral"
/// primeiro) e, dentro do ramo, a ordem atual dos nós.
List<Map<String, dynamic>> skillTreeOrderedNodes(Character character, {bool branches = true}) => [
      for (final section in skillTreeSections(character, enabled: branches)) ...section.nodes,
    ];

/// Layout da árvore para a largura disponível (2.0.7: lista por tier).
///
/// Vertical (padrão): os grupos de tier um embaixo do outro, cada um com o
/// cabeçalho e os cartões em linha (um por linha, na largura toda), na
/// ordem de [nodes]. Nós sem tier ficam no começo, sem cabeçalho.
///
/// Lateral (ver [skillTreeUsesLateral]): os tiers viram colunas que dividem a
/// largura (sem rolagem lateral), com os cartões em lista dentro de cada uma.
///
/// [extraHeightById]: o que cada cartão cresce pelo texto (medição).
SkillTreeLayout computeSkillTreeLayout(
  List<Map<String, dynamic>> nodes,
  double viewportWidth, {
  Map<String, double> extraHeightById = const {},
  double minHeight = 250,
  double headerHeight = skillTreeTierHeaderHeight,
  bool compact = false,
}) {
  skillTreeLayoutComputations++;
  final width = math.max(0.0, viewportWidth);
  final groups = _tierGroups(nodes);
  final usable = math.max(0.0, width - _treePaddingX * 2);
  final nodeHeight = compact ? skillTreeCompactCardHeight : skillTreeCardHeight;
  final positions = <String, Offset>{};
  final heights = <String, double>{};
  final headers = <SkillTreeTierHeader>[];
  final lateral = skillTreeUsesLateral(nodes, width);
  final count = groups.length;
  final columnWidth = lateral ? (usable - (count - 1) * _treeLateralGap) / count : usable;

  /// Cabeçalho (se houver tier) e cartões do grupo a partir de [top].
  double place(int? tier, List<Map<String, dynamic>> members, double x, double top) {
    var y = top;
    if (tier != null) {
      headers.add((tier: tier, rect: Rect.fromLTWH(x, y, columnWidth, headerHeight)));
      y += headerHeight + _treeHeaderGap;
    }
    for (var i = 0; i < members.length; i++) {
      if (i > 0) y += _treeRowGap;
      final id = members[i]['id'].toString();
      final h = nodeHeight + math.max(0.0, extraHeightById[id] ?? 0);
      heights[id] = h;
      positions[id] = Offset(x, y);
      y += h;
    }
    return y;
  }

  var bottom = _treePaddingY;
  if (lateral) {
    for (var g = 0; g < count; g++) {
      final (tier, members) = groups[g];
      bottom = math.max(bottom, place(tier, members, _treePaddingX + g * (columnWidth + _treeLateralGap), _treePaddingY));
    }
  } else {
    for (var g = 0; g < count; g++) {
      final (tier, members) = groups[g];
      bottom = place(tier, members, _treePaddingX, g == 0 ? bottom : bottom + _treeGroupGap);
    }
  }

  return SkillTreeLayout(
    width: width,
    height: math.max(bottom + _treePaddingY, minHeight).toDouble(),
    nodeWidth: math.max(0.0, columnWidth),
    nodeHeight: nodeHeight,
    columns: lateral ? count : 1,
    positions: positions,
    nodeHeights: heights,
    headers: headers,
    lateral: lateral,
    compact: compact,
  );
}
