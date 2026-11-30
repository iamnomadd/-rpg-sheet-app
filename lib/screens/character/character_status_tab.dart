part of 'character_screen.dart';

/// Aplica os valores da folha do recurso na ficha, com o máximo em [0, 999999]
/// e o atual em [0, máximo]. Vida e Energia também atualizam hp/maxHp e
/// energy/maxEnergy.
void _applyResourceValues(Character c, String name, ResourceValues values) {
  final newMax = values.max.clamp(0, 999999);
  c.resourceMaxValues[name] = newMax;
  c.resourceValues[name] = values.current.clamp(0, newMax);
  if (name.toLowerCase() == 'vida') { c.maxHp = newMax; c.hp = c.resourceValues[name]!; }
  if (name.toLowerCase() == 'energia') { c.maxEnergy = newMax; c.energy = c.resourceValues[name]!; }
}

class _AttributesResourcesTab extends StatelessWidget {
  final Character character;
  final RpgSystem system;
  final Future<void> Function(Character, String) onEditAttribute;
  final Future<void> Function(Character, String, int) onChangeResource;
  final Future<void> Function(Character, String) onEditResource;

  const _AttributesResourcesTab({
    required this.character,
    required this.system,
    required this.onEditAttribute,
    required this.onChangeResource,
    required this.onEditResource,
  });

  @override
  Widget build(BuildContext context) {
    final themeId = context.watch<AppState>().themeId;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Título da aba (1.3.80): Cinzel com ornamento, sem ícone. 1.3.90: no
        // modo dados, o botão "Como rolar" ao lado.
        if (!system.attributeDiceMode)
          const AbyssTabTitle('Atributos')
        else
          // Wrap: com texto grande, o botão desce para a linha de baixo.
          Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const AbyssTabTitle('Atributos'),
            OutlinedButton.icon(
              key: const ValueKey('attribute-roll-help'),
              style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 10)),
              onPressed: () => showAttributeRollHelp(context, system),
              icon: const Icon(Icons.info_outline, size: 18),
              label: const Text('Como rolar'),
            ),
          ]),
        if (system.attributeDiceMode && system.attributePointsTotal > 0) ...[
          const SizedBox(height: 4),
          Builder(builder: (context) {
            final used = attributePointsUsed(system, character.attributes);
            final over = used > system.attributePointsTotal;
            return Text(
              'Pontos: $used de ${system.attributePointsTotal}',
              key: const ValueKey('attribute-points-total'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: over ? Theme.of(context).colorScheme.error : null, fontWeight: over ? FontWeight.w700 : null),
            );
          }),
        ],
        const SizedBox(height: 10),
        if (system.attributes.isEmpty)
          const Text('Este sistema não possui atributos configurados.')
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: system.attributes.length,
            gridDelegate: abyssAttributeGridDelegate(context),
            itemBuilder: (_, index) {
              final name = system.attributes[index];
              final value = character.attributes[name] ?? 0;
              return Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onEditAttribute(character, name),
                  child: Padding(
                    padding: abyssCardInset,
                    // 1.3.90: medalhão com o animal, o valor no selo e o nome em Cinzel.
                    child: AttributeMedallion(
                      name: name,
                      badge: attributeBadgeText(system, value),
                      hint: attributeZeroHint(system, value),
                    ),
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 24),
        const AbyssTabTitle('Recursos'),
        const SizedBox(height: 10),
        if (system.resources.isEmpty)
          const Text('Este sistema não possui recursos configurados.'),
        ...system.resources.map((name) {
          final value = character.resourceValues[name] ?? 0;
          final max = character.resourceMaxValues[name] ?? 0;
          final progress = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
          return Card(
            margin: cardSpacingMargin,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      ThemedResourceIcon(themeId, name, fallbackIcon: name.toLowerCase() == 'vida'
                          ? themedIcon(themeId, 'resources')
                          : Icons.bolt),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                        onPressed: () => onChangeResource(character, name, -1),
                        icon: const Icon(Icons.remove),
                      ),
                      Text('$value / $max'),
                      IconButton(
                        onPressed: () => onChangeResource(character, name, 1),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  ResourceBarTapTarget(
                    label: name,
                    onTap: () => onEditResource(character, name),
                    child: _ThemedResourceBar(
                      value: progress,
                      themeId: themeId,
                      secondary: name.toLowerCase() != 'vida',
                      resourceName: name,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _ThemedResourceBar extends StatelessWidget {
  final double value;
  final String themeId;
  final bool secondary;

  /// Nome do recurso (só para a cor da barra no Abissal).
  final String resourceName;

  const _ThemedResourceBar({
    required this.value,
    required this.themeId,
    this.secondary = false,
    this.resourceName = '',
  });

  @override
  Widget build(BuildContext context) {
    // O número flutuante (mudanças feitas pelo jogador) fica por cima da barra.
    return FloatingResourceDelta(
      resource: resourceName,
      child: AbyssResourceBar(value: value, secondary: secondary, colors: abyssResourceBarColors(resourceName)),
    );
  }
}
