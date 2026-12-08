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

/// 2.0.5: selo do tier do cartão: o `level` do nó em romano. Nós com
/// statBonus (Pirata) não têm selo: usam os marcadores do aprimoramento.
String? skillNodeSealText(Map<String, dynamic> node) {
  if (nodeHasStatBonus(node)) return null;
  final level = (node['level'] as num?)?.toInt();
  return level == null || level < 1 ? null : skillTreeRoman(level);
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

  const SkillTreeLayout({
    required this.width,
    required this.height,
    required this.nodeWidth,
    required this.nodeHeight,
    required this.columns,
    required this.positions,
    this.nodeHeights = const {},
  });

  /// Cartão estreito: versão compacta, sem o botão de cadeado.
  bool get compact => nodeWidth < skillTreeCompactBelow;
}

const skillTreeMaxColumns = 4;
const skillTreeCardMinWidth = 72.0;
const skillTreeCardMaxWidth = 154.0;

/// Largura máxima do cartão quando há 1 por linha (1.3.92).
const skillTreeSingleCardMaxWidth = 420.0;
const skillTreeCompactBelow = 120.0;
// 2.0.5: cartões mais baixos (menos espaço vertical por dentro); a medição
// do texto ([textGrowth]) continua fazendo o cartão crescer quando falta.
const skillTreeCardHeight = 80.0;
const skillTreeCompactCardHeight = 104.0;
const _skillNodePadTop = 6.0;
const _skillNodePadBottom = 6.0;
const _skillNodeMedallion = 38.0;
const _skillNodeCompactMedallion = 26.0;
const _skillNodeDot = 7.0;
const _skillNodeButton = 40.0;
/// Altura útil da coluna de texto do cartão normal: [skillTreeCardHeight]
/// menos o padding vertical.
const _normalCardTextHeight = skillTreeCardHeight - _skillNodePadTop - _skillNodePadBottom;
const _treePaddingX = 16.0;
const _treePaddingY = 24.0;
const _treeGapX = 10.0;
const _treeRowGap = 14.0;
const _treeLevelGap = 52.0;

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
}) {
  _watchSystemFonts();
  final key = <Object?>[
    viewportWidth,
    extraNodeHeight,
    minHeight,
    for (final node in nodes) ...[node['id']?.toString(), node['parentId']?.toString(), node['branchId']?.toString(), node['name']?.toString()],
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
  final layout = computeSkillTreeLayout(nodes, viewportWidth, extraNodeHeight: extraNodeHeight, extraHeightById: extraHeightById, minHeight: minHeight);
  _layoutCache.add((key, layout));
  if (_layoutCache.length > _layoutCacheMax) _layoutCache.removeAt(0);
  return layout;
}

/// Layout da árvore para a largura disponível: nunca passa da largura, no
/// máximo [skillTreeMaxColumns] cartões lado a lado; nós a mais de um mesmo
/// nível descem para a linha seguinte (cada linha centralizada). A profundidade
/// vem de `parentId` (ciclo ou pai inexistente contam como raiz). Com
/// [extraHeightById] (Façanha/Lenda), a linha cresce o do maior cartão e os
/// menores ficam centralizados nela.
SkillTreeLayout computeSkillTreeLayout(
  List<Map<String, dynamic>> nodes,
  double viewportWidth, {
  double extraNodeHeight = 0,
  Map<String, double> extraHeightById = const {},
  double minHeight = 250,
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

  final levels = <int, List<Map<String, dynamic>>>{};
  for (final node in nodes) {
    final depth = depthOf(node, <String>{});
    levels.putIfAbsent(depth, () => []).add(node);
  }
  final maxCount = levels.values.fold<int>(1, (value, level) => math.max(value, level.length));

  final usable = math.max(0.0, width - _treePaddingX * 2);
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

  final positions = <String, Offset>{};
  final heights = <String, double>{};
  var y = _treePaddingY;
  final depths = levels.keys.toList()..sort();
  for (var d = 0; d < depths.length; d++) {
    if (d > 0) y += _treeLevelGap;
    final levelNodes = levels[depths[d]]!;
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

  return SkillTreeLayout(
    width: width,
    height: math.max(y + _treePaddingY, minHeight).toDouble(),
    nodeWidth: nodeWidth,
    nodeHeight: nodeHeight,
    columns: columns,
    positions: positions,
    nodeHeights: heights,
  );
}
