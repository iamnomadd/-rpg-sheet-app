part of 'character_share_image.dart';

// 2.0.8 — cartão da imagem da ficha em páginas: a altura cresce com o
// conteúdo (de 2:3 até 9:16) e, acima de 9:16, o conteúdo vai em páginas de
// 9:16 sem cortar um item no meio. As alturas de cada pedaço são medidas
// antes (texto sem a escala do sistema) e cada pedaço ocupa exatamente a sua
// altura, então a página nunca estoura.

// 2.7.0 — o cartão virou uma carta de tarô (mesmo tamanho de exportação):
// selo do topo com o nível em algarismos romanos, faixa do nome (fonte dos
// títulos, espaçada) com "Sistema · Raça" embaixo, a arte central (personagem
// 2D do tema ou imagem própria) com halo suave e o selo de categoria
// "Classe · Nível N" na base da arte; recursos em barras sem borda (ponto
// lateral, nome à esquerda e valor à direita); ATRIBUTOS em grade de 3
// colunas (arte, dado e nome); HABILIDADES com nome + custo/tipo e o filete,
// sem descrição; rodapé com as condições ativas (ou "Nenhuma condição ativa")
// à esquerda e "Grimório" à direita. Habilidades que não cabem na carta viram
// "+N" (nada é cortado).

/// Margem do fundo até a moldura da carta.
const _shareFrameMargin = 6.0;

/// Folga de cima: metade do selo fica acima da moldura.
const _shareSealTop = kTarotSealSize / 2;
const _sharePadH = _shareFrameMargin + 16.0;
const _sharePadTop = _shareFrameMargin + _shareSealTop + kTarotSealSize / 2 + 8;
const _sharePadBottom = _shareFrameMargin + 12.0;
const _shareInnerWidth = shareCardWidth - 2 * _sharePadH;
const _shareFooterGap = 8.0;
const _shareSectionGap = 12.0;
const _shareTitleGap = 6.0;
const _shareItemGap = 6.0;
const _shareCellHeight = 40.0;

/// Altura da área da arte (personagem + halo + selo de categoria na base).
const _shareArtHeight = 132.0;
const _shareSpriteHeight = 108.0;
const _shareBarHeight = 14.0;
const _shareAbilityStripe = 3.0;

/// "Sistema · Raça" (sem um deles, só o outro).
String shareCardTagline(Character c, RpgSystem system) => [
      if (system.name.trim().isNotEmpty) system.name.trim(),
      if (c.race.trim().isNotEmpty) c.race.trim(),
    ].join(' · ');

/// Selo de categoria da arte: "Classe · Nível N" (sem classe, "Nível N").
String shareCardCategory(Character c) => [
      if (c.className.trim().isNotEmpty) c.className.trim(),
      'Nível ${c.level}',
    ].join(' · ');

/// Rodapé: as condições ativas (as primeiras [shareCardMaxConditions] e "+N")
/// ou "Nenhuma condição ativa".
String shareCardConditionsText(Character c) {
  if (c.conditions.isEmpty) return 'Nenhuma condição ativa';
  final limited = shareCardLimit(c.conditions, shareCardMaxConditions);
  return [...limited.shown, if (limited.hidden > 0) '+${limited.hidden}'].join(' · ');
}

/// Seções do corpo (na ordem do cartão).
enum _ShareSection { resources, attributes, abilities }

String _shareSectionTitle(_ShareSection section) => switch (section) {
      _ShareSection.resources => '',
      _ShareSection.attributes => 'Atributos',
      _ShareSection.abilities => 'Habilidades',
    };

/// Um item de uma seção (linha de atributos, uma habilidade, o "+N" das
/// habilidades — índice -2 — ou o aviso de vazio), com a sua altura.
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

  /// Nome do personagem: 20, fonte dos títulos, espaçado.
  TextStyle get name => text(20, weight: FontWeight.w700).copyWith(fontFamily: abyssTitleFontFamily, letterSpacing: 1.2);

  /// Nome pequeno no topo das páginas 2 em diante.
  TextStyle get smallName => text(13, color: p.creamMuted, weight: FontWeight.w500);

  /// "Sistema · Raça": 13, secundário.
  TextStyle get subtitle => text(13, color: p.creamMuted);

  /// Selo de categoria ("Classe · Nível N"): 12, goldLight.
  TextStyle get category => text(12, color: p.goldLight, weight: FontWeight.w700);

  /// Nome do atributo na grade: 11, secundário.
  TextStyle get attributeName => text(11, color: p.creamMuted);

  /// Títulos de seção: 11, dourado, espaçado.
  TextStyle get section => text(11, color: p.gold, weight: FontWeight.w700).copyWith(letterSpacing: 1.2);

  /// Conteúdo: 13; [strong] = peso 500.
  TextStyle content({bool strong = false}) => text(13, weight: strong ? FontWeight.w500 : FontWeight.w400);

  /// Texto secundário do conteúdo: 13, peso normal, cor apagada.
  TextStyle get secondary => text(13, color: p.creamMuted);

  /// Rodapé ("Grimório" e "1/2").
  TextStyle get footer => text(10, color: p.goldDim, weight: FontWeight.w700).copyWith(letterSpacing: 1);

  /// Condições do rodapé: 11, secundário.
  TextStyle get footerConditions => text(11, color: p.creamMuted);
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
  final double Function(String text, TextStyle style, {double maxWidth, int? maxLines}) measure;

  _ShareData._(this.c, this.system, this.s, this.resources, this.attributes, this.abilities, this.measure);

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
      (text, style, {maxWidth = double.infinity, maxLines}) => measuredTextHeight(context, text, style, scaler: TextScaler.noScaling, maxWidth: maxWidth, maxLines: maxLines),
    );
  }

  double line(TextStyle style) => measure('Ág', style, maxLines: 1);

  /// Células de atributos (com o "+N").
  int get attributeCells => attributes.shown.length + (attributes.hidden > 0 ? 1 : 0);

  /// Linha de um recurso: nome e valor, a barra e o espaço em volta.
  double get resourceRowHeight => 4 + line(s.content()) + 3 + _shareBarHeight + 4;

  /// Altura dos recursos (sem título; seguem a arte e podem passar para a
  /// página seguinte, inteiros, quando são muitos).
  double get resourcesHeight => _shareItemGap + (resources.isEmpty ? line(s.secondary) : resourceRows * resourceRowHeight);

  /// Recursos em 2 colunas a partir de 3 (1 coluna com 1 ou 2).
  int get resourceColumns => resources.length > 2 ? 2 : 1;
  int get resourceRows => (resources.length + resourceColumns - 1) ~/ resourceColumns;

  String get tagline => shareCardTagline(c, system);

  /// Faixa do nome (texto + 8 em cima e embaixo).
  double get nameBandHeight => line(s.name) + 16;

  /// Cabeçalho completo (página 1): faixa do nome, "Sistema · Raça" e a arte
  /// (com o selo de categoria).
  double get headerHeight => nameBandHeight + (tagline.isEmpty ? 0 : 4 + line(s.subtitle)) + 8 + _shareArtHeight;

  /// Cabeçalho das páginas 2 em diante: só o nome pequeno.
  double get smallHeaderHeight => line(s.smallName);

  double get footerHeight => math.max(line(s.footer), line(s.footerConditions));

  /// Uma habilidade: só a linha do nome + custo/tipo (sem descrição).
  double get abilityHeight => line(s.content(strong: true));

  double get _chrome => _sharePadTop + _sharePadBottom + _shareFooterGap + footerHeight;

  /// Quantas habilidades aparecem: as que cabem na carta junto com o
  /// cabeçalho e os atributos; as outras viram "+N" (no lugar da última).
  int get shownAbilities {
    if (abilities.isEmpty) return 0;
    final title = _shareSectionGap + line(s.section) + _shareTitleGap;
    final attributeRows = attributeCells == 0 ? line(s.secondary) : ((attributeCells + 2) ~/ 3) * (_shareCellHeight + _shareItemGap) - _shareItemGap;
    var free = shareCardMaxHeight - _chrome - headerHeight - resourcesHeight - title - attributeRows - title;
    var fit = 0;
    while (fit < abilities.length && free >= (fit == 0 ? 0 : _shareItemGap) + abilityHeight) {
      free -= (fit == 0 ? 0 : _shareItemGap) + abilityHeight;
      fit++;
    }
    if (fit >= abilities.length) return abilities.length;
    return math.max(0, fit - 1);
  }

  /// Habilidades fora da carta ("+N").
  int get hiddenAbilities => abilities.length - shownAbilities;

  /// Itens de cada seção, na ordem do cartão.
  List<_ShareItem> get items {
    final shown = shownAbilities;
    return [
      if (resources.isEmpty)
        (section: _ShareSection.resources, index: -1, height: line(s.secondary))
      else
        for (var row = 0; row < resourceRows; row++) (section: _ShareSection.resources, index: row, height: resourceRowHeight),
      if (attributeCells == 0)
        (section: _ShareSection.attributes, index: -1, height: line(s.secondary))
      else
        for (var row = 0; row * 3 < attributeCells; row++) (section: _ShareSection.attributes, index: row, height: _shareCellHeight),
      for (var i = 0; i < shown; i++) (section: _ShareSection.abilities, index: i, height: abilityHeight),
      if (shown < abilities.length) (section: _ShareSection.abilities, index: -2, height: abilityHeight),
    ];
  }

  /// Monta as páginas: os itens entram em ordem; o que não cabe vai para a
  /// página seguinte inteiro (nunca cortado), com o título da seção repetido
  /// com "(cont.)".
  List<_SharePage> pages() {
    final chrome = _chrome;
    final limit = shareCardMaxHeight - chrome;
    final titleHeight = line(s.section);
    final pages = <List<_SharePiece>>[[]];
    final used = <double>[headerHeight];
    final started = <_ShareSection>{};
    _ShareSection? current;
    for (final item in items) {
      final resource = item.section == _ShareSection.resources;
      // Recursos: sem título; só o espaço antes do primeiro da página.
      double cost(bool opensSection) => resource
          ? (opensSection ? _shareItemGap : 0) + item.height
          : opensSection
              ? _shareSectionGap + titleHeight + _shareTitleGap + item.height
              : _shareItemGap + item.height;
      var opens = current != item.section || pages.last.isEmpty;
      // Página 1 já tem o cabeçalho: o item pode ir para a seguinte mesmo
      // com ela sem itens. Nas outras, o primeiro item sempre entra.
      final hasContent = pages.last.isNotEmpty || pages.length == 1;
      if (used.last + cost(opens) > limit && hasContent) {
        pages.add([]);
        used.add(smallHeaderHeight);
        opens = true;
      }
      final title = !opens || resource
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
    final accent = p.gold;

    // Números grandes encolhem (fonte menor) dentro de uma largura máxima.
    Widget fitted(Widget child, double maxWidth, {Alignment alignment = Alignment.centerRight}) => ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child),
        );

    Widget cell(Widget child) => Container(
          height: _shareCellHeight,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: ShapeDecoration(color: accent.withValues(alpha: .06), shape: abyssBadgeShape(p, color: p.goldLine)),
          alignment: Alignment.center,
          child: child,
        );

    Widget row(List<Widget> cells, int columns) => Row(children: [
          for (var j = 0; j < columns; j++) ...[
            if (j > 0) const SizedBox(width: 6),
            Expanded(child: j < cells.length ? cells[j] : const SizedBox.shrink()),
          ],
        ]);

    // Grade dos atributos: arte, dado/valor e nome.
    List<Widget> attributeRow(int r) {
      final cells = <Widget>[
        for (final name in data.attributes.shown)
          cell(Column(
            key: ValueKey('share-attribute-$name'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                AttributeArtIcon(name, size: 18),
                const SizedBox(width: 4),
                // 1.3.91: no modo dados, "2d12" (no modo valor, o número).
                fitted(Text(attributeBadgeText(data.system, c.attributes[name] ?? 0), style: s.content(strong: true)), 52, alignment: Alignment.center),
              ]),
              const SizedBox(height: 2),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: s.attributeName),
            ],
          )),
        if (data.attributes.hidden > 0) cell(Text('+${data.attributes.hidden}', style: s.content(strong: true).copyWith(color: p.goldLight))),
      ];
      return cells.skip(r * 3).take(3).toList();
    }

    // 2.0.7: filete dourado (passiva), na cor do ramo (árvore) ou do tema.
    Color abilityColor(ShareAbility a) {
      if (a.kind == ShareAbilityKind.passive) return p.gold;
      final branch = a.node == null ? null : branches[nodeBranchId(a.node!)];
      return branch == null ? Theme.of(context).colorScheme.primary : branchColor(branch);
    }

    // 2.7.0: nome + custo/tipo com o filete, sem a descrição.
    Widget ability(ShareAbility a) => Row(
          key: ValueKey('share-ability-${a.name}'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(key: ValueKey('share-ability-stripe-${a.name}'), width: _shareAbilityStripe, color: abilityColor(a)),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: a.name, style: s.content(strong: true)),
                  if (a.detail.isNotEmpty) TextSpan(text: ' · ${a.detail}', style: s.secondary),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );

    // Recurso: barra sem borda com o ponto lateral, nome à esquerda e valor à direita.
    Widget resourceRow(String name) => SizedBox(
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
        );

    Widget item(_ShareItem item) => switch (item.section) {
          _ShareSection.resources when item.index < 0 => Text('Sem recursos', style: s.secondary),
          _ShareSection.resources => Row(children: [
              for (var j = 0; j < data.resourceColumns; j++) ...[
                if (j > 0) const SizedBox(width: 14),
                Expanded(
                  child: item.index * data.resourceColumns + j < data.resources.length ? resourceRow(data.resources[item.index * data.resourceColumns + j]) : const SizedBox.shrink(),
                ),
              ],
            ]),
          _ShareSection.attributes when item.index < 0 => Text('Sem atributos', style: s.secondary),
          _ShareSection.attributes => row(attributeRow(item.index), 3),
          _ShareSection.abilities when item.index == -2 => Padding(
              padding: const EdgeInsets.only(left: _shareAbilityStripe + 8),
              child: Text('+${data.hiddenAbilities}', key: const ValueKey('share-abilities-more'), maxLines: 1, style: s.content(strong: true).copyWith(color: p.goldLight)),
            ),
          _ShareSection.abilities => ability(data.abilities[item.index]),
        };

    final header = index == 0
        ? <Widget>[
            // Faixa do nome.
            Container(
              key: const ValueKey('share-name-band'),
              height: data.nameBandHeight,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .06),
                border: Border.symmetric(horizontal: BorderSide(color: accent.withValues(alpha: .45))),
              ),
              child: Text(c.name.isEmpty ? 'Personagem' : c.name, key: const ValueKey('share-name'), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: s.name),
            ),
            if (data.tagline.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(data.tagline, key: const ValueKey('share-subtitle'), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: s.subtitle),
            ],
            const SizedBox(height: 8),
            // Arte central com halo e o selo de categoria na base.
            SizedBox(
              key: const ValueKey('share-art'),
              height: _shareArtHeight,
              child: Stack(alignment: Alignment.bottomCenter, children: [
                Positioned.fill(
                  child: DecoratedBox(
                    key: const ValueKey('share-art-halo'),
                    decoration: BoxDecoration(
                      gradient: RadialGradient(radius: .6, colors: [accent.withValues(alpha: .22), accent.withValues(alpha: 0)]),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 14,
                  height: _shareSpriteHeight,
                  child: Center(child: SizedBox(width: characterSpriteAreaWidth * _shareSpriteHeight / characterSpriteAreaHeight, child: _ShareSprite(character: c, themeId: themeId))),
                ),
                Positioned(
                  bottom: 0,
                  child: Container(
                    key: const ValueKey('share-category'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: ShapeDecoration(color: Color.alphaBlend(accent.withValues(alpha: .10), p.raised), shape: abyssBadgeShape(p, color: accent)),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: _shareInnerWidth - 40),
                      child: Text(shareCardCategory(c), maxLines: 1, overflow: TextOverflow.ellipsis, style: s.category),
                    ),
                  ),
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
      } else if (piece.section != _ShareSection.resources || i == 0 || page.pieces[i - 1].section != _ShareSection.resources) {
        body.add(const SizedBox(height: _shareItemGap));
      }
      body.add(SizedBox(height: piece.item.height, child: item(piece.item)));
    }

    // Selo do topo: o nível em algarismos romanos (encolhe se for longo).
    final seal = Container(
      key: const ValueKey('share-seal'),
      width: kTarotSealSize,
      height: kTarotSealSize,
      padding: const EdgeInsets.all(6),
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: p.raised, border: Border.all(color: accent, width: 1.5)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          tarotRoman(c.level),
          key: const ValueKey('share-seal-level'),
          maxLines: 1,
          style: TextStyle(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, fontSize: 14, height: 1, color: accent),
        ),
      ),
    );

    return SizedBox(
      key: ValueKey(index == 0 ? 'share-card' : 'share-card-page-${index + 1}'),
      width: shareCardWidth,
      height: page.height,
      child: DecoratedBox(
        // Fundo da imagem (sem transparência atrás da carta).
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [p.backgroundTop, p.backgroundMiddle, p.backgroundBottom],
          ),
        ),
        child: Stack(children: [
          Positioned.fill(
            left: _shareFrameMargin,
            right: _shareFrameMargin,
            bottom: _shareFrameMargin,
            top: _shareFrameMargin + _shareSealTop,
            child: CustomPaint(key: const ValueKey('share-frame'), painter: TarotFramePainter(color: accent, fill: p.raised)),
          ),
          Positioned(top: _shareFrameMargin, left: 0, right: 0, child: Center(child: seal)),
          Padding(
            padding: const EdgeInsets.fromLTRB(_sharePadH, _sharePadTop, _sharePadH, _sharePadBottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ...header,
              ...body,
              const Spacer(),
              const SizedBox(height: _shareFooterGap),
              SizedBox(
                height: data.footerHeight,
                child: Row(children: [
                  // Condições ativas só na primeira página.
                  Expanded(
                    child: index > 0
                        ? const SizedBox.shrink()
                        : Text(
                            shareCardConditionsText(c),
                            key: const ValueKey('share-conditions'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: s.footerConditions,
                          ),
                  ),
                  const SizedBox(width: 8),
                  if (count > 1) ...[
                    Text('${index + 1}/$count', key: const ValueKey('share-page-number'), style: s.footer),
                    const SizedBox(width: 8),
                  ],
                  Text('Grimório', style: s.footer),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
