// 1.3.90 — atributos por dados (pega o maior) e o cartão em medalhão.
// O app não rola dados: só mostra o que rolar.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/abyss_attribute_art.dart';
import '../app/abyss_theme.dart';
import '../app/attribute_descriptions.dart';
import '../models/rpg_system.dart';
import 'tarot_card.dart';

/// Cartões por linha na aba Status (1.3.91), 2 no máximo: 1 → [1];
/// 3 → [2, 1]; 4 → [2, 2]; 5 → [2, 1, 2]; os outros, 2 por linha (a sobra
/// de 1 fica sozinha na última linha, centralizada).
List<int> attributeLayoutRows(int count) {
  if (count <= 0) return const [];
  if (count == 5) return const [2, 1, 2];
  return [for (var left = count; left > 0; left -= 2) left >= 2 ? 2 : 1];
}

/// Pontos mostrados no modo dados: o valor salvo limitado a 0..máximo. O
/// valor salvo só muda quando o jogador edita.
int attributeDicePoints(RpgSystem system, int value) => value.clamp(0, system.attributeMaxPoints).toInt();

/// Texto do selo: no modo dados, "3d12" (com 0 pontos, "2d12 ▼"); no modo valor, o número.
String attributeBadgeText(RpgSystem system, int value) {
  if (!system.attributeDiceMode) return '$value';
  final points = attributeDicePoints(system, value);
  // 1.3.92: com 0 pontos, a regra do menor dentro do selo: "2d12 ▼".
  return points == 0 ? '2d${system.attributeDie} ▼' : '${points}d${system.attributeDie}';
}

/// "Rola 3d12 e fica com o maior" (com 0: "Rola 2d12 e fica com o menor").
String attributeRollText(RpgSystem system, int points) =>
    points <= 0 ? 'Rola 2d${system.attributeDie} e fica com o menor' : 'Rola ${points}d${system.attributeDie} e fica com o maior';

/// Faixas (nome, de, até) do sistema.
List<(String, int, int)> attributeRanges(RpgSystem system) {
  final die = system.attributeDie;
  return [
    ('Falha', 1, system.attributeFailMax),
    ('Com problema', system.attributeFailMax + 1, system.attributePartialMax),
    ('Sucesso', system.attributePartialMax + 1, die - 1),
    ('Crítico', die, die),
  ];
}

String _span(int from, int to) => from == to ? '$from' : '$from–$to';

/// Prévia de 1 linha: "Falha 1–5 • Com problema 6–9 • Sucesso 10–11 • Crítico 12".
String attributeRangesPreview(RpgSystem system) => [for (final (name, from, to) in attributeRanges(system)) '$name ${_span(from, to)}'].join(' • ');

/// Soma dos pontos usados (cada atributo limitado ao máximo).
int attributePointsUsed(RpgSystem system, Map<String, int> attributes) {
  var total = 0;
  for (final name in system.attributes) {
    total += attributeDicePoints(system, attributes[name] ?? 0);
  }
  return total;
}

/// Diálogo "Codex" (1.3.91): no modo dados, as 2 linhas de como rolar; e,
/// em qualquer modo, cada atributo do sistema com a arte, o nome e uma
/// descrição curta (sem descrição quando não há regra). As faixas (Falha,
/// Com problema…) ficam só na prévia do editor de sistema.
/// 2.6.0: na carta de tarô (selo do Codex); [reduceMotion] tira a virada.
Future<void> showAttributeCodex(BuildContext context, RpgSystem system, {bool reduceMotion = false}) => showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final textTheme = Theme.of(dialogContext).textTheme;
        final heading = textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
        return TarotDialog(
          scrollKey: const ValueKey('attribute-codex-dialog'),
          reduceMotion: reduceMotion,
          card: TarotCard(
            seal: TarotSeal.codex,
            title: 'Codex',
            children: [
              Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (system.attributeDiceMode) ...[
                  Text('Dados', key: const ValueKey('codex-dice'), style: heading),
                  const SizedBox(height: 4),
                  Text('Role tantos d${system.attributeDie} quantos forem os pontos do atributo e fique com o maior.'),
                  const SizedBox(height: 4),
                  const Text('0 pontos: rola 2 dados e fica com o menor.', key: ValueKey('roll-zero')),
                  const SizedBox(height: 16),
                ],
                Text('Atributos', key: const ValueKey('codex-attributes'), style: heading),
                for (final name in system.attributes) ...[
                  const SizedBox(height: 10),
                  Row(
                    key: ValueKey('codex-attribute-$name'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AttributeArtIcon(name, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (attributeDescription(name) case final description?) Text(description, style: textTheme.bodySmall),
                        ]),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            ],
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fechar'))],
        );
      },
    );

/// Seletor de pontos (0 ao máximo) do modo dados. [otherPoints] = pontos dos
/// outros atributos (para não passar de [RpgSystem.attributePointsTotal]).
/// Devolve os pontos escolhidos ou null (cancelado).
Future<int?> showAttributePointsPicker(BuildContext context, RpgSystem system, {required String name, required int current, required int otherPoints}) {
  var points = attributeDicePoints(system, current);
  final total = system.attributePointsTotal;
  return showDialog<int>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) {
        final canRaise = points < system.attributeMaxPoints && (total <= 0 || otherPoints + points + 1 <= total);
        return AlertDialog(
          actionsOverflowDirection: VerticalDirection.up,
          title: Text('Editar $name'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                key: const ValueKey('attribute-points-minus'),
                tooltip: 'Menos 1 ponto',
                onPressed: points > 0 ? () => setDialogState(() => points--) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('$points', key: const ValueKey('attribute-points-value'), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              IconButton(
                key: const ValueKey('attribute-points-plus'),
                tooltip: 'Mais 1 ponto',
                onPressed: canRaise ? () => setDialogState(() => points++) : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ]),
            Text('de 0 a ${system.attributeMaxPoints} pontos', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Text(attributeRollText(system, points), key: const ValueKey('attribute-roll-text'), textAlign: TextAlign.center),
            if (total > 0) ...[
              const SizedBox(height: 6),
              Text('Pontos: ${otherPoints + points} de $total', style: Theme.of(context).textTheme.bodySmall),
            ],
          ]),
          actions: [
            OutlinedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, points), child: const Text('Salvar')),
          ],
        );
      },
    ),
  );
}

/// Fração do selo que fica para fora do círculo, embaixo (1.3.92).
const attributeBadgeOutside = .55;

/// Diâmetro-alvo e máximo do medalhão da aba Status (1.3.92).
const attributeMedallionTarget = 92.0;
const attributeMedallionMax = 100.0;

/// Estilos do medalhão (o mesmo cálculo na grade e no cartão).
({TextStyle badge, TextStyle name}) attributeMedallionStyles(BuildContext context, {bool compact = false}) {
  final palette = AbyssPalette.of(context);
  final textTheme = Theme.of(context).textTheme;
  final badge = ((compact ? textTheme.labelLarge : textTheme.titleMedium) ?? const TextStyle()).copyWith(fontWeight: FontWeight.w800, color: palette.cream, height: 1.1);
  final name = ((compact ? textTheme.bodySmall : textTheme.bodyMedium) ?? const TextStyle()).copyWith(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, height: 1.15);
  return (badge: badge, name: name);
}

double _lineHeight(BuildContext context, TextStyle style) => MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14) * (style.height ?? 1.2);

/// Altura do selo (uma linha + 6 de respiro).
double attributeBadgeHeight(BuildContext context, {bool compact = false}) => _lineHeight(context, attributeMedallionStyles(context, compact: compact).badge) + 6;

/// Altura de um medalhão completo de [diameter]: círculo, parte do selo para
/// fora, espaço, nome e uma folga de 3 px (a linha real arredonda para cima).
double attributeMedallionHeight(BuildContext context, double diameter, {bool compact = false}) =>
    diameter + attributeBadgeHeight(context, compact: compact) * attributeBadgeOutside + 4 + _lineHeight(context, attributeMedallionStyles(context, compact: compact).name) + 3;

/// Cartão de atributo em medalhão: o animal dentro de um círculo com borda
/// na cor de destaque da paleta, o valor num selo na base e o nome em Cinzel
/// embaixo. Sem [diameter], o medalhão ocupa o espaço do cartão (até
/// [attributeMedallionMax]); com texto grande ele diminui. Com [diameter]
/// (1.3.92, Em Cena), o tamanho é fixo. O selo nunca corta o número.
class AttributeMedallion extends StatelessWidget {
  final String name;
  final String badge;
  final double? diameter;
  final bool compact;

  const AttributeMedallion({super.key, required this.name, required this.badge, this.diameter, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final styles = attributeMedallionStyles(context, compact: compact);
    final badgeHeight = attributeBadgeHeight(context, compact: compact);
    final nameHeight = _lineHeight(context, styles.name);
    // "2d12 ▼": o "▼" menor e um pouco apagado.
    final zero = badge.endsWith(' ▼');
    final badgeText = zero ? badge.substring(0, badge.length - 2) : badge;
    return LayoutBuilder(builder: (context, constraints) {
      final size = diameter ??
          math.max(18.0, math.min(math.min(constraints.maxWidth * .85, attributeMedallionMax), constraints.maxHeight - nameHeight - badgeHeight * attributeBadgeOutside - 4 - 3));
      final maxBadgeWidth = math.max(1.0, constraints.maxWidth.isFinite ? constraints.maxWidth : size * 2);
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: math.max(size, 1),
            height: size + badgeHeight * attributeBadgeOutside,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
              Container(
                key: const ValueKey('attribute-medallion'),
                width: size,
                height: size,
                decoration: abyssMedallionDecoration(palette),
                // 1.3.92: arte a 85% do círculo, um pouco acima do centro
                // (centro a ~44% da altura), para o selo não cobrir a cabeça.
                alignment: const Alignment(0, -.8),
                child: AttributeArtIcon(name, size: size * .85),
              ),
              Positioned(
                top: size - badgeHeight * (1 - attributeBadgeOutside),
                // Largura do conteúdo (mínimo 44, padding 10), no centro.
                child: Container(
                  key: const ValueKey('attribute-value-badge'),
                  height: badgeHeight,
                  constraints: BoxConstraints(minWidth: math.min(maxBadgeWidth, 44), maxWidth: maxBadgeWidth),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: palette.card,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.goldLight),
                  ),
                  // Sem espaço, o número diminui (nunca é cortado).
                  child: Center(
                    widthFactor: 1,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text.rich(
                        TextSpan(text: badgeText, children: [
                          if (zero)
                            TextSpan(
                              text: ' ▼',
                              style: styles.badge.copyWith(fontSize: (styles.badge.fontSize ?? 14) * .7, color: palette.creamMuted),
                            ),
                        ]),
                        key: const ValueKey('attribute-badge-text'),
                        maxLines: 1,
                        softWrap: false,
                        style: styles.badge,
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 4),
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: styles.name),
        ],
      );
    });
  }
}

/// Círculo do medalhão (borda de 2 px no destaque do tema, gradiente radial
/// escuro e brilho suave estático). Usado pelos atributos e, desde a 1.3.97,
/// pelo brasão de nível do cabeçalho da ficha.
BoxDecoration abyssMedallionDecoration(AbyssPalette palette) => BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: palette.gold, width: 2),
      gradient: RadialGradient(colors: [palette.raised, palette.backgroundBottom], stops: const [.15, 1]),
      boxShadow: [BoxShadow(color: palette.gold.withValues(alpha: .22), blurRadius: 10, spreadRadius: 1)],
    );

/// Medalhões compactos lado a lado (Em Cena, 1.3.92): até 5 numa linha; com
/// mais, linhas equilibradas (no máximo 5 por linha, diferença de no máximo
/// 1). O círculo vai de 60 px até 44 px antes de quebrar em mais linhas.
class AttributeMedallionRow extends StatelessWidget {
  final RpgSystem system;
  final Map<String, int> attributes;
  final void Function(String name) onTap;

  const AttributeMedallionRow({super.key, required this.system, required this.attributes, required this.onTap});

  static const maxPerRow = 5;
  static const largest = 60.0;
  static const smallest = 44.0;
  static const gap = 8.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final names = system.attributes;
      // Quantos cabem numa linha com o círculo no menor tamanho.
      final fit = math.max(1, ((constraints.maxWidth + gap) / (smallest + gap)).floor());
      final rows = attributeEmCenaRows(names.length, math.min(maxPerRow, fit));
      final widest = rows.isEmpty ? 1 : rows.reduce(math.max);
      final slot = (constraints.maxWidth - gap * (widest - 1)) / widest;
      final diameter = slot.clamp(smallest, largest).toDouble();
      final height = attributeMedallionHeight(context, diameter, compact: true);
      var index = 0;
      return Column(children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: gap),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < rows[r]; i++) ...[
              if (i > 0) const SizedBox(width: gap),
              Builder(builder: (context) {
                final name = names[index++];
                final value = attributes[name] ?? 0;
                return SizedBox(
                  key: ValueKey('em-cena-attribute-$name'),
                  width: math.min(slot, diameter + 16),
                  height: height,
                  child: Semantics(
                    container: true,
                    button: true,
                    excludeSemantics: true,
                    label: attributeSemanticsLabel(system, name, value),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(diameter / 2),
                      onTap: () => onTap(name),
                      child: AttributeMedallion(name: name, badge: attributeBadgeText(system, value), diameter: diameter, compact: true),
                    ),
                  ),
                );
              }),
            ],
          ]),
        ],
      ]);
    });
  }
}

/// Linhas do Em Cena: até [perRow] numa linha; com mais, linhas
/// equilibradas (diferença de no máximo 1, as maiores primeiro).
List<int> attributeEmCenaRows(int count, [int perRow = AttributeMedallionRow.maxPerRow]) {
  if (count <= 0) return const [];
  final rows = (count / perRow).ceil();
  final base = count ~/ rows;
  final extra = count % rows;
  return [for (var r = 0; r < rows; r++) base + (r < extra ? 1 : 0)];
}

/// Leitura do cartão: com 0 pontos no modo dados, "Força, 0 pontos, rola
/// 2d12 e fica com o menor"; senão "Força, 3d12" ou "Força, 18".
String attributeSemanticsLabel(RpgSystem system, String name, int value) {
  if (system.attributeDiceMode && attributeDicePoints(system, value) == 0) {
    return '$name, 0 pontos, rola 2d${system.attributeDie} e fica com o menor';
  }
  return '$name, ${attributeBadgeText(system, value)}';
}
