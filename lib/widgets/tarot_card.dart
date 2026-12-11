// 2.6.0 — carta de tarô: a apresentação única dos detalhes (item, habilidade
// e nó da árvore) e de todos os Codex. O conteúdo não muda; só a moldura:
//   - moldura dupla (linha externa e interna) no destaque cheio (tema ou
//     ramo) e um ✦ pequeno em cada canto;
//   - entalhe no centro da borda de cima com um selo ([TarotSeal]);
//   - arte central grande com halo suave (área de proporção fixa);
//   - selo de categoria embaixo da arte (estilo dos selos: fundo 10%, borda
//     fina, texto goldLight) e faixa do nome na fonte dos títulos;
//   - dentro, o conteúdo de cada tela (tabela de atributos, descrição...).
// As ações ficam FORA da carta, embaixo ([TarotDialog]). A largura é a do
// diálogo (16 px de margem no celular, até 560 em tela larga); a altura vem do
// conteúdo e, se passar da tela, o diálogo inteiro (carta + ações) rola, sem
// rolagem interna na carta. Ao abrir, a carta vira (~250 ms), sem animação com
// "reduzir movimento".
// 2.7.0: "Fechar" em todas as cartas, sempre no mesmo lugar (centralizado,
// embaixo das ações, ~130 px), sem X no topo; tocar fora continua fechando.
// Atrás da carta, o escurecimento de 70% de todos os diálogos
// ([kAbyssDialogBarrierColor]) e um desfoque leve ([kTarotBackdropBlur]) só
// enquanto ela está aberta; com "reduzir movimento", só o escurecimento.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app/abyss_theme.dart';
import 'detail_panel.dart';
import 'keyboard_form.dart';
import 'short_buttons.dart';

/// Margem do diálogo da carta: 16 px nas laterais (no celular).
const kTarotInsetPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 24);

/// Largura máxima da carta em tela larga.
const double kTarotMaxWidth = 560;

/// Proporção fixa da área da arte (largura / altura), igual em todas as cartas.
const double kTarotArtAspectRatio = 2.4;

/// Duração da virada ao abrir.
const Duration kTarotFlipDuration = Duration(milliseconds: 250);

/// Diâmetro do selo do entalhe (no topo da carta).
const double kTarotSealSize = 40;

/// 2.7.0 — largura do botão "Fechar" (centralizado embaixo das ações).
/// 2.9.0: a mínima dos botões curtos (112).
const double kTarotCloseWidth = kShortButtonMinWidth;

/// 2.7.0 — desfoque (sigma) do fundo atrás das cartas e dos Codex.
const double kTarotBackdropBlur = 3;

/// Algarismo romano (1 a 3999) do tier do nó.
String tarotRoman(int value) {
  if (value <= 0) return '·';
  const table = [(1000, 'M'), (900, 'CM'), (500, 'D'), (400, 'CD'), (100, 'C'), (90, 'XC'), (50, 'L'), (40, 'XL'), (10, 'X'), (9, 'IX'), (5, 'V'), (4, 'IV'), (1, 'I')];
  var n = math.min(value, 3999);
  final out = StringBuffer();
  for (final (v, s) in table) {
    while (n >= v) {
      out.write(s);
      n -= v;
    }
  }
  return out.toString();
}

/// Tipo do selo do entalhe.
enum TarotSealKind { tier, star, sword, backpack, codex, pencil, bolt }

/// Selo do entalhe: algarismo romano do tier (nó da árvore), estrela
/// (habilidade fora da árvore), espada (arma), mochila (item comum) ou o
/// ícone do Codex (o mesmo do botão).
class TarotSeal {
  final TarotSealKind kind;
  final int tier;
  const TarotSeal._(this.kind, [this.tier = 0]);
  const TarotSeal.tier(int value) : this._(TarotSealKind.tier, value);
  static const star = TarotSeal._(TarotSealKind.star);
  static const sword = TarotSeal._(TarotSealKind.sword);
  static const backpack = TarotSeal._(TarotSealKind.backpack);
  static const codex = TarotSeal._(TarotSealKind.codex);

  /// 2.7.0 — lápis (edição dos dados do personagem).
  static const pencil = TarotSeal._(TarotSealKind.pencil);

  /// 2.10.0 — raio (Codex da aba Habilidades).
  static const bolt = TarotSeal._(TarotSealKind.bolt);

  /// Ícone do Codex (o do botão "Codex").
  static const codexIcon = Icons.menu_book_outlined;

  Widget build(BuildContext context, Color color) {
    final icon = IconThemeData(color: color, size: 20);
    return switch (kind) {
      TarotSealKind.tier => Text(
          tarotRoman(tier),
          key: const ValueKey('tarot-seal-tier'),
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: TextStyle(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, fontSize: 14, height: 1, color: color),
        ),
      TarotSealKind.star => Icon(Icons.star_rounded, key: const ValueKey('tarot-seal-star'), color: color, size: 20),
      TarotSealKind.sword => IconTheme(data: icon, child: const DetailSwordIcon(key: ValueKey('tarot-seal-sword'))),
      TarotSealKind.backpack => Icon(Icons.backpack_outlined, key: const ValueKey('tarot-seal-backpack'), color: color, size: 20),
      TarotSealKind.codex => Icon(codexIcon, key: const ValueKey('tarot-seal-codex'), color: color, size: 20),
      TarotSealKind.pencil => Icon(Icons.edit_outlined, key: const ValueKey('tarot-seal-pencil'), color: color, size: 20),
      TarotSealKind.bolt => Icon(Icons.bolt, key: const ValueKey('tarot-seal-bolt'), color: color, size: 20),
    };
  }
}

/// A carta (só a moldura e as peças fixas; o conteúdo vem em [children]).
class TarotCard extends StatelessWidget {
  final TarotSeal seal;

  /// Destaque da moldura, dos cantos e do selo (tema ou ramo); sem ele, o
  /// destaque do tema.
  final Color? accent;

  /// Arte central (a que o app já usa); sem ela, a carta não tem a área da arte.
  final Widget? art;

  /// Chave da área da arte (com o halo).
  final Key? artKey;

  /// Selo de categoria embaixo da arte (ex.: "Arma", "Nível 2 · Ataque").
  final String? category;
  final Key? categoryKey;
  final Key? categoryTextKey;

  /// Nome na faixa (fonte dos títulos).
  final String title;
  final Key? titleKey;

  /// Linha pequena abaixo do nome (ex.: "Ramo: X").
  final Widget? subtitle;

  /// Ícone pequeno à direita da faixa do nome (ex.: o estado do nó).
  final Widget? titleTrailing;

  final List<Widget> children;

  const TarotCard({
    super.key,
    required this.seal,
    required this.title,
    this.accent,
    this.art,
    this.artKey,
    this.category,
    this.categoryKey,
    this.categoryTextKey,
    this.titleKey,
    this.subtitle,
    this.titleTrailing,
    this.children = const [],
  });

  /// Folga de cima: metade do selo fica acima da moldura.
  static const double _top = kTarotSealSize / 2;

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final color = accent ?? palette.gold;
    final theme = Theme.of(context);
    final form = TarotFormScope.maybeOf(context);
    final corner = TextStyle(color: color, fontSize: 12, height: 1);
    Widget star(String key) => ExcludeSemantics(child: Text('✦', key: ValueKey('tarot-corner-$key'), textScaler: TextScaler.noScaling, style: corner));
    final titleStyle = (theme.textTheme.titleLarge ?? const TextStyle()).copyWith(
      fontFamily: abyssTitleFontFamily,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.2,
      color: palette.cream,
    );
    return Stack(
      key: const ValueKey('tarot-card'),
      children: [
        Positioned.fill(
          top: _top,
          child: CustomPaint(key: const ValueKey('tarot-frame'), painter: TarotFramePainter(color: color, fill: palette.overlay)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, _top + kTarotSealSize / 2 + 14, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (art != null) ...[
              AspectRatio(
                key: const ValueKey('tarot-art-area'),
                aspectRatio: kTarotArtAspectRatio,
                child: Center(
                  child: Container(
                    key: artKey,
                    width: 112,
                    height: 112,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [color.withValues(alpha: .24), color.withValues(alpha: 0)]),
                    ),
                    child: art,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (category != null) ...[
              Center(
                child: Container(
                  key: categoryKey ?? const ValueKey('tarot-category'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: ShapeDecoration(color: color.withValues(alpha: .10), shape: abyssBadgeShape(palette, color: color)),
                  child: Text(category!, key: categoryTextKey, textAlign: TextAlign.center, style: theme.textTheme.labelMedium?.copyWith(color: palette.goldLight, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 12),
            ],
            // Faixa do nome.
            Container(
              key: const ValueKey('tarot-name-band'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: .06),
                border: Border.symmetric(horizontal: BorderSide(color: color.withValues(alpha: .45))),
              ),
              child: Row(children: [
                if (titleTrailing != null) const SizedBox(width: 24),
                Expanded(
                  child: Column(children: [
                    Text(title, key: titleKey, textAlign: TextAlign.center, style: titleStyle),
                    if (subtitle != null) ...[const SizedBox(height: 2), subtitle!],
                  ]),
                ),
                if (titleTrailing != null) SizedBox(width: 24, child: Center(child: titleTrailing)),
              ]),
            ),
            if (form != null && children.isNotEmpty) ...[
              // 2.8.0: formulário — 4 + 10 (folga do topo da rolagem) = os
              // mesmos 14 px; com o teclado aberto só os campos rolam.
              const SizedBox(height: 14 - kKeyboardFormTopPadding),
              // A mesma árvore com e sem teclado (o campo não perde o foco):
              // flex 0 sem teclado (altura do conteúdo) e 1 com ele.
              Flexible(
                key: const ValueKey('tarot-form-fields'),
                flex: form.keyboardOpen ? 1 : 0,
                child: KeyboardFormContent(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
              ),
            ] else ...[
              if (children.isNotEmpty) const SizedBox(height: 14),
              ...children,
            ],
          ]),
        ),
        // Selo no entalhe.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              key: const ValueKey('tarot-seal'),
              width: kTarotSealSize,
              height: kTarotSealSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: palette.overlay, border: Border.all(color: color, width: 1.5)),
              child: seal.build(context, color),
            ),
          ),
        ),
        Positioned(top: _top + 9, left: 10, child: star('tl')),
        Positioned(top: _top + 9, right: 10, child: star('tr')),
        Positioned(bottom: 9, left: 10, child: star('bl')),
        Positioned(bottom: 9, right: 10, child: star('br')),
      ],
    );
  }
}

/// Moldura dupla da carta com o entalhe no centro da borda de cima.
class TarotFramePainter extends CustomPainter {
  final Color color;
  final Color fill;
  const TarotFramePainter({required this.color, required this.fill});

  static const double radius = 14;
  static const double innerInset = 5;
  static const double notchRadius = kTarotSealSize / 2 + 5;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(radius)), Paint()..color = fill);
    final outer = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    // 2.7.0: cor sólida (pré-misturada sobre o fundo da carta).
    final inner = Paint()
      ..color = Color.alphaBlend(color.withValues(alpha: .7), fill)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(.75), const Radius.circular(radius)), outer);
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(innerInset), const Radius.circular(radius - innerInset + 1)), inner);
    // Entalhe: abre as duas linhas no centro de cima e contorna o selo.
    final cx = size.width / 2;
    canvas.drawRect(Rect.fromLTRB(cx - notchRadius, -1, cx + notchRadius, innerInset + 1.5), Paint()..color = fill);
    canvas.drawArc(Rect.fromCircle(center: Offset(cx, 0), radius: notchRadius), 0, math.pi, false, outer);
  }

  @override
  bool shouldRepaint(TarotFramePainter oldDelegate) => oldDelegate.color != color || oldDelegate.fill != fill;
}

/// Diálogo da carta: a carta e, FORA dela, embaixo, as [actions] e o
/// "Fechar" ([closeLabel], centralizado, [kTarotCloseWidth]). Largura da área
/// do diálogo (até [kTarotMaxWidth]); se não couber na altura, rola tudo junto
/// ([scrollKey]). 2.7.0: atrás, o desfoque leve do fundo (sem ele com
/// "reduzir movimento").
class TarotDialog extends StatelessWidget {
  final Widget card;
  final List<Widget> actions;

  /// Conteúdo das ações já montado (no lugar de [actions]), ex.: um layout
  /// próprio para a tela estreita.
  final Widget? actionsChild;

  final Key? scrollKey;

  /// Sem a virada ao abrir e sem o desfoque (além do "reduzir movimento" do
  /// sistema).
  final bool reduceMotion;

  /// 2.7.0 — o "Fechar" embaixo das ações (falso quando as próprias ações já
  /// fecham, ex.: "Cancelar" e "Salvar").
  final bool showClose;
  final String closeLabel;

  /// 2.8.0 — a carta é um formulário (campos de texto): rolar não tira o foco
  /// e, com o teclado aberto, a carta usa só o espaço acima dele, com a faixa
  /// do título e os botões fixos e só os campos rolando. Sem teclado, nada
  /// muda.
  final bool form;

  const TarotDialog({
    super.key,
    required this.card,
    this.actions = const [],
    this.actionsChild,
    this.scrollKey,
    this.reduceMotion = false,
    this.showClose = true,
    this.closeLabel = 'Fechar',
    this.form = false,
  });

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion || MediaQuery.maybeOf(context)?.disableAnimations == true;
    final bottom = actionsChild ??
        (actions.isEmpty
            ? null
            // 2.8.0: botões curtos com a largura mínima do "Fechar",
            // centralizados, 12 px entre eles.
            // 2.9.0: no padrão único (ver [ShortButtonBar]).
            : ShortButtonBar(key: const ValueKey('tarot-actions'), children: actions));
    final keyboard = form && keyboardOpen(context);
    final close = showClose
        ? Center(
            // 2.9.0: mínimo de 112 × 44 (um rótulo longo faz o botão crescer).
            child: ShortButtonMinWidth(
              key: const ValueKey('tarot-close-area'),
              child: OutlinedButton(
                key: const ValueKey('tarot-close'),
                onPressed: () => Navigator.maybePop(context),
                child: Text(closeLabel),
              ),
            ),
          )
        : null;
    final cardChild = still ? card : _TarotFlip(child: card);
    List<Widget> below() => [
          if (bottom != null) ...[
            const SizedBox(height: 12),
            KeyedSubtree(key: const ValueKey('tarot-actions-area'), child: bottom),
          ],
          if (close != null) ...[const SizedBox(height: 12), close],
        ];
    Widget content = form
        // 2.8.0: formulário — a mesma árvore com e sem teclado (o campo não
        // perde o foco). Sem teclado, tudo rola junto como antes; com ele, a
        // carta ocupa só o que sobra acima do teclado, os botões ficam fixos
        // embaixo dela e só os campos rolam (ver [TarotCard]).
        ? LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              key: scrollKey ?? const ValueKey('tarot-scroll'),
              physics: keyboard ? const NeverScrollableScrollPhysics() : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: keyboard ? constraints.maxHeight : double.infinity),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Flexible(flex: keyboard ? 1 : 0, child: cardChild),
                  ...below(),
                ]),
              ),
            ),
          )
        : SingleChildScrollView(
            key: scrollKey ?? const ValueKey('tarot-scroll'),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              cardChild,
              ...below(),
            ]),
          );
    if (form) content = TextFieldTapRegion(child: TarotFormScope(keyboardOpen: keyboard, child: content));
    final dialog = Dialog(
      insetPadding: kTarotInsetPadding,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(),
      constraints: const BoxConstraints(maxWidth: kTarotMaxWidth),
      child: SizedBox(width: double.infinity, child: content),
    );
    if (still) return dialog;
    return Stack(fit: StackFit.expand, children: [
      const Positioned.fill(child: TarotBackdropBlur()),
      dialog,
    ]);
  }
}

/// 2.8.0 — marca a carta de um [TarotDialog] de formulário (e se o teclado
/// está aberto): a [TarotCard] põe os campos numa rolagem própria.
class TarotFormScope extends InheritedWidget {
  final bool keyboardOpen;

  const TarotFormScope({super.key, required this.keyboardOpen, required super.child});

  static TarotFormScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TarotFormScope>();

  @override
  bool updateShouldNotify(TarotFormScope oldWidget) => oldWidget.keyboardOpen != keyboardOpen;
}

/// 2.7.0 — desfoque leve (sigma [kTarotBackdropBlur]) de tudo o que está atrás
/// da carta/Codex, só enquanto ela está aberta (faz parte da rota do
/// diálogo). Não recebe toques: tocar fora continua fechando.
class TarotBackdropBlur extends StatelessWidget {
  const TarotBackdropBlur({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: BackdropFilter(
          key: const ValueKey('tarot-backdrop-blur'),
          filter: ui.ImageFilter.blur(sigmaX: kTarotBackdropBlur, sigmaY: kTarotBackdropBlur),
          child: const SizedBox.expand(),
        ),
      );
}

/// Virada da carta ao abrir (eixo Y, ~250 ms).
class _TarotFlip extends StatefulWidget {
  final Widget child;
  const _TarotFlip({required this.child});

  @override
  State<_TarotFlip> createState() => _TarotFlipState();
}

class _TarotFlipState extends State<_TarotFlip> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: kTarotFlipDuration)..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          final t = Curves.easeOutCubic.transform(_controller.value);
          return Transform(
            key: const ValueKey('tarot-flip'),
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0015)
              ..rotateY((1 - t) * math.pi / 2),
            child: child,
          );
        },
      );
}
