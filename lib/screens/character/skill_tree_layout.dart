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

/// Altura a mais por tipo: Façanha um pouco maior, Lenda a maior.
const skillTreeFacanhaExtra = 38.0;
const skillTreeLendaExtra = 48.0;

/// Com [features] (1.3.88), só os nós que usam os níveis ([nodeUsesRanks]).
Map<String, double> skillTreeTierExtraHeights(List<Map<String, dynamic>> nodes, {SkillTreeFeatures? features}) => {
      for (final node in nodes)
        if (nodeTier(node) != 'talento' && (features == null || nodeUsesRanks(node, features)))
          nodeId(node): nodeTier(node) == 'lenda' ? skillTreeLendaExtra : skillTreeFacanhaExtra,
    };

/// 2.0.6: cabeçalho de um tier na árvore (retângulo no desenho).
typedef SkillTreeTierHeader = ({int tier, Rect rect});

/// Posições calculadas da árvore (nada disso é gravado na ficha).
class SkillTreeLayout {
  final double width;
  final double height;
  final double nodeWidth;
  final double nodeHeight;
  final int columns;
  final Map<String, Offset> positions;

  /// Altura de cada cartão (Talento = [nodeHeight]; Façanha e Lenda, maiores).
  final Map<String, double> nodeHeights;

  /// 2.0.6: cabeçalhos dos tiers (I, II, III…), na ordem.
  final List<SkillTreeTierHeader> headers;

  /// 2.0.6: tela larga: tiers em colunas (lado a lado), cartões empilhados.
  final bool lateral;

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
  });

  /// Cartão estreito: versão compacta (textos menores).
  bool get compact => nodeWidth < skillTreeCompactBelow;
}

const skillTreeMaxColumns = 4;
const skillTreeCardMinWidth = 72.0;
const skillTreeCardMaxWidth = 154.0;

/// Largura máxima do cartão quando há 1 por linha (1.3.92).
const skillTreeSingleCardMaxWidth = 420.0;
const skillTreeCompactBelow = 120.0;
// Altura mínima do cartão; a medição do texto ([_SkillTreeScreenState._cardGrowth])
// faz o cartão crescer quando falta espaço.
const skillTreeCardHeight = 80.0;
const skillTreeCompactCardHeight = 92.0;

/// 2.0.6: a partir desta largura (da área da árvore), tiers em colunas.
const skillTreeLateralMinWidth = 1100.0;

/// Coluna mínima no modo lateral; abaixo disso, volta para o vertical.
const skillTreeLateralMinColumn = 180.0;

/// Cartão mais largo no modo lateral (centralizado na coluna).
const skillTreeLateralCardMaxWidth = 260.0;

/// Altura do cabeçalho do tier com texto 1.0 (cresce com o texto).
const skillTreeTierHeaderHeight = 30.0;

const _skillNodePad = 8.0;
const _skillNodeCompactPad = 6.0;
const _skillNodeIcon = 28.0;
const _skillNodeCompactIcon = 22.0;
const _skillNodeDot = 7.0;
const _treePaddingX = 16.0;
const _treePaddingY = 24.0;
const _treeGapX = 10.0;
const _treeRowGap = 14.0;
const _treeLevelGap = 52.0;
const _treeGroupGap = 18.0;
const _treeHeaderGap = 10.0;
const _treeLateralGap = 24.0;

/// Quantas vezes o layout da árvore foi calculado (só para testes do cache).
@visibleForTesting
int skillTreeLayoutComputations = 0;

/// 2.0.2: layouts já calculados (os mais recentes). Recalcula quando mudam
/// os nós (ids, pais, ramo, nome e a ordem), a largura ou as alturas a mais
/// (que vêm da medição dos textos, com a escala do texto e o tema); trocar de
/// aba, desbloquear um nó ou mudar o nível não o recalcula.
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
  double extraNodeHeight = 0,
  Map<String, double> extraHeightById = const {},
  double minHeight = 250,
  double headerHeight = skillTreeTierHeaderHeight,
}) {
  _watchSystemFonts();
  // 2.0.6: o modo (vertical/lateral) e os tiers também entram na chave.
  final lateral = skillTreeUsesLateral(nodes, viewportWidth);
  final key = <Object?>[
    viewportWidth,
    lateral,
    extraNodeHeight,
    minHeight,
    headerHeight,
    for (final node in nodes) ...[node['id']?.toString(), node['parentId']?.toString(), node['branchId']?.toString(), node['name']?.toString(), _tierOf(node)],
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
  final layout = computeSkillTreeLayout(nodes, viewportWidth, extraNodeHeight: extraNodeHeight, extraHeightById: extraHeightById, minHeight: minHeight, headerHeight: headerHeight);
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
/// menos 2 grupos e coluna ≥ [skillTreeLateralMinColumn].
bool skillTreeUsesLateral(List<Map<String, dynamic>> nodes, double viewportWidth) {
  if (viewportWidth < skillTreeLateralMinWidth) return false;
  final count = _tierGroups(nodes).length;
  if (count < 2) return false;
  final usable = viewportWidth - _treePaddingX * 2;
  return (usable - (count - 1) * _treeLateralGap) / count >= skillTreeLateralMinColumn;
}

/// Layout da árvore para a largura disponível.
///
/// Vertical (padrão): os cartões ficam agrupados por tier (`level`), cada
/// grupo com o seu cabeçalho; dentro do grupo, as linhas seguem a
/// profundidade (`parentId`), no máximo [skillTreeMaxColumns] cartões lado a
/// lado e nós a mais descem para a linha seguinte (centralizada). Ciclo ou
/// pai inexistente contam como raiz. Com [extraHeightById] (Façanha/Lenda), a
/// linha cresce o do maior cartão e os menores ficam centralizados nela.
///
/// Lateral (2.0.6, ver [skillTreeUsesLateral]): os tiers viram colunas que
/// dividem a largura (sem rolagem lateral), com os cartões empilhados.
SkillTreeLayout computeSkillTreeLayout(
  List<Map<String, dynamic>> nodes,
  double viewportWidth, {
  double extraNodeHeight = 0,
  Map<String, double> extraHeightById = const {},
  double minHeight = 250,
  double headerHeight = skillTreeTierHeaderHeight,
}) {
  skillTreeLayoutComputations++;
  final width = math.max(0.0, viewportWidth);
  final byId = <String, Map<String, dynamic>>{
    for (final node in nodes)
      if ((node['id']?.toString() ?? '').isNotEmpty) node['id'].toString(): node,
  };
  final depthCache = <String, int>{};

  int depthOf(Map<String, dynamic> node, Set<String> visiting) {
    final id = node['id']?.toString() ?? '';
    if (depthCache.containsKey(id)) return depthCache[id]!;
    if (!visiting.add(id)) return 0;
    final parentId = (node['parentId'] ?? '').toString();
    final parent = byId[parentId];
    final depth = parent == null ? 0 : depthOf(parent, visiting) + 1;
    visiting.remove(id);
    depthCache[id] = depth;
    return depth;
  }

  final groups = _tierGroups(nodes);
  final usable = math.max(0.0, width - _treePaddingX * 2);
  final positions = <String, Offset>{};
  final heights = <String, double>{};
  final headers = <SkillTreeTierHeader>[];

  if (skillTreeUsesLateral(nodes, width)) {
    final count = groups.length;
    final column = (usable - (count - 1) * _treeLateralGap) / count;
    final nodeWidth = math.min(skillTreeLateralCardMaxWidth, column);
    final nodeHeight = (nodeWidth < skillTreeCompactBelow ? skillTreeCompactCardHeight : skillTreeCardHeight) + math.max(0.0, extraNodeHeight);
    var bottom = _treePaddingY;
    for (var g = 0; g < count; g++) {
      final (tier, members) = groups[g];
      final x = _treePaddingX + g * (column + _treeLateralGap);
      if (tier != null) headers.add((tier: tier, rect: Rect.fromLTWH(x, _treePaddingY, column, headerHeight)));
      var y = _treePaddingY + headerHeight + _treeHeaderGap;
      final ordered = [...members]..sort((a, b) => depthOf(a, <String>{}).compareTo(depthOf(b, <String>{})));
      for (var i = 0; i < ordered.length; i++) {
        if (i > 0) y += _treeRowGap;
        final id = ordered[i]['id'].toString();
        final h = nodeHeight + (extraHeightById[id] ?? 0);
        heights[id] = h;
        positions[id] = Offset(x + (column - nodeWidth) / 2, y);
        y += h;
      }
      bottom = math.max(bottom, y);
    }
    return SkillTreeLayout(
      width: width,
      height: math.max(bottom + _treePaddingY, minHeight).toDouble(),
      nodeWidth: nodeWidth,
      nodeHeight: nodeHeight,
      columns: count,
      positions: positions,
      nodeHeights: heights,
      headers: headers,
      lateral: true,
    );
  }

  // Linhas por (tier, profundidade).
  final rowsByGroup = <List<List<Map<String, dynamic>>>>[];
  var maxCount = 1;
  for (final (_, members) in groups) {
    final byDepth = <int, List<Map<String, dynamic>>>{};
    for (final node in members) {
      byDepth.putIfAbsent(depthOf(node, <String>{}), () => []).add(node);
    }
    final depths = byDepth.keys.toList()..sort();
    rowsByGroup.add([for (final d in depths) byDepth[d]!]);
    for (final level in byDepth.values) {
      maxCount = math.max(maxCount, level.length);
    }
  }

  var fit = 1;
  for (var c = skillTreeMaxColumns; c > 1; c--) {
    if ((usable - (c - 1) * _treeGapX) / c >= skillTreeCardMinWidth) {
      fit = c;
      break;
    }
  }
  final columns = math.min(skillTreeMaxColumns, math.min(maxCount, fit));
  // 1.3.92: com 1 cartão por linha, o cartão usa a largura do conteúdo (até
  // [skillTreeSingleCardMaxWidth]) para as palavras não partirem.
  final maxCard = columns == 1 ? skillTreeSingleCardMaxWidth : skillTreeCardMaxWidth;
  final nodeWidth = math.min(maxCard, (usable - (columns - 1) * _treeGapX) / columns).clamp(0.0, maxCard).toDouble();
  // Altura de sempre; com texto maior, [extraNodeHeight] acompanha o texto.
  final nodeHeight = (nodeWidth < skillTreeCompactBelow ? skillTreeCompactCardHeight : skillTreeCardHeight) + math.max(0.0, extraNodeHeight);

  var y = _treePaddingY;
  for (var g = 0; g < groups.length; g++) {
    final tier = groups[g].$1;
    if (g > 0) y += _treeGroupGap;
    if (tier != null) {
      headers.add((tier: tier, rect: Rect.fromLTWH(_treePaddingX, y, usable, headerHeight)));
      y += headerHeight + _treeHeaderGap;
    }
    final levels = rowsByGroup[g];
    for (var d = 0; d < levels.length; d++) {
      if (d > 0) y += _treeLevelGap;
      final levelNodes = levels[d];
      for (var start = 0; start < levelNodes.length; start += columns) {
        if (start > 0) y += _treeRowGap;
        final row = levelNodes.sublist(start, math.min(start + columns, levelNodes.length));
        final rowWidth = row.length * nodeWidth + (row.length - 1) * _treeGapX;
        final startX = (width - rowWidth) / 2;
        final rowExtra = row.fold<double>(0, (value, node) => math.max(value, extraHeightById[node['id']?.toString() ?? ''] ?? 0));
        for (var i = 0; i < row.length; i++) {
          final id = row[i]['id']?.toString() ?? '';
          final ownExtra = extraHeightById[id] ?? 0;
          heights[id] = nodeHeight + ownExtra;
          positions[id] = Offset(startX + i * (nodeWidth + _treeGapX), y + (rowExtra - ownExtra) / 2);
        }
        y += nodeHeight + rowExtra;
      }
    }
  }

  return SkillTreeLayout(
    width: width,
    height: math.max(y + _treePaddingY, minHeight).toDouble(),
    nodeWidth: nodeWidth,
    nodeHeight: nodeHeight,
    columns: columns,
    positions: positions,
    nodeHeights: heights,
    headers: headers,
  );
}
