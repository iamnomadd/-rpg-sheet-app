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

  /// Cartão de um atributo: medalhão com o animal, o valor no selo e o nome.
  Widget _attributeCard(String name) {
    final value = character.attributes[name] ?? 0;
    return Card(
      key: ValueKey('attribute-card-$name'),
      margin: EdgeInsets.zero,
      // 1.3.92: leitura com a regra do 0 ("0 pontos, rola 2d12 e fica com o menor").
      child: Semantics(
        container: true,
        button: true,
        excludeSemantics: true,
        label: attributeSemanticsLabel(system, name, value),
        onTap: () => onEditAttribute(character, name),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onEditAttribute(character, name),
          child: Padding(
            padding: abyssCardInset,
            child: AttributeMedallion(name: name, badge: attributeBadgeText(system, value)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeId = context.select<AppState, String>((s) => s.themeId);
    final resources = sheetResourceNames(system, character, npc: SheetSourceScope.isNpc(context));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Título da aba (1.3.80): Cinzel com ornamento, sem ícone. 1.3.91: o
        // botão "Códice" ao lado, nos dois modos, quando há atributos.
        if (system.attributes.isEmpty)
          const AbyssTabTitle('Atributos')
        else
          // 1.3.93: o Códice no canto direito (com texto grande, desce de linha
          // e continua à direita).
          AbyssTitleRow(title: const AbyssTabTitle('Atributos'), actions: [
            OutlinedButton.icon(
              key: const ValueKey('attribute-codex'),
              onPressed: () => showAttributeCodex(context, system, reduceMotion: context.read<AppState>().reduceAnimations),
              icon: const Icon(Icons.menu_book_outlined, size: 18),
              label: const Text('Codex'),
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
          // 1.3.91: 2 por linha no máximo, com a mesma largura e altura de
          // antes; 1 centralizado, 3 em triângulo, 4 em quadrado, 5 como a
          // face 5 do dado; com 6 ou mais, a sobra da última linha centralizada.
          LayoutBuilder(builder: (context, constraints) {
            // 1.3.92: altura própria desta grade, para o medalhão ter ~92 px.
            final extent = (abyssAttributeCardInsetHeight + attributeMedallionHeight(context, attributeMedallionTarget)).ceilToDouble();
            final width = (constraints.maxWidth - abyssAttributeGridSpacing) / 2;
            final rows = attributeLayoutRows(system.attributes.length);
            var index = 0;
            return Column(children: [
              for (var r = 0; r < rows.length; r++) ...[
                if (r > 0) const SizedBox(height: abyssAttributeGridSpacing),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < rows[r]; i++) ...[
                    if (i > 0) const SizedBox(width: abyssAttributeGridSpacing),
                    SizedBox(width: width, height: extent, child: _attributeCard(system.attributes[index++])),
                  ],
                ]),
              ],
            ]);
          }),
        const SizedBox(height: 24),
        const AbyssTabTitle('Recursos'),
        const SizedBox(height: 10),
        if (resources.isEmpty)
          const Text('Este sistema não possui recursos configurados.'),
        ...resources.map((name) {
          final value = character.resourceValues[name] ?? 0;
          final max = character.resourceMaxValues[name] ?? 0;
          final progress = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
          return Card(
            margin: cardSpacingMargin,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  // 1.3.94: sem estouro com texto grande em tela estreita. O
                  // nome encolhe com reticências e o "atual / máximo" reduz
                  // (scaleDown) só quando não cabe; os botões −/+ ficam como
                  // antes (área de toque de 48 px).
                  LayoutBuilder(builder: (context, constraints) => Row(
                    children: [
                      ThemedResourceIcon(themeId, name, fallbackIcon: name.toLowerCase() == 'vida'
                          ? themedIcon(themeId, 'resources')
                          : Icons.bolt),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                        onPressed: () => onChangeResource(character, name, -1),
                        icon: const Icon(Icons.remove),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: constraints.maxWidth * .4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('$value / $max', key: ValueKey('resource-value-$name'), maxLines: 1, softWrap: false),
                        ),
                      ),
                      IconButton(
                        onPressed: () => onChangeResource(character, name, 1),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  )),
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

/// 2.16.0: recursos da aba Status. Os do sistema e, no modo NPC, também os
/// salvos na ficha que não existem no sistema (NPCs antigos), depois deles.
/// Extras zerados (atual e máximo 0) ficam de fora. O sistema não muda.
List<String> sheetResourceNames(RpgSystem system, Character c, {required bool npc}) {
  if (!npc) return system.resources;
  final extras = <String>[];
  for (final name in [...c.resourceValues.keys, ...c.resourceMaxValues.keys]) {
    if (name.trim().isEmpty || system.resources.contains(name) || extras.contains(name)) continue;
    // Sem a 'Energia' 0/0 que o fromJson cria nas fichas sem esse recurso.
    if ((c.resourceValues[name] ?? 0) == 0 && (c.resourceMaxValues[name] ?? 0) == 0) continue;
    extras.add(name);
  }
  return [...system.resources, ...extras];
}
