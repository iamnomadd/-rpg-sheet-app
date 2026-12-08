part of 'character_share_image.dart';

// 2.0.8 — cartão da imagem da ficha em páginas: a altura cresce com o
// conteúdo (de 2:3 até 9:16) e, acima de 9:16, o conteúdo vai em páginas de
// 9:16 sem cortar um item no meio. As alturas de cada pedaço são medidas
// antes (texto sem a escala do sistema) e cada pedaço ocupa exatamente a sua
// altura, então a página nunca estoura.

const _sharePadH = 18.0;
const _sharePadTop = 16.0;
const _sharePadBottom = 12.0;
const _shareInnerWidth = shareCardWidth - 2 * _sharePadH;
const _shareFooterGap = 8.0;
const _shareSectionGap = 12.0;
const _shareTitleGap = 6.0;
const _shareItemGap = 6.0;
const _shareCellHeight = 30.0;
const _shareSpriteWidth = 140.0;
const _shareSpriteMinHeight = 160.0;
const _shareBarHeight = 14.0;
const _shareAbilityStripe = 3.0;

/// Seções do corpo (na ordem do cartão).
enum _ShareSection { attributes, abilities, conditions }

String _shareSectionTitle(_ShareSection section) => switch (section) {
      _ShareSection.attributes => 'Atributos',
      _ShareSection.abilities => 'Habilidades',
      _ShareSection.conditions => 'Condições',
    };

/// Um item de uma seção (linha de atributos, uma habilidade, linha de
/// condições ou o aviso de vazio), com a sua altura.
typedef _ShareItem = ({_ShareSection section, int index, double height});

/// Um pedaço de uma página: o título da seção (com "(cont.)" quando ela já
/// começou na página anterior) e/ou um item.
typedef _SharePiece = ({_ShareSection section, String? title, _ShareItem item});

/// Página do cartão: os pedaços e a altura da página.
typedef _SharePage = ({double height, List<_SharePiece> pieces});

/// Estilos do cartão (2.0.8: fontes proporcionais à largura de 360).
class _ShareStyles {
  final AbyssPalette p;
  const _ShareStyles(this.p);

  TextStyle text(double size, {Color? color, FontWeight weight = FontWeight.w400}) => TextStyle(fontSize: size, color: color ?? p.cream, fontWeight: weight, height: 1.2);

  /// Nome do personagem: 22, peso 500.
  TextStyle get name => text(22, weight: FontWeight.w500);

  /// Nome pequeno no topo das páginas 2 em diante.
  TextStyle get smallName => text(13, color: p.creamMuted, weight: FontWeight.w500);

  /// "Sistema · Classe · Nível": 13, secundário.
  TextStyle get subtitle => text(13, color: p.creamMuted);

  /// Títulos de seção: 11, dourado, espaçado.
  TextStyle get section => text(11, color: p.gold, weight: FontWeight.w700).copyWith(letterSpacing: 1.2);

  /// Conteúdo: 13; [strong] = peso 500.
  TextStyle content({bool strong = false}) => text(13, weight: strong ? FontWeight.w500 : FontWeight.w400);

  /// Texto secundário do conteúdo: 13, peso normal, cor apagada.
  TextStyle get secondary => text(13, color: p.creamMuted);

  /// Descrição das habilidades: 12, cor apagada.
  TextStyle get description => text(12, color: p.creamMuted);

  /// Rodapé ("Grimório" e "1/2").
  TextStyle get footer => text(10, color: p.goldDim, weight: FontWeight.w700).copyWith(letterSpacing: 1);
}

/// Dados do cartão de uma ficha (listas e medidas), usados para montar as
/// páginas e cada página.
class _ShareData {
  final Character c;
  final RpgSystem system;
  final _ShareStyles s;
  final List<String> resources;
  final ({List<String> shown, int hidden}) attributes;
  final List<ShareAbility> abilities;
  final ({List<String> shown, int hidden}) conditions;
  final double Function(String text, TextStyle style, {double maxWidth, int? maxLines}) measure;

  _ShareData._(this.c, this.system, this.s, this.resources, this.attributes, this.abilities, this.conditions, this.measure);

  factory _ShareData(BuildContext context, Character c, RpgSystem system) {
    final p = AbyssPalette.of(context);
    return _ShareData._(
      c,
      system,
      _ShareStyles(p),
      // 2.0.9: só os recursos do sistema, na ordem dele (como a ficha). As
      // chaves guardadas fora do sistema (ex.: "Vida"/"Energia" de
      // compatibilidade) não entram; sem valor salvo, 0.
      [...system.resources],
      shareCardLimit([
        ...system.attributes.where(c.attributes.containsKey),
        ...c.attributes.keys.where((name) => !system.attributes.contains(name)),
      ], shareCardMaxAttributes),
      shareCardAbilities(c),
      shareCardLimit(c.conditions, shareCardMaxConditions),
      (text, style, {maxWidth = double.infinity, maxLines}) => measuredTextHeight(context, text, style, scaler: TextScaler.noScaling, maxWidth: maxWidth, maxLines: maxLines),
    );
  }

  double line(TextStyle style) => measure('Ág', style, maxLines: 1);

  /// Células de atributos (com o "+N") e de condições (com o "+N").
  int get attributeCells => attributes.shown.length + (attributes.hidden > 0 ? 1 : 0);
  int get conditionCells => conditions.shown.length + (conditions.hidden > 0 ? 1 : 0);

  /// Linha de um recurso: nome e valor, a barra e o espaço em volta.
  double get resourceRowHeight => 4 + line(s.content()) + 3 + _shareBarHeight + 4;

  /// Altura do bloco do personagem 2D + recursos.
  double get spriteRowHeight {
    final column = resources.isEmpty ? line(s.secondary) : resources.length * resourceRowHeight;
    return math.max(_shareSpriteMinHeight, column);
  }

  /// Cabeçalho completo (página 1): nome, subtítulo, personagem e recursos.
  double get headerHeight => line(s.name) + 2 + line(s.subtitle) + 10 + spriteRowHeight;

  /// Cabeçalho das páginas 2 em diante: só o nome pequeno.
  double get smallHeaderHeight => line(s.smallName);

  double get footerHeight => line(s.footer);

  double abilityHeight(ShareAbility a) {
    final first = line(s.content(strong: true));
    final description = a.description;
    if (description == null) return first;
    return first + 2 + measure(description, s.description, maxWidth: _shareInnerWidth - _shareAbilityStripe - 8, maxLines: 2);
  }

  /// Itens de cada seção, na ordem do cartão.
  List<_ShareItem> get items => [
        if (attributeCells == 0)
          (section: _ShareSection.attributes, index: -1, height: line(s.secondary))
        else
          for (var row = 0; row * 3 < attributeCells; row++) (section: _ShareSection.attributes, index: row, height: _shareCellHeight),
        for (var i = 0; i < abilities.length; i++) (section: _ShareSection.abilities, index: i, height: abilityHeight(abilities[i])),
        if (conditionCells == 0)
          (section: _ShareSection.conditions, index: -1, height: measure('Nenhuma condição ativa', s.secondary, maxWidth: _shareInnerWidth))
        else
          for (var row = 0; row * 2 < conditionCells; row++) (section: _ShareSection.conditions, index: row, height: _shareCellHeight),
      ];

  /// Monta as páginas: os itens entram em ordem; o que não cabe vai para a
  /// página seguinte inteiro (nunca cortado), com o título da seção repetido
  /// com "(cont.)".
  List<_SharePage> pages() {
    final chrome = _sharePadTop + _sharePadBottom + _shareFooterGap + footerHeight;
    final limit = shareCardMaxHeight - chrome;
    final titleHeight = line(s.section);
    final pages = <List<_SharePiece>>[[]];
    final used = <double>[headerHeight];
    final started = <_ShareSection>{};
    _ShareSection? current;
    for (final item in items) {
      double cost(bool opensSection) => opensSection ? _shareSectionGap + titleHeight + _shareTitleGap + item.height : _shareItemGap + item.height;
      var opens = current != item.section || pages.last.isEmpty;
      // Página 1 já tem o cabeçalho: o item pode ir para a seguinte mesmo
      // com ela sem itens. Nas outras, o primeiro item sempre entra.
      final hasContent = pages.last.isNotEmpty || pages.length == 1;
      if (used.last + cost(opens) > limit && hasContent) {
        pages.add([]);
        used.add(smallHeaderHeight);
        opens = true;
      }
      final title = !opens
          ? null
          : started.contains(item.section)
              ? '${_shareSectionTitle(item.section)} (cont.)'
              : _shareSectionTitle(item.section);
      pages.last.add((section: item.section, title: title, item: item));
      used.last += cost(opens);
      started.add(item.section);
      current = item.section;
    }
    if (pages.length == 1) {
      final height = (used.single + chrome).ceilToDouble().clamp(shareCardMinHeight, shareCardMaxHeight).toDouble();
      return [(height: height, pieces: pages.single)];
    }
    return [for (final pieces in pages) (height: shareCardMaxHeight, pieces: pieces)];
  }
}

/// 2.0.8: quantas páginas a imagem da ficha tem (1 se cabe em 9:16).
int shareCardPageCount(BuildContext context, Character character, RpgSystem system) => _ShareData(context, character, system).pages().length;

/// 2.0.8: tamanhos lógicos das páginas (largura 360; altura de 540 a 640).
List<Size> shareCardPageSizes(BuildContext context, Character character, RpgSystem system) => [
      for (final page in _ShareData(context, character, system).pages()) Size(shareCardWidth, page.height),
    ];

/// Cartão da ficha para compartilhar como imagem (uma página): na página 1,
/// nome, "Sistema · Classe · Nível N", personagem 2D na pose atual e os
/// recursos; depois atributos, habilidades (com a descrição) e condições,
/// nas cores do tema. Páginas 2 em diante: o nome pequeno no topo. Rodapé:
/// "Grimório" e, com mais de uma página, "1/2"…
class CharacterShareCard extends StatelessWidget {
  final Character character;
  final RpgSystem system;

  /// Página (0 = a primeira).
  final int page;

  const CharacterShareCard({super.key, required this.character, required this.system, this.page = 0});

  @override
  Widget build(BuildContext context) {
    // O cartão é uma imagem de tamanho fixo: o texto não segue a escala do
    // sistema (as medidas usam a mesma escala 1.0).
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Builder(builder: (context) {
        final data = _ShareData(context, character, system);
        final pages = data.pages();
        final index = page.clamp(0, pages.length - 1);
        return _SharePageView(data: data, page: pages[index], index: index, count: pages.length);
      }),
    );
  }
}

class _SharePageView extends StatelessWidget {
  final _ShareData data;
  final _SharePage page;
  final int index;
  final int count;

  const _SharePageView({required this.data, required this.page, required this.index, required this.count});

  @override
  Widget build(BuildContext context) {
    final p = AbyssPalette.of(context);
    final s = data.s;
    final c = data.c;
    final themeId = context.select<AppState, String>((state) => state.themeId);
    final branches = {for (final b in c.skillTreeBranches) b['id']?.toString() ?? '': b};
    final titleHeight = data.line(s.section);

    Widget cell(Widget child) => Container(
          height: _shareCellHeight,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: p.raised, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.goldLine)),
          alignment: Alignment.centerLeft,
          child: child,
        );

    // Números grandes encolhem (fonte menor) dentro de uma largura máxima.
    Widget fitted(Widget child, double maxWidth) => ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: child),
        );

    Widget more(int hidden) => cell(Center(child: Text('+$hidden', style: s.content(strong: true).copyWith(color: p.goldLight))));

    Widget row(List<Widget> cells, int columns) => Row(children: [
          for (var j = 0; j < columns; j++) ...[
            if (j > 0) const SizedBox(width: 6),
            Expanded(child: j < cells.length ? cells[j] : const SizedBox.shrink()),
          ],
        ]);

    List<Widget> attributeRow(int r) {
      final cells = <Widget>[
        for (final name in data.attributes.shown)
          cell(Row(children: [
            Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: s.secondary)),
            const SizedBox(width: 4),
            // 1.3.91: no modo dados, "2d12" (no modo valor, o número).
            fitted(Text(attributeBadgeText(data.system, c.attributes[name] ?? 0), style: s.content(strong: true)), 40),
          ])),
        if (data.attributes.hidden > 0) more(data.attributes.hidden),
      ];
      return cells.skip(r * 3).take(3).toList();
    }

    List<Widget> conditionRow(int r) {
      final cells = <Widget>[
        for (final name in data.conditions.shown)
          cell(Row(children: [
            ConditionIcon(name, size: 16, color: conditionPresetFor(name)?.positive == true ? p.goldLight : p.cream),
            const SizedBox(width: 4),
            Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: s.content())),
          ])),
        if (data.conditions.hidden > 0) more(data.conditions.hidden),
      ];
      return cells.skip(r * 2).take(2).toList();
    }

    // 2.0.7: filete dourado (passiva), na cor do ramo (árvore) ou do tema.
    Color abilityColor(ShareAbility a) {
      if (a.kind == ShareAbilityKind.passive) return p.gold;
      final branch = a.node == null ? null : branches[nodeBranchId(a.node!)];
      return branch == null ? Theme.of(context).colorScheme.primary : branchColor(branch);
    }

    Widget ability(ShareAbility a) => Row(
          key: ValueKey('share-ability-${a.name}'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(key: ValueKey('share-ability-stripe-${a.name}'), width: _shareAbilityStripe, color: abilityColor(a)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: a.name, style: s.content(strong: true)),
                    if (a.detail.isNotEmpty) TextSpan(text: ' · ${a.detail}', style: s.secondary),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (a.description case final description?) ...[
                  const SizedBox(height: 2),
                  Text(description, key: ValueKey('share-ability-description-${a.name}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: s.description),
                ],
              ]),
            ),
          ],
        );

    Widget item(_ShareItem item) => switch (item.section) {
          _ShareSection.attributes when item.index < 0 => Text('Sem atributos', style: s.secondary),
          _ShareSection.attributes => row(attributeRow(item.index), 3),
          _ShareSection.abilities => ability(data.abilities[item.index]),
          _ShareSection.conditions when item.index < 0 => Text('Nenhuma condição ativa', style: s.secondary),
          _ShareSection.conditions => row(conditionRow(item.index), 2),
        };

    final header = index == 0
        ? <Widget>[
            Text(c.name.isEmpty ? 'Personagem' : c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: s.name),
            const SizedBox(height: 2),
            Text(shareCardSubtitle(c, data.system), key: const ValueKey('share-subtitle'), maxLines: 1, overflow: TextOverflow.ellipsis, style: s.subtitle),
            const SizedBox(height: 10),
            SizedBox(
              height: data.spriteRowHeight,
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  width: _shareSpriteWidth,
                  // Com muitos recursos o bloco cresce; o personagem fica no
                  // tamanho de sempre, embaixo.
                  alignment: Alignment.bottomCenter,
                  decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.goldLine)),
                  padding: const EdgeInsets.all(8),
                  child: SizedBox(height: _shareSpriteMinHeight - 16, child: _ShareSprite(character: c, themeId: themeId)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (data.resources.isEmpty) Text('Sem recursos', style: s.secondary),
                    // 2.0.8: todos os recursos (sem "+N").
                    for (final name in data.resources)
                      SizedBox(
                        key: ValueKey('share-resource-$name'),
                        height: data.resourceRowHeight,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Row(children: [
                              Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: s.content(strong: true))),
                              const SizedBox(width: 6),
                              fitted(Text('${c.resourceValues[name] ?? 0} / ${c.resourceMaxValues[name] ?? 0}', style: s.content(strong: true)), 80),
                            ]),
                            const SizedBox(height: 3),
                            AbyssResourceBar(
                              value: (c.resourceMaxValues[name] ?? 0) <= 0 ? 0 : ((c.resourceValues[name] ?? 0) / c.resourceMaxValues[name]!).clamp(0.0, 1.0),
                              secondary: name.toLowerCase() != 'vida',
                              colors: abyssResourceBarColors(name),
                            ),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
          ]
        : <Widget>[
            Text(c.name.isEmpty ? 'Personagem' : c.name, key: const ValueKey('share-small-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: s.smallName),
          ];

    final body = <Widget>[];
    for (var i = 0; i < page.pieces.length; i++) {
      final piece = page.pieces[i];
      if (piece.title != null) {
        body
          ..add(const SizedBox(height: _shareSectionGap))
          ..add(SizedBox(
            height: titleHeight,
            child: Text(piece.title!.toUpperCase(), key: ValueKey('share-section-${piece.section.name}-$index'), maxLines: 1, style: s.section),
          ))
          ..add(const SizedBox(height: _shareTitleGap));
      } else {
        body.add(const SizedBox(height: _shareItemGap));
      }
      body.add(SizedBox(height: piece.item.height, child: item(piece.item)));
    }

    return SizedBox(
      key: ValueKey(index == 0 ? 'share-card' : 'share-card-page-${index + 1}'),
      width: shareCardWidth,
      height: page.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.gold, width: 1.5),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [p.backgroundTop, p.backgroundMiddle, p.backgroundBottom],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(_sharePadH, _sharePadTop, _sharePadH, _sharePadBottom),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ...header,
            ...body,
            const Spacer(),
            const SizedBox(height: _shareFooterGap),
            SizedBox(
              height: data.footerHeight,
              child: Row(children: [
                if (count > 1) Text('${index + 1}/$count', key: const ValueKey('share-page-number'), style: s.footer),
                const Spacer(),
                Text('Grimório', style: s.footer),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
