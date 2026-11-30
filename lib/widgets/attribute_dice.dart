// 1.3.90 — atributos por dados (pega o maior) e o cartão em medalhão.
// O app não rola dados: só mostra o que rolar.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/abyss_attribute_art.dart';
import '../app/abyss_theme.dart';
import '../models/rpg_system.dart';

/// Pontos mostrados no modo dados: o valor salvo limitado a 0..máximo. O
/// valor salvo só muda quando o jogador edita.
int attributeDicePoints(RpgSystem system, int value) => value.clamp(0, system.attributeMaxPoints).toInt();

/// Texto do selo: no modo dados, "3d12" (ou "0"); no modo valor, o número.
String attributeBadgeText(RpgSystem system, int value) {
  if (!system.attributeDiceMode) return '$value';
  final points = attributeDicePoints(system, value);
  return points == 0 ? '0' : '${points}d${system.attributeDie}';
}

/// Linha pequena abaixo do nome com 0 pontos: "2d12 • menor"; senão null.
String? attributeZeroHint(RpgSystem system, int value) =>
    system.attributeDiceMode && attributeDicePoints(system, value) == 0 ? '2d${system.attributeDie} • menor' : null;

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

const _rangeTexts = {
  'Falha': 'Não consegue e a cena complica.',
  'Com problema': 'Consegue, mas com um custo ou uma reviravolta.',
  'Sucesso': 'Consegue sem problemas.',
  'Crítico': 'Consegue e escolhe um bônus (dano extra, reposicionar, desarmar, ajudar um aliado ou +1 dado na próxima ação).',
};

/// Diálogo "Como rolar" com a tabela das faixas do sistema.
Future<void> showAttributeRollHelp(BuildContext context, RpgSystem system) => showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Como rolar'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Role tantos d${system.attributeDie} quantos forem os pontos do atributo e fique com o maior.'),
              const SizedBox(height: 12),
              for (final (name, from, to) in attributeRanges(system)) ...[
                Text('$name (${_span(from, to)})', key: ValueKey('roll-range-$name'), style: Theme.of(dialogContext).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                Text(_rangeTexts[name]!),
                const SizedBox(height: 8),
              ],
              const Text('0 pontos: rola 2 dados e fica com o menor.', key: ValueKey('roll-zero')),
            ],
          ),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fechar'))],
      ),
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

/// Cartão de atributo em medalhão: o animal dentro de um círculo com borda
/// na cor de destaque da paleta, o valor num selo na base e o nome em Cinzel
/// embaixo. O medalhão diminui para caber; o selo nunca corta o número.
class AttributeMedallion extends StatelessWidget {
  final String name;
  final String badge;
  final String? hint;

  const AttributeMedallion({super.key, required this.name, required this.badge, this.hint});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    final badgeStyle = (textTheme.titleMedium ?? const TextStyle()).copyWith(fontWeight: FontWeight.w800, color: palette.cream, height: 1.1);
    final nameStyle = (textTheme.bodyMedium ?? const TextStyle()).copyWith(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, height: 1.15);
    final hintStyle = (textTheme.labelSmall ?? const TextStyle()).copyWith(color: palette.creamMuted, height: 1.1);
    double lineHeight(TextStyle style) => scaler.scale(style.fontSize ?? 14) * (style.height ?? 1.2);
    final badgeHeight = lineHeight(badgeStyle) + 6;
    final nameHeight = lineHeight(nameStyle);
    final hintHeight = hint == null ? 0.0 : lineHeight(hintStyle) + 1;
    return LayoutBuilder(builder: (context, constraints) {
      // Espaço do medalhão: o que sobra depois do nome, da dica e da metade
      // do selo que fica para fora.
      // Folga de 3 px: a altura real da linha arredonda um pouco para cima.
      final free = constraints.maxHeight - nameHeight - hintHeight - badgeHeight / 2 - 4 - 3;
      final diameter = math.max(18.0, math.min(math.min(constraints.maxWidth * .62, 72.0), free));
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: math.max(diameter, 1),
            height: diameter + badgeHeight / 2,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
              Container(
                key: const ValueKey('attribute-medallion'),
                width: diameter,
                height: diameter,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.gold, width: 2),
                  gradient: RadialGradient(colors: [palette.raised, palette.backgroundBottom], stops: const [.15, 1]),
                  boxShadow: [BoxShadow(color: palette.gold.withValues(alpha: .22), blurRadius: 10, spreadRadius: 1)],
                ),
                alignment: Alignment.center,
                child: AttributeArtIcon(name, size: diameter * .75),
              ),
              Positioned(
                top: diameter - badgeHeight / 2,
                child: Container(
                  key: const ValueKey('attribute-value-badge'),
                  height: badgeHeight,
                  constraints: BoxConstraints(minWidth: math.min(constraints.maxWidth, 34), maxWidth: math.max(1.0, constraints.maxWidth)),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.card,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.goldLight),
                  ),
                  // Sem espaço, o número diminui (nunca é cortado).
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(badge, maxLines: 1, softWrap: false, style: badgeStyle)),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 4),
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: nameStyle),
          if (hint != null) Text(hint!, key: const ValueKey('attribute-zero-hint'), maxLines: 1, overflow: TextOverflow.ellipsis, style: hintStyle),
        ],
      );
    });
  }
}
