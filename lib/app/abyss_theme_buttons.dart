// 2.7.0 — estilos de botão e de chip do design Abissal, separados de
// abyss_theme.dart (que passava de 600 linhas). Sem mudança de comportamento
// nos botões.
part of 'abyss_theme.dart';

/// Chanfro dos botões (menor que o dos cards, para o botão não ficar
/// desproporcional com a altura mínima de 40/44 px).
const double abyssButtonChamfer = 6;

/// Folga lateral do conteúdo do botão: chanfro + 10 (normal) / + 8 (compacto).
double abyssButtonPaddingH(bool compact) => compact ? 14 : 16;

/// Folga vertical do conteúdo do botão (a sombra de 2 px fica fora da forma).
double abyssButtonPaddingV(bool compact) => compact ? 8 : 10;

/// Altura mínima do botão: a lateral reta da moldura comporta texto e ícone.
double abyssButtonMinHeight(bool compact) => compact ? 40 : 44;

/// 2.6.0 — cores de alerta (ações perigosas, lixeira e erro). Cada tema usa a
/// sua em [AbyssPalette.danger]; leia com [abyssDangerColor].
const kAlertRed = Color(0xFFE24B4A);

/// Alerta do Vampírico e do Infernal (o vermelho se confundiria com o destaque).
const kAlertViolet = Color(0xFFB57BFF);

/// 2.6.0 — aviso (âmbar). 2.14.0: o padrão de [AbyssPalette.warning].
const kWarningColor = Color(0xFFF2B33D);

/// 2.14.0 — aviso em azul-aço (Medieval e Pirata).
const kWarningSteel = Color(0xFF7FA8D9);

/// 2.14.0 — sucesso: o verde de sempre (padrão de [AbyssPalette.success]) e o
/// azul-claro do Clássico.
const kSuccessColor = Color(0xFF6FBF73);
const kSuccessSky = Color(0xFF6FB3E0);

/// 2.6.0 — cor de alerta do tema atual.
Color abyssDangerColor(BuildContext context) => AbyssPalette.of(context).danger;

/// 2.5.0 — botões com texto (Filled, Elevated e Outlined, principais e
/// secundários) no mesmo esquema: fundo com 10% de [accent], borda cheia de
/// 1,5 px em [accent], texto e ícone em [content], chanfro mantido, sem o
/// contorno preto e sem a sombra deslocada. Desativado: sem fundo, borda e
/// texto apagados (creamMuted com baixa opacidade).
ButtonStyle abyssButtonStyle(AbyssPalette p, {Color? accent, Color? content, TextStyle? label}) {
  final color = accent ?? p.gold;
  final text = content ?? p.goldLight;
  // 2.7.0: desativado = creamMuted a 55% (terceiro nível do texto).
  final disabled = p.creamMuted.withValues(alpha: .55);
  BorderSide side(Set<WidgetState> states) => BorderSide(color: states.contains(WidgetState.disabled) ? p.creamMuted.withValues(alpha: .25) : color, width: 1.5);
  return ButtonStyle(
    padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: abyssButtonPaddingH(false), vertical: abyssButtonPaddingV(false))),
    minimumSize: WidgetStatePropertyAll(Size(44, abyssButtonMinHeight(false))),
    // Sem a densidade compacta do app: ela tiraria até 16 px da altura e
    // 8 px do padding, jogando texto e ícone nos cantos chanfrados.
    visualDensity: VisualDensity.standard,
    alignment: Alignment.center,
    backgroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.disabled) ? Colors.transparent : color.withValues(alpha: .10)),
    foregroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.disabled) ? disabled : text),
    iconColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.disabled) ? disabled : text),
    overlayColor: WidgetStatePropertyAll(color.withValues(alpha: .12)),
    side: WidgetStateProperty.resolveWith(side),
    shape: WidgetStateProperty.resolveWith((states) => AbyssFrameBorder(chamfer: abyssButtonChamfer, ornaments: false, side: side(states), innerWidth: 0, innerColor: Colors.transparent)),
    elevation: const WidgetStatePropertyAll(0),
    // Parte do labelLarge do tema (tamanho, altura e fonte) e só reforça o peso.
    // Mesmo tamanho e altura do labelLarge do Material 3 (14 / 1,43), só com
    // peso maior; a fonte e a cor vêm do textTheme do tema.
    textStyle: WidgetStatePropertyAll((label ?? const TextStyle()).copyWith(fontSize: 14, height: 1.43, fontWeight: FontWeight.w700, letterSpacing: .3)),
  );
}

/// 2.7.0 — escurecimento atrás dos diálogos, cartas e Codex (preto a 70%).
const Color kAbyssDialogBarrierColor = Color.from(alpha: .70, red: 0, green: 0, blue: 0);

/// 2.9.0 — largura abaixo da qual os diálogos comuns usam a margem lateral do
/// celular.
const double kAbyssDialogNarrowWidth = 600;

/// 2.9.0 — margem dos diálogos comuns: 24 px nas laterais no celular ([narrow]);
/// em tela larga, a padrão do Material (40 × 24). As cartas de tarô têm a
/// própria (16 px).
EdgeInsets abyssDialogInsetPadding(bool narrow) => EdgeInsets.symmetric(horizontal: narrow ? 24 : 40, vertical: 24);

/// 2.6.0 — espaço entre chips nas barras horizontais de filtro.
const double abyssChipGap = 8;

/// 2.5.0 — altura mínima dos campos de uma linha (inclusive listas suspensas).
const double abyssFieldMinHeight = 52;

/// 2.5.0 — texto do valor escolhido nas listas suspensas: a mesma cor e
/// peso do texto dos outros campos (cream, peso normal). O padrão do Flutter
/// é o titleMedium, que no tema fica em goldLight e negrito.
TextStyle? abyssFieldValueStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodyLarge?.copyWith(color: AbyssPalette.of(context).cream, fontWeight: FontWeight.w400);

/// 2.5.0 — formato dos selos/chips: chanfro pequeno, borda fina cheia no
/// destaque, sem contorno preto, filete ou ornamentos.
AbyssFrameBorder abyssBadgeShape(AbyssPalette p, {Color? color}) =>
    AbyssFrameBorder(chamfer: 6, side: BorderSide(color: color ?? p.gold, width: 1), innerWidth: 0, innerColor: Colors.transparent, ornaments: false);

ButtonStyle _framedButton(AbyssPalette p, {TextStyle? label}) => abyssButtonStyle(p, label: label);

/// Botão secundário (OutlinedButton): 2.5.0, o mesmo esquema do principal.
ButtonStyle _lightButton(AbyssPalette p, {TextStyle? label}) => abyssButtonStyle(p, label: label);

/// 2.5.0 — estilo da ação perigosa: o do botão do tema ([context]) com a cor
/// de alerta do tema ([AbyssPalette.danger]) no fundo (10%), na borda e no texto.
ButtonStyle abyssDangerButtonStyle(BuildContext context) {
  final p = AbyssPalette.of(context);
  final base = Theme.of(context).outlinedButtonTheme.style;
  final danger = abyssButtonStyle(p, accent: p.danger, content: p.danger);
  return base == null
      ? danger
      : base.copyWith(
          backgroundColor: danger.backgroundColor,
          foregroundColor: danger.foregroundColor,
          iconColor: danger.iconColor,
          overlayColor: danger.overlayColor,
          side: danger.side,
          shape: danger.shape,
        );
}

/// Contorno do botão leve (1.3.97): o destaque do tema a 45% (desabilitado,
/// 20%). O [AbyssPalette.outline] é a sombra preta das molduras e sumia no
/// fundo escuro.
BorderSide abyssLightButtonSide(AbyssPalette p, {bool disabled = false}) => BorderSide(color: p.gold.withValues(alpha: disabled ? .20 : .45), width: 1.5);

/// Formato do botão leve: o do chip ([ChipThemeData.shape]), sem linha interna.
AbyssFrameBorder abyssLightButtonShape(AbyssPalette p) => AbyssFrameBorder(chamfer: 6, side: abyssLightButtonSide(p), innerWidth: 0, innerColor: Colors.transparent, ornaments: false);

/// 2.5.0: selos e chips com fundo de 10% do destaque, borda fina cheia e
/// texto em goldLight. 2.6.0: selecionado com fundo de 24%, borda de 2 px e
/// texto/ícone/check em cream. 2.7.0: a cor do texto é um [WidgetStateColor]
/// dentro de um TextStyle comum. O Chip só resolve por estado a COR do
/// labelStyle; um WidgetStateTextStyle ficava sem cor e o texto selecionado
/// caía no padrão escuro (ilegível).
ChipThemeData abyssChipTheme(AbyssPalette p) => ChipThemeData(
      backgroundColor: p.gold.withValues(alpha: .10),
      selectedColor: p.gold.withValues(alpha: .24),
      side: WidgetStateBorderSide.resolveWith((states) => BorderSide(color: p.gold, width: states.contains(WidgetState.selected) ? 2 : 1)),
      shape: abyssBadgeShape(p),
      labelStyle: TextStyle(color: abyssChipContentColor(p), fontWeight: FontWeight.w600),
      checkmarkColor: p.cream,
      iconTheme: IconThemeData(color: p.goldLight, size: 18),
      // Respiro interno (>= 12 nas laterais e >= 8 em cima e embaixo do texto).
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
    );

/// 2.7.0 — cor do texto/ícone do chip por estado: cream selecionado,
/// goldLight normal e creamMuted a 55% desativado.
WidgetStateColor abyssChipContentColor(AbyssPalette p) => WidgetStateColor.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return p.creamMuted.withValues(alpha: .55);
      return states.contains(WidgetState.selected) ? p.cream : p.goldLight;
    });

/// 2.7.0 — cor do ícone (avatar) de um chip: o avatar não é resolvido por
/// estado pelo Chip, então quem monta o chip passa esta cor.
Color abyssChipIconColor(AbyssPalette p, {required bool selected}) => selected ? p.cream : p.goldLight;
