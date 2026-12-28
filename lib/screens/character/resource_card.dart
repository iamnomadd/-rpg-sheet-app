// 2.18.0 — card único de recurso (Vida e os demais) do Em Cena (celular e
// tablet) e da aba Status, inclusive no modo NPC. Da esquerda para a direita:
// ícone de 28 px centralizado na altura; coluna com o nome em negrito e
// "atual / máximo" na mesma linha e a barra logo abaixo; botões − e +.
// Medidas: padding 12 à esquerda, 8 em cima, 9 embaixo, 6 à direita; barra
// de 9 px sem o ponto lateral; card de ~52 px. Tocar no nome, no valor ou na
// barra abre o mesmo ajuste de antes (mesma descrição para o leitor de tela);
// o número flutuante fica sobre a barra.
import 'package:flutter/material.dart';

import '../../app/abyss_resource_art.dart';
import '../../app/abyss_theme.dart';
import '../../app/theme.dart';
import 'resource_delta.dart';
import 'resource_quick_adjust.dart';

/// Medidas do card de recurso.
const resourceCardIconSize = 28.0;
const resourceCardBarHeight = 9.0;
const resourceCardButtonSize = 44.0;
const resourceCardPadding = EdgeInsets.fromLTRB(12, 8, 6, 9);

class ResourceCard extends StatelessWidget {
  final String themeId;
  final String name;

  /// Nome mostrado (o do recurso, salvo onde o card tem outro título).
  final String? title;
  final int value;
  final int max;
  final bool secondary;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onEdit;

  /// Chave do texto "atual / máximo" (a aba Status usa resource-value-…).
  final Key? valueKey;
  final EdgeInsetsGeometry? margin;

  const ResourceCard({
    super.key,
    required this.themeId,
    required this.name,
    this.title,
    required this.value,
    required this.max,
    required this.secondary,
    required this.onDecrease,
    required this.onIncrease,
    required this.onEdit,
    this.valueKey,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final progress = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    final textStyle = Theme.of(context).textTheme.bodyLarge ?? const TextStyle();
    // O mesmo alvo de toque de antes (ResourceBarTapTarget, "Ajustar …"),
    // agora com nome, valor e barra; os 6 px dele + 2/3 daqui = 8 em cima e
    // 9 embaixo.
    final info = ResourceBarTapTarget(
      key: ValueKey('resource-card-adjust-$name'),
      label: name,
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 3),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Nome e valor em nó próprio: o botão continua "Ajustar …".
          Semantics(
              container: true,
              child: LayoutBuilder(
                  builder: (context, constraints) => Row(children: [
                        Expanded(
                          child: Text(title ?? name, maxLines: 1, overflow: TextOverflow.ellipsis, style: textStyle.copyWith(fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 8),
                        // O valor só encolhe quando não cabe: o nome cede primeiro (reticências)
                        // até ficar com 48 px.
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: (constraints.maxWidth - 8 - 48).clamp(0.0, double.infinity)),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('$value / $max', key: valueKey, maxLines: 1, softWrap: false, style: textStyle),
                          ),
                        ),
                      ]))),
          const SizedBox(height: 2),
          FloatingResourceDelta(
            resource: name,
            child: AbyssResourceBar(
              value: progress,
              secondary: secondary,
              colors: abyssResourceBarColors(name),
              showDot: false,
              height: resourceCardBarHeight,
            ),
          ),
        ]),
      ),
    );
    Widget button(String tooltip, IconData icon, VoidCallback onPressed) => SizedBox.square(
          dimension: resourceCardButtonSize,
          child: IconButton(
            tooltip: tooltip,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: resourceCardButtonSize, height: resourceCardButtonSize),
            onPressed: onPressed,
            icon: Icon(icon),
          ),
        );
    return Card(
      margin: margin,
      child: Padding(
        padding: EdgeInsets.only(left: resourceCardPadding.left, right: resourceCardPadding.right),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox.square(
            dimension: resourceCardIconSize,
            child: FittedBox(
              child: ThemedResourceIcon(themeId, name, size: resourceCardIconSize, fallbackIcon: secondary ? Icons.bolt : themedIcon(themeId, 'resources')),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: info),
          const SizedBox(width: 4),
          button('Diminuir', Icons.remove, onDecrease),
          button('Aumentar', Icons.add, onIncrease),
        ]),
      ),
    );
  }
}
