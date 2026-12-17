// Design do tema Abissal (id 'abyss') — desde a 1.3.62 é o design PADRÃO de
// todos os temas: cada tema muda só a paleta ([AbyssPalette],
// [abyssPaletteFor]); o design antigo dos outros temas foi removido na
// 1.3.63. Os ornamentos são originais,
// desenhados em código (Path/CustomPainter/ShapeBorder); sem imagens nem
// fontes novas.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'wide_layout.dart';

part 'abyss_borders.dart';
part 'abyss_widgets.dart';
part 'abyss_titles.dart';
part 'abyss_theme_buttons.dart';

/// Paleta original do tema Abissal (dourado). 2.4.0: o Abissal passou ao
/// azul-petróleo em [AbyssPalette.abyss]; estes valores continuam iguais
/// porque são os padrões de bordas e pintores (abyss_borders.dart e
/// abyss_widgets.dart) e não devem mudar a aparência dos outros temas.
abstract final class AbyssColors {
  static const backgroundTop = Color(0xFF05080D);
  static const backgroundMiddle = Color(0xFF0A1118);
  static const backgroundBottom = Color(0xFF0E161C);
  static const bar = Color(0xFF080D12);
  static const card = Color(0xFF10171C);
  static const raised = Color(0xFF151E24);
  static const gold = Color(0xFFC9A24A);
  static const goldLight = Color(0xFFE9CF86);
  static const goldDim = Color(0xFF5E4D2A);

  /// Dourado a 70%: borda de campo e divisores (>= 3:1 contra o fundo).
  static const goldLine = Color(0xB3C9A24A);
  static const cream = Color(0xFFF1E6C8);
  static const creamMuted = Color(0xFFB5AE9A);
  static const outline = Color(0xFF000000);
  static const life = [Color(0xFF8F1B1B), Color(0xFFD93A3A)];
  static const energy = [Color(0xFF2D5F96), Color(0xFF5A9BDA)];
  static const track = Color(0xFF0A1015);
  static const smoke = Color(0xFF6B3FA0);
}

/// 2.8.0: preto absoluto do "Fundo OLED".
const Color kOledBlack = Color(0xFF000000);

/// Paleta do design do Abissal para um tema (os mesmos campos de
/// [AbyssColors]). Fica no `ThemeData` como extensão; os widgets e pintores do
/// design leem com [AbyssPalette.of].
@immutable
class AbyssPalette extends ThemeExtension<AbyssPalette> {
  final Color backgroundTop;
  final Color backgroundMiddle;
  final Color backgroundBottom;
  final Color bar;
  final Color card;
  final Color raised;

  /// Destaque e moldura.
  final Color gold;
  final Color goldLight;
  final Color goldDim;

  /// [gold] a 70% (borda de campo e divisores).
  final Color goldLine;

  /// Texto.
  final Color cream;
  final Color creamMuted;
  final Color outline;
  final Color track;
  final Color smoke;
  final List<Color> life;
  final List<Color> energy;

  /// 2.6.0 — cor de alerta do tema (ações perigosas, lixeira e erro):
  /// [kAlertRed] em todos os temas, exceto Vampírico e Infernal
  /// ([kAlertViolet]), em que o destaque já é vermelho/laranja.
  final Color danger;

  /// 2.14.0 — aviso e sucesso do tema (notificações): [kWarningColor] e
  /// [kSuccessColor] por padrão; azul-aço ([kWarningSteel]) no Medieval e no
  /// Pirata e azul-claro ([kSuccessSky]) no Clássico.
  final Color warning;
  final Color success;

  /// 2.6.0 — linha e cantos das molduras decorativas dos cards: o destaque
  /// a 50% (antes, [goldLine] a 70%). O destaque cheio fica só nos botões,
  /// seleção, itens ativos e na moldura da carta de tarô.
  Color get frameLine => gold.withValues(alpha: .5);

  /// 2.8.0 — fundo das janelas (diálogos, folhas, menus, listas suspensas e
  /// cartas de tarô): o card com 3% do destaque e depois 25% de preto. Os
  /// cards, o fundo da tela e os campos não mudam; [raised] continua nos
  /// outros usos.
  /// Canais em 8 bits, arredondados a cada passo (metade para o par), como
  /// nos exemplos do pedido (Clássico #121518, Vampírico #120F10, Arcano
  /// #161220).
  Color get overlay {
    int round8(double v) {
      final floor = v.floorToDouble();
      if ((v - floor - .5).abs() < 1e-9) return floor.toInt().isEven ? floor.toInt() : floor.toInt() + 1;
      return v.round();
    }

    int channel(double card, double gold) => round8(round8(card * 255 * .97 + gold * 255 * .03) * .75);
    return Color.fromARGB(255, channel(card.r, gold.r), channel(card.g, gold.g), channel(card.b, gold.b));
  }

  /// 2.8.0 — "Fundo OLED": fundo, barra e trilhas em preto absoluto, sem
  /// gradiente nem fumaça (fumaça transparente). Destaques, cards, janelas
  /// ([overlay]) e personagens não mudam.
  AbyssPalette oled() => copyWith(
        backgroundTop: kOledBlack,
        backgroundMiddle: kOledBlack,
        backgroundBottom: kOledBlack,
        bar: kOledBlack,
        track: kOledBlack,
        smoke: const Color(0x00000000),
      );

  const AbyssPalette({
    required this.backgroundTop,
    required this.backgroundMiddle,
    required this.backgroundBottom,
    required this.bar,
    required this.card,
    required this.raised,
    required this.gold,
    required this.goldLight,
    required this.goldDim,
    required this.goldLine,
    required this.cream,
    required this.creamMuted,
    required this.outline,
    required this.track,
    required this.smoke,
    required this.life,
    required this.energy,
    this.danger = kAlertRed,
    this.warning = kWarningColor,
    this.success = kSuccessColor,
  });

  /// A paleta do Abissal: os fundos e cards de [AbyssColors]; 2.4.0: o
  /// destaque, o texto e a fumaça em azul-petróleo.
  static const abyss = AbyssPalette(
    backgroundTop: AbyssColors.backgroundTop,
    backgroundMiddle: AbyssColors.backgroundMiddle,
    backgroundBottom: AbyssColors.backgroundBottom,
    bar: AbyssColors.bar,
    card: AbyssColors.card,
    raised: AbyssColors.raised,
    gold: Color(0xFF2A8FA8),
    goldLight: Color(0xFF7FC7D9),
    goldDim: Color(0xFF163F4A),
    // O destaque a 80% (nos outros temas, 70%): com o azul-petróleo, a 70% a
    // linha das molduras, campos e divisores ficava abaixo de 3:1.
    goldLine: Color(0xCC2A8FA8),
    cream: Color(0xFFE6EEF0),
    creamMuted: Color(0xFFA8B4B8),
    outline: AbyssColors.outline,
    track: AbyssColors.track,
    smoke: Color(0xFF1E5A6A),
    life: AbyssColors.life,
    energy: AbyssColors.energy,
  );

  /// A paleta do tema atual; sem a extensão no tema, a do Abissal.
  static AbyssPalette of(BuildContext context) => Theme.of(context).extension<AbyssPalette>() ?? abyss;

  @override
  AbyssPalette copyWith({
    Color? backgroundTop,
    Color? backgroundMiddle,
    Color? backgroundBottom,
    Color? bar,
    Color? card,
    Color? raised,
    Color? gold,
    Color? goldLight,
    Color? goldDim,
    Color? goldLine,
    Color? cream,
    Color? creamMuted,
    Color? outline,
    Color? track,
    Color? smoke,
    List<Color>? life,
    List<Color>? energy,
    Color? danger,
    Color? warning,
    Color? success,
  }) =>
      AbyssPalette(
        backgroundTop: backgroundTop ?? this.backgroundTop,
        backgroundMiddle: backgroundMiddle ?? this.backgroundMiddle,
        backgroundBottom: backgroundBottom ?? this.backgroundBottom,
        bar: bar ?? this.bar,
        card: card ?? this.card,
        raised: raised ?? this.raised,
        gold: gold ?? this.gold,
        goldLight: goldLight ?? this.goldLight,
        goldDim: goldDim ?? this.goldDim,
        goldLine: goldLine ?? this.goldLine,
        cream: cream ?? this.cream,
        creamMuted: creamMuted ?? this.creamMuted,
        outline: outline ?? this.outline,
        track: track ?? this.track,
        smoke: smoke ?? this.smoke,
        life: life ?? this.life,
        energy: energy ?? this.energy,
        danger: danger ?? this.danger,
        warning: warning ?? this.warning,
        success: success ?? this.success,
      );

  @override
  AbyssPalette lerp(covariant ThemeExtension<AbyssPalette>? other, double t) {
    if (other is! AbyssPalette) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    List<Color> l(List<Color> a, List<Color> b) => [for (var i = 0; i < a.length && i < b.length; i++) c(a[i], b[i])];
    return AbyssPalette(
      backgroundTop: c(backgroundTop, other.backgroundTop),
      backgroundMiddle: c(backgroundMiddle, other.backgroundMiddle),
      backgroundBottom: c(backgroundBottom, other.backgroundBottom),
      bar: c(bar, other.bar),
      card: c(card, other.card),
      raised: c(raised, other.raised),
      gold: c(gold, other.gold),
      goldLight: c(goldLight, other.goldLight),
      goldDim: c(goldDim, other.goldDim),
      goldLine: c(goldLine, other.goldLine),
      cream: c(cream, other.cream),
      creamMuted: c(creamMuted, other.creamMuted),
      outline: c(outline, other.outline),
      track: c(track, other.track),
      smoke: c(smoke, other.smoke),
      life: l(life, other.life),
      energy: l(energy, other.energy),
      danger: c(danger, other.danger),
      warning: c(warning, other.warning),
      success: c(success, other.success),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AbyssPalette &&
      other.backgroundTop == backgroundTop &&
      other.backgroundMiddle == backgroundMiddle &&
      other.backgroundBottom == backgroundBottom &&
      other.bar == bar &&
      other.card == card &&
      other.raised == raised &&
      other.gold == gold &&
      other.goldLight == goldLight &&
      other.goldDim == goldDim &&
      other.goldLine == goldLine &&
      other.cream == cream &&
      other.creamMuted == creamMuted &&
      other.outline == outline &&
      other.track == track &&
      other.smoke == smoke &&
      listEquals(other.life, life) &&
      listEquals(other.energy, energy) &&
      other.danger == danger &&
      other.warning == warning &&
      other.success == success;

  @override
  int get hashCode => Object.hashAll([backgroundTop, backgroundMiddle, backgroundBottom, bar, card, raised, gold, goldLight, goldDim, goldLine, cream, creamMuted, outline, track, smoke, danger, warning, success, ...life, ...energy]);
}

AbyssPalette _palette({
  required int gold,
  required int goldLight,
  required int goldDim,
  required int cream,
  required int creamMuted,
  required int bgTop,
  required int bgMiddle,
  required int bgBottom,
  required int bar,
  required int card,
  required int raised,
  required int track,
  required int smoke,
  Color danger = kAlertRed,
  Color warning = kWarningColor,
  Color success = kSuccessColor,
}) =>
    AbyssPalette(
      backgroundTop: Color(bgTop),
      backgroundMiddle: Color(bgMiddle),
      backgroundBottom: Color(bgBottom),
      bar: Color(bar),
      card: Color(card),
      raised: Color(raised),
      gold: Color(gold),
      goldLight: Color(goldLight),
      goldDim: Color(goldDim),
      goldLine: Color(gold).withAlpha(0xB3),
      cream: Color(cream),
      creamMuted: Color(creamMuted),
      outline: const Color(0xFF000000),
      track: Color(track),
      smoke: Color(smoke),
      life: AbyssColors.life,
      energy: AbyssColors.energy,
      danger: danger,
      warning: warning,
      success: success,
    );

/// Paletas dos temas (ids desconhecidos → a do 'classic').
final Map<String, AbyssPalette> abyssPalettes = {
  'abyss': AbyssPalette.abyss,
  'classic': _palette(gold: 0xFF3DBE7A, goldLight: 0xFF8FE0B5, goldDim: 0xFF1E5A3D, cream: 0xFFE8F0EC, creamMuted: 0xFFA6B2AC, bgTop: 0xFF0C0C10, bgMiddle: 0xFF111118, bgBottom: 0xFF15151D, bar: 0xFF09090C, card: 0xFF17171D, raised: 0xFF1E1E26, track: 0xFF0B0B0F, smoke: 0xFF2A6B4A, success: kSuccessSky),
  'parchment': _palette(gold: 0xFFB08A4B, goldLight: 0xFFE3C68A, goldDim: 0xFF4F3E22, cream: 0xFFF1E6C8, creamMuted: 0xFFB5AE9A, bgTop: 0xFF050A12, bgMiddle: 0xFF0A1220, bgBottom: 0xFF0E1826, bar: 0xFF04080E, card: 0xFF151A20, raised: 0xFF1B222A, track: 0xFF070C12, smoke: 0xFF2E4A66, warning: kWarningSteel),
  'medieval': _palette(gold: 0xFFD9A441, goldLight: 0xFFF0CD82, goldDim: 0xFF5E4620, cream: 0xFFF2E8D2, creamMuted: 0xFFB8AC92, bgTop: 0xFF0F0E0B, bgMiddle: 0xFF15130F, bgBottom: 0xFF1A1813, bar: 0xFF0B0A08, card: 0xFF1C1912, raised: 0xFF241F17, track: 0xFF0D0C09, smoke: 0xFF5A4630, warning: kWarningSteel),
  'arcane': _palette(gold: 0xFF9C6CFF, goldLight: 0xFFCDB3FF, goldDim: 0xFF43307A, cream: 0xFFEEE6FF, creamMuted: 0xFFACA3C2, bgTop: 0xFF0E0B14, bgMiddle: 0xFF130F1B, bgBottom: 0xFF181322, bar: 0xFF0A0810, card: 0xFF1A1523, raised: 0xFF221C2D, track: 0xFF0C0A11, smoke: 0xFF6B3FA0),
  'vampire': _palette(gold: 0xFFE84941, goldLight: 0xFFFF5C5C, goldDim: 0xFF4A0A06, cream: 0xFFF2E6E6, creamMuted: 0xFFB3A3A3, bgTop: 0xFF000000, bgMiddle: 0xFF050506, bgBottom: 0xFF08080A, bar: 0xFF000000, card: 0xFF121214, raised: 0xFF19191C, track: 0xFF060607, smoke: 0xFF5A0A10, danger: kAlertViolet),
  'forest': _palette(gold: 0xFFB97945, goldLight: 0xFFE0AE80, goldDim: 0xFF4F3320, cream: 0xFFF0E4D6, creamMuted: 0xFFB3A594, bgTop: 0xFF0F0B08, bgMiddle: 0xFF15100C, bgBottom: 0xFF1A1410, bar: 0xFF0B0806, card: 0xFF1B1511, raised: 0xFF231C16, track: 0xFF0D0A07, smoke: 0xFF4A3A22),
  'ocean': _palette(gold: 0xFF9FB8D0, goldLight: 0xFFF5F9FC, goldDim: 0xFF4A5560, cream: 0xFFF2F5F8, creamMuted: 0xFFA9B2BC, bgTop: 0xFF0C0E11, bgMiddle: 0xFF111418, bgBottom: 0xFF161A1F, bar: 0xFF090B0D, card: 0xFF171A1D, raised: 0xFF1E2226, track: 0xFF0B0D0F, smoke: 0xFF5A6B80),
  'cyberpunk': _palette(gold: 0xFF4174FF, goldLight: 0xFF6E93FF, goldDim: 0xFF0E2A70, cream: 0xFFE6ECFF, creamMuted: 0xFF9EA8C2, bgTop: 0xFF08090E, bgMiddle: 0xFF0C0E15, bgBottom: 0xFF10131C, bar: 0xFF06070B, card: 0xFF12141B, raised: 0xFF191C25, track: 0xFF090A0F, smoke: 0xFF1A3A8F),
  'infernal': _palette(gold: 0xFFFF6A1A, goldLight: 0xFFFFA266, goldDim: 0xFF5A260E, cream: 0xFFF5E6DE, creamMuted: 0xFFB8A39A, bgTop: 0xFF0B0807, bgMiddle: 0xFF0F0A08, bgBottom: 0xFF130D0A, bar: 0xFF090605, card: 0xFF1A120E, raised: 0xFF221811, track: 0xFF0C0807, smoke: 0xFF6A2E12, danger: kAlertViolet),
  // 2.13.0: Feérico (magenta-orquídea sobre ameixa escura) no lugar do Gelo; id 'ice' mantido.
  'ice': _palette(gold: 0xFFD65DB1, goldLight: 0xFFF0A6D8, goldDim: 0xFF5A2350, cream: 0xFFF5E8F0, creamMuted: 0xFFB8A3B2, bgTop: 0xFF0C080B, bgMiddle: 0xFF110B10, bgBottom: 0xFF160E15, bar: 0xFF0A0609, card: 0xFF1C121A, raised: 0xFF241722, track: 0xFF0D080C, smoke: 0xFF5E2552),
};

/// Paleta do tema (ids desconhecidos → a do 'classic').
AbyssPalette abyssPaletteFor(String themeId) => abyssPalettes[themeId] ?? abyssPalettes['classic']!;

/// ThemeData do design do Abissal com a paleta [p] (a do Abissal por padrão).
/// Anexa a extensão [AbyssPalette] ao tema.
ThemeData buildAbyssTheme([AbyssPalette p = AbyssPalette.abyss, bool narrow = true]) {
  final scheme = ColorScheme.fromSeed(seedColor: p.gold, brightness: Brightness.dark).copyWith(
    primary: p.gold,
    onPrimary: const Color(0xFF0A0F14),
    // O destaque a 12% sobre a barra (2.4.0: o Abissal também; antes ele tinha
    // um dourado-escuro fixo).
    primaryContainer: Color.alphaBlend(p.gold.withValues(alpha: .12), p.bar),
    onPrimaryContainer: p.goldLight,
    secondary: p.energy.last,
    onSecondary: const Color(0xFF06101A),
    secondaryContainer: const Color(0xFF122131),
    onSecondaryContainer: const Color(0xFFCFE2F5),
    tertiary: p.goldLight,
    onTertiary: const Color(0xFF0A0F14),
    surface: p.card,
    onSurface: p.cream,
    onSurfaceVariant: p.creamMuted,
    surfaceContainerHighest: p.raised,
    outline: p.gold,
    outlineVariant: p.goldDim,
    // 2.6.0: erro na cor de alerta do tema.
    error: p.danger,
  );
  // 2.6.0: a moldura dos cards a 50% do destaque (linha e cantos); os
  // diálogos continuam com o filete em goldLine.
  // 2.7.0: molduras com cor sólida pré-misturada sobre o fundo de cada uma
  // (card, diálogo e preenchimento do campo), sem pontos nos cantos.
  final fieldBackground = Color.alphaBlend(p.track, p.card);
  final cardFrame = AbyssFrameBorder(side: BorderSide(color: p.outline, width: 2), innerColor: p.frameLine, background: p.card);
  // 2.8.0: janelas no fundo [AbyssPalette.overlay].
  final dialogFrame = AbyssFrameBorder(side: BorderSide(color: p.outline, width: 2), innerColor: p.goldLine, background: p.overlay);
  final inputBorder = AbyssInputBorder(borderSide: BorderSide(color: p.goldLine), background: fieldBackground);

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [p],
    // Transparente: o fundo (gradiente + fumaça) é desenhado em app.dart.
    scaffoldBackgroundColor: Colors.transparent,
    // 1.3.93: as transições de rota não pintam fundo (o padrão pinta
    // colorScheme.surface, que piscava cinza sobre o fundo do tema).
    pageTransitionsTheme: abyssPageTransitionsTheme,
    iconTheme: IconThemeData(color: p.gold),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: p.bar,
      foregroundColor: p.cream,
      iconTheme: IconThemeData(color: p.cream),
      actionsIconTheme: IconThemeData(color: p.cream),
      titleTextStyle: TextStyle(color: p.cream, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: .3),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: Border(bottom: BorderSide(color: p.gold.withAlpha(0x99), width: 1)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.goldLight,
      // 2.7.0: texto secundário em creamMuted (100%), não cream a 60%.
      unselectedLabelColor: p.creamMuted,
      labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      indicatorColor: p.gold,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: p.goldDim.withValues(alpha: .6),
      dividerHeight: 1,
      overlayColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.pressed) ? p.gold.withValues(alpha: .10) : Colors.transparent),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 76,
      backgroundColor: p.bar,
      indicatorColor: p.gold.withValues(alpha: .14),
      indicatorShape: abyssIndicatorShape(p),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected) ? p.goldLight : p.cream.withValues(alpha: .6),
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: states.contains(WidgetState.selected) ? 11 : 10.5,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
            letterSpacing: 0,
            // 2.7.0: texto secundário em creamMuted (100%).
            color: states.contains(WidgetState.selected) ? p.goldLight : p.creamMuted,
          )),
    ),
    cardTheme: CardThemeData(
      color: p.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: cardFrame,
      // Imagens e InkWell não passam dos cantos chanfrados (a moldura é
      // pintada por cima e continua visível).
      clipBehavior: Clip.antiAlias,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.track,
      // 2.5.0: 14 px em cima e 12 embaixo (o texto não encosta no rótulo
      // flutuante); rótulo 13,5 dentro do campo e 12,5 na borda; campos de uma
      // linha (e listas suspensas) com 52 px de altura mínima.
      contentPadding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      labelStyle: TextStyle(color: p.creamMuted, fontSize: 13.5),
      floatingLabelStyle: TextStyle(color: p.creamMuted, fontSize: 12.5),
      constraints: const BoxConstraints(minHeight: abyssFieldMinHeight),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: AbyssInputBorder(borderSide: BorderSide(color: p.gold), background: fieldBackground),
    ),
    filledButtonTheme: FilledButtonThemeData(style: _framedButton(p)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: _framedButton(p)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: _lightButton(p)),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.goldLight,
        shape: const AbyssFrameBorder(chamfer: 6, side: BorderSide.none, innerWidth: 0, ornaments: false),
      ),
    ),
    dialogTheme: DialogThemeData(
      // 2.7.0: escurecimento de 70% atrás de todos os diálogos (showDialog).
      barrierColor: kAbyssDialogBarrierColor,
      backgroundColor: p.overlay,
      surfaceTintColor: Colors.transparent,
      shape: dialogFrame,
      // 1.3.103: em tela larga o diálogo não passa de 560 (no celular ele já
      // é mais estreito; nada muda).
      constraints: const BoxConstraints(minWidth: 280, maxWidth: kDialogMaxWidth),
      // 2.9.0: no celular (largura < 600), 24 px nas laterais (antes 40);
      // em tela larga, o padrão de antes (ver [abyssDialogInsetPadding]).
      insetPadding: abyssDialogInsetPadding(narrow),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.overlay,
      surfaceTintColor: Colors.transparent,
      shape: AbyssSheetBorder(outlineColor: p.outline, lineColor: p.goldLine),
      clipBehavior: Clip.antiAlias,
      showDragHandle: true,
      dragHandleColor: p.gold.withValues(alpha: .7),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.overlay,
      surfaceTintColor: Colors.transparent,
      shape: AbyssFrameBorder(chamfer: 8, side: BorderSide(color: p.outline, width: 2), innerColor: p.goldLine, ornaments: false, background: p.overlay),
    ),
    // 2.8.0: listas suspensas (DropdownButton usa canvasColor; DropdownMenu, o
    // menuStyle) no fundo das janelas.
    canvasColor: p.overlay,
    dropdownMenuTheme: DropdownMenuThemeData(
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(p.overlay),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    ),
    chipTheme: abyssChipTheme(p),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.raised,
      foregroundColor: p.goldLight,
      elevation: 0,
      shape: AbyssFrameBorder(chamfer: 10, side: BorderSide(color: p.outline, width: 2), innerColor: p.goldLine, ornaments: false, shadowOffset: 2, background: p.raised),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.raised,
      contentTextStyle: TextStyle(color: p.cream),
    ),
    dividerTheme: DividerThemeData(space: 20, thickness: 1, color: p.goldLine),
  );
  final text = base.textTheme.apply(bodyColor: p.cream, displayColor: p.goldLight);
  final label = base.textTheme.labelLarge;
  return base.copyWith(
    appBarTheme: base.appBarTheme.copyWith(
      titleTextStyle: base.textTheme.titleLarge?.copyWith(color: p.cream, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: .3),
    ),
    filledButtonTheme: FilledButtonThemeData(style: _framedButton(p, label: label)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: _framedButton(p, label: label)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: _lightButton(p, label: label)),
    textTheme: text.copyWith(
      titleLarge: text.titleLarge?.copyWith(color: p.goldLight, fontWeight: FontWeight.w700, letterSpacing: .3),
      titleMedium: text.titleMedium?.copyWith(color: p.goldLight, fontWeight: FontWeight.w700, letterSpacing: .3),
    ),
  );
}

/// Ajustes de densidade do app (equivalente ao `buildAppTheme` dos outros
/// temas) só para o Abissal: mais respiro nos ListTile para o texto não
/// encostar na moldura, e botões mantendo a moldura chanfrada (só padding e
/// tamanho mínimo do modo compacto, os mesmos de hoje).
ThemeData buildAbyssAppTheme(ThemeData base, bool compact) {
  // Botões com moldura: o conteúdo (texto e ícone, inclusive em .icon e
  // .tonalIcon) fica fora dos cantos chanfrados e centralizado na forma.
  final padding = WidgetStatePropertyAll<EdgeInsetsGeometry>(EdgeInsets.symmetric(horizontal: abyssButtonPaddingH(compact), vertical: abyssButtonPaddingV(compact)));
  final minimumSize = WidgetStatePropertyAll<Size>(Size(44, abyssButtonMinHeight(compact)));
  return base.copyWith(
    visualDensity: compact ? const VisualDensity(horizontal: -4, vertical: -4) : const VisualDensity(horizontal: -3, vertical: -3),
    cardTheme: base.cardTheme.copyWith(margin: EdgeInsets.zero),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      // 2.5.0: 14 px em cima e 12 embaixo nos dois modos (horizontal como
      // antes); rótulo 13,5 / 12,5; 52 px de altura mínima.
      contentPadding: EdgeInsets.fromLTRB(compact ? 12 : 14, 14, compact ? 12 : 14, 12),
      isDense: true,
      constraints: const BoxConstraints(minHeight: abyssFieldMinHeight),
      labelStyle: base.inputDecorationTheme.labelStyle?.copyWith(fontSize: 13.5),
      floatingLabelStyle: base.inputDecorationTheme.floatingLabelStyle?.copyWith(fontSize: 12.5),
    ),
    listTileTheme: ListTileThemeData(
      dense: true,
      // 10 px nos dois modos: os cards do Abissal têm ornamentos nos cantos.
      minVerticalPadding: 10,
      minTileHeight: compact ? 44 : 48,
      minLeadingWidth: compact ? 30 : 34,
      contentPadding: EdgeInsets.symmetric(horizontal: compact ? 14 : 16),
    ),
    filledButtonTheme: FilledButtonThemeData(style: base.filledButtonTheme.style!.copyWith(padding: padding, minimumSize: minimumSize, visualDensity: VisualDensity.standard)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: base.outlinedButtonTheme.style!.copyWith(padding: padding, minimumSize: minimumSize, visualDensity: VisualDensity.standard)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: base.elevatedButtonTheme.style!.copyWith(padding: padding, minimumSize: minimumSize, visualDensity: VisualDensity.standard)),
  );
}
