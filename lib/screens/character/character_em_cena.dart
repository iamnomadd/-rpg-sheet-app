part of 'character_screen.dart';

/// Cards do Em Cena, na ordem padrão ('skillTree' entra no fim).
/// 2.0.6: sem o card "Sessão" ('sessionOverview'); numa ordem salva antiga o
/// id é ignorado por [_normalizedGeneralOrder].
const _generalCardIds = ['combatCharacter', 'health', 'energy', 'conditions', 'quickActions', 'attributes', 'abilities', 'inventory', 'skillTree'];

/// Nomes dos cards no Personalizar do Em Cena.
const _generalCardLabels = {
  'combatCharacter': 'Personagem 2D',
  'health': 'Vida',
  'energy': 'Energia',
  'conditions': 'Condições',
  'quickActions': 'Ações',
  'attributes': 'Atributos',
  'skillTree': 'Árvore de Habilidades',
  'abilities': 'Habilidades fixadas',
  'inventory': 'Itens fixados',
};

/// Ordem salva do Em Cena (só ids válidos, sem repetir) + os que faltam no fim.
List<String> _normalizedGeneralOrder(Character c) {
  final order = <String>[];
  for (final id in c.generalOrder) {
    if (_generalCardIds.contains(id) && !order.contains(id)) order.add(id);
  }
  for (final id in _generalCardIds) {
    if (!order.contains(id)) order.add(id);
  }
  return order;
}

/// Folha "Personalizar": lista arrastável com um SwitchListTile por item e o
/// botão Salvar. Devolve {'order': [...], 'hidden': [...]} ou null.
Future<Map<String, dynamic>?> _showCustomizeSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required List<String> order,
  required Set<String> hidden,
  required Map<String, String> labels,
  double height = 420,
}) {
  final items = List<String>.from(order);
  final off = <String>{...hidden};
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SafeArea(
        child: SizedBox(
          height: height,
          child: Column(
            children: [
              ListTile(
                title: Text(title),
                subtitle: Text(subtitle),
              ),
              Expanded(
                child: ReorderableListView(
                  onReorder: (oldIndex, newIndex) {
                    setSheet(() {
                      if (newIndex > oldIndex) newIndex--;
                      final item = items.removeAt(oldIndex);
                      items.insert(newIndex, item);
                    });
                  },
                  children: [
                    for (final item in items)
                      SwitchListTile(
                        key: ValueKey(item),
                        value: !off.contains(item),
                        onChanged: (visible) => setSheet(() {
                          if (visible) { off.remove(item); } else { off.add(item); }
                        }),
                        title: Text(labels[item] ?? item),
                        secondary: const Icon(Icons.drag_handle),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, {'order': items, 'hidden': off.toList()}),
                    child: const Text('Salvar'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _GeneralTab extends StatelessWidget {
  final Character character;
  final RpgSystem system;
  final Future<void> Function(Character, List<String> order, List<String> hidden) onSaveLayout;
  final Future<void> Function(Character, String, int) onChangeResource;
  final Future<void> Function(Character, String) onEditResource;
  final Future<void> Function(Character, String) onEditAttribute;

  const _GeneralTab({
    required this.character,
    required this.system,
    required this.onSaveLayout,
    required this.onChangeResource,
    required this.onEditResource,
    required this.onEditAttribute,
  });

  Widget _compactLines(List<String> lines, String emptyText) {
    if (lines.isEmpty) return Text(emptyText);
    return Text(lines.take(5).join('\n'));
  }

  String _lifeResourceName() {
    for (final name in system.resources) {
      if (name.toLowerCase() == 'vida') return name;
    }
    return system.resources.isNotEmpty ? system.resources.first : '';
  }

  Widget _resourceSummaryCard(
    BuildContext context, {
    required String keyId,
    required String title,
    required String resourceName,
    required bool secondary,
  }) {
    final theme = Theme.of(context);
    final value = resourceName.isEmpty ? 0 : (character.resourceValues[resourceName] ?? 0);
    final max = resourceName.isEmpty ? 0 : (character.resourceMaxValues[resourceName] ?? 0);
    final progress = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    final themeId = context.select<AppState, String>((s) => s.themeId);
    return Card(
      key: ValueKey('general-$keyId'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 1.3.98: com texto grande em tela estreita, o "atual / máximo" reduz
          // (scaleDown) em vez de empurrar a linha para fora do cartão.
          LayoutBuilder(builder: (context, constraints) => Row(children: [
            ThemedResourceIcon(themeId, resourceName.isNotEmpty ? resourceName : title, fallbackIcon: secondary ? Icons.bolt : themedIcon(themeId, 'resources')),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold))),
            if (resourceName.isNotEmpty) ...[
              IconButton(
                tooltip: 'Diminuir',
                visualDensity: VisualDensity.compact,
                onPressed: () => onChangeResource(character, resourceName, -1),
                icon: const Icon(Icons.remove),
              ),
              // Reserva: ícone (até 40) + 8 + os dois botões (40 cada) + 40 do nome.
              _fittedTrailing(constraints, Text('$value / $max', style: theme.textTheme.titleMedium), reserved: 40 + 8 + 80 + 40),
              IconButton(
                tooltip: 'Aumentar',
                visualDensity: VisualDensity.compact,
                onPressed: () => onChangeResource(character, resourceName, 1),
                icon: const Icon(Icons.add),
              ),
            ],
          ])),
          if (resourceName.isEmpty) ...[
            const SizedBox(height: 8),
            const Text('Nenhum recurso configurado.'),
          ],
          const SizedBox(height: 8),
          if (resourceName.isNotEmpty)
            ResourceBarTapTarget(
              label: resourceName,
              onTap: () => onEditResource(character, resourceName),
              child: _ThemedResourceBar(
                value: progress,
                themeId: themeId,
                secondary: secondary,
                resourceName: resourceName.isNotEmpty ? resourceName : title,
              ),
            ),
        ]),
      ),
    );
  }

  Widget _verticalSummaryItems(BuildContext context, List<String> names, Map<String, Map<String, dynamic>> details, {required bool ability}) {
    if (names.isEmpty) {
      return Text(
        ability ? 'Toque na ★ em Habilidades para fixar aqui.' : 'Toque na ★ no Inventário para fixar itens aqui.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    final compact = context.select<AppState, bool>((s) => s.compactMode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: names.take(5).map((name) {
        final d = details[name] ?? const <String, dynamic>{};
        final category = d['category']?.toString().trim().isNotEmpty == true ? d['category'].toString() : (ability ? 'Habilidade' : 'Outro');
        final damage = d['damage']?.toString().trim() ?? '';
        final qty = d['quantity']?.toString() ?? '';
        final ammo = d['ammo']?.toString() ?? '';
        final ammoMax = d['ammoMax']?.toString() ?? '';
        final cost = d['cost']?.toString() ?? '';
        final resource = d['resource']?.toString() ?? 'Energia';
        final durationType = d['durationType']?.toString() ?? '';
        final turns = d['turns']?.toString() ?? '';
        // 1.3.99: tocar no item fixado mostra a descrição (o mesmo painel das
        // ações rápidas).
        return ItemDetailsTapTarget(
          character: character,
          name: name,
          ability: ability,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
          padding: EdgeInsets.only(bottom: compact ? 6 : 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(category, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (damage.isNotEmpty) Text('Dano: $damage'),
            if (!ability && category == 'Consumível') Text('Quantidade: ${qty.isEmpty ? '1' : qty}'),
            // 1.3.99: só arma que usa munição (com munição máxima) mostra a contagem.
            if (!ability && category == 'Arma' && itemUsesAmmo(name, d) && (int.tryParse(ammoMax) ?? 0) > 0) Text('Munição: ${ammo.isEmpty ? ammoMax : ammo}/$ammoMax'),
            if (ability && category == 'Magia' && cost.isNotEmpty) Text('Custo: $cost $resource'),
            if (ability && durationType == 'turns' && turns.isNotEmpty) Text('Duração: $turns turno(s)'),
            if (ability && durationType == 'instant') const Text('Duração: Instantânea'),
          ]),
        ),
        );
      }).toList(),
    );
  }


  Widget _summaryCard(BuildContext context, String id) {
    final themeId = context.select<AppState, String>((s) => s.themeId);
    switch (id) {
      case 'combatCharacter':
        return _ActionsTab(
          character: character,
          system: system,
          embedded: true,
          showCombat: true,
          showResources: false,
          showConditions: false,
          showQuickActions: false,
        );
      case 'conditions':
        return Card(
          key: const ValueKey('general-conditions'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: _ActionsTab(
              character: character,
              system: system,
              embedded: true,
              showCombat: false,
              showResources: false,
              showConditions: true,
              showQuickActions: false,
            ),
          ),
        );
      case 'quickActions':
        return _ActionsTab(
          character: character,
          system: system,
          embedded: true,
          showCombat: false,
          showResources: false,
          showConditions: false,
          showQuickActions: true,
        );
      case 'attributes':
        return Card(
          key: const ValueKey('general-attributes'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // 1.3.98: o título pode quebrar com texto grande.
              Row(children: [ThemedSectionIcon(themeId, 'attributes'), const SizedBox(width: 8), const Flexible(child: Text('Atributos', style: TextStyle(fontWeight: FontWeight.bold)))]),
              const SizedBox(height: 10),
              if (system.attributes.isEmpty)
                const Text('Nenhum atributo configurado.')
              else
                // 1.3.92: medalhões compactos lado a lado (mesmo desenho da aba
                // Status); o toque abre a mesma edição.
                AttributeMedallionRow(system: system, attributes: character.attributes, onTap: (name) => onEditAttribute(character, name)),
            ]),
          ),
        );
      case 'health':
        final resource = _lifeResourceName();
        return _resourceSummaryCard(
          context,
          keyId: 'health',
          title: resource.isEmpty ? 'Vida' : resource,
          resourceName: resource,
          secondary: false,
        );
      case 'energy':
        // Todos os recursos do sistema além da vida, na ordem do sistema.
        final resources = secondaryResourceNames(system, _lifeResourceName());
        if (resources.isEmpty) {
          return _resourceSummaryCard(
            context,
            keyId: 'energy',
            title: 'Energia',
            resourceName: '',
            secondary: true,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < resources.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _resourceSummaryCard(
                context,
                keyId: i == 0 ? 'energy' : 'resource-${resources[i]}',
                title: resources[i],
                resourceName: resources[i],
                secondary: true,
              ),
            ],
          ],
        );
      case 'skillTree':
        final unlocked = character.skillTree.where((node) => node['unlocked'] == true).toList();
        final names = unlocked.map((node) => node['name']?.toString() ?? 'Habilidade').where((name) => name.isNotEmpty).toList();
        return Card(
          key: const ValueKey('general-skill-tree'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                ThemedSectionIcon(themeId, 'skillTree'),
                const SizedBox(width: 8),
                const Expanded(child: Text('Árvore de Habilidades', style: TextStyle(fontWeight: FontWeight.bold))),
                Text('${unlocked.length}/${character.skillTree.length}'),
              ]),
              if (character.skillTreeBranches.isNotEmpty) Text('${character.skillTreeBranches.length} ramo(s)', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              _compactLines(names, character.skillTree.isEmpty ? 'Nenhuma skill criada.' : 'Nenhuma skill desbloqueada.'),
            ]),
          ),
        );
      case 'inventory':
        final lines = character.inventory.where((name) => character.inventoryDetails[name]?['showInScene'] == true).toList();
        return Card(
          key: const ValueKey('general-inventory'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LayoutBuilder(builder: (context, constraints) => Row(children: [ThemedSectionIcon(themeId, 'inventory'), const SizedBox(width: 8), const Expanded(child: Text('Itens fixados', style: TextStyle(fontWeight: FontWeight.bold))), const SizedBox(width: 8), _fittedTrailing(constraints, Text('${lines.length} fixado(s)'), reserved: 40 + 8 + 8 + 40)])),
              const SizedBox(height: 8),
              _verticalSummaryItems(context, lines, character.inventoryDetails, ability: false),
            ]),
          ),
        );
      case 'abilities':
        final lines = character.abilities.where((name) => character.abilityDetails[name]?['showInScene'] == true).toList();
        return Card(
          key: const ValueKey('general-abilities'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LayoutBuilder(builder: (context, constraints) => Row(children: [ThemedSectionIcon(themeId, 'abilities'), const SizedBox(width: 8), const Expanded(child: Text('Habilidades fixadas', style: TextStyle(fontWeight: FontWeight.bold))), const SizedBox(width: 8), _fittedTrailing(constraints, Text('${lines.length} fixado(s)'), reserved: 40 + 8 + 8 + 40)])),
              const SizedBox(height: 8),
              _verticalSummaryItems(context, lines, character.abilityDetails, ability: true),
            ]),
          ),
        );
      default:
        return const SizedBox.shrink(key: ValueKey('general-unknown'));
    }
  }

  Future<void> _customize(BuildContext context) async {
    final screen = MediaQuery.sizeOf(context).height;
    final result = await _showCustomizeSheet(
      context,
      title: 'Personalizar Em Cena',
      subtitle: 'Arraste os cards e escolha quais aparecem.',
      order: [for (final id in _normalizedGeneralOrder(character)) if (!(SheetSourceScope.isNpc(context) && id == 'combatCharacter')) id],
      hidden: {...character.hiddenGeneralCards},
      labels: _generalCardLabels,
      height: math.min(560.0, screen * .85),
    );
    if (result == null) return;
    await onSaveLayout(character, List<String>.from(result['order']), List<String>.from(result['hidden']));
  }

  @override
  Widget build(BuildContext context) {
    // 2.15.0: no modo NPC não há personagem 2D.
    final npc = SheetSourceScope.isNpc(context);
    final visible = _normalizedGeneralOrder(character).where((id) => !character.hiddenGeneralCards.contains(id) && !(npc && id == 'combatCharacter')).toList();
    // 2.16.0: a partir do tablet, o personagem 2D e as barras de recursos
    // (Vida e Energia) ficam lado a lado, no lugar do 2D.
    return LayoutBuilder(builder: (context, constraints) {
    final bars = isTabletOrLarger(constraints.maxWidth) && visible.contains('combatCharacter')
        ? [for (final id in visible) if (id == 'health' || id == 'energy') id]
        : const <String>[];
    return SingleChildScrollView(
      key: const ValueKey('em-cena-scroll'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // 1.3.92: título "Resumo" como nas outras abas, com o Personalizar
        // na mesma linha, à direita.
        // 1.3.93: a ação encostada na borda direita, como nas outras abas.
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          const Expanded(child: AbyssTabTitle('Resumo')),
          AbyssTitleIconButton(tooltip: 'Personalizar', onPressed: () => _customize(context), icon: Icons.tune, size: 20),
        ]),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Nenhum card visível. Toque em Personalizar para escolher.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
        for (final id in visible)
          if (bars.isNotEmpty && id == 'combatCharacter')
            Padding(
              key: const ValueKey('general-item-combat-row'),
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: KeyedSubtree(key: ValueKey('general-item-$id'), child: _summaryCard(context, id))),
                const SizedBox(width: 10),
                Expanded(child: Column(children: [
                  for (final (i, bar) in bars.indexed)
                    Padding(
                      key: ValueKey('general-item-$bar'),
                      padding: EdgeInsets.only(bottom: i == bars.length - 1 ? 0 : 10),
                      child: _summaryCard(context, bar),
                    ),
                ])),
              ]),
            )
          else if (!bars.contains(id))
            Padding(
              key: ValueKey('general-item-$id'),
              padding: const EdgeInsets.only(bottom: 10),
              child: _summaryCard(context, id),
            ),
      ]),
    );
    });
  }
}

/// Cabeçalho da ficha (1.3.97): brasão de nível à esquerda; à direita o nome
/// (Cinzel), raça • classe • deslocamento (só o que estiver preenchido) e o
/// sistema em texto pequeno; embaixo, uma linha que some para a direita.
class _Header extends StatelessWidget {
  final Character character;
  final RpgSystem system;
  final VoidCallback onEditLevel;
  /// 2.4.0: toque no bloco do nome ("Editar dados").
  final VoidCallback onEdit;
  /// 2.4.0: ações à direita do nome (antes na barra do topo).
  final Widget actions;
  const _Header({super.key, required this.character, required this.system, required this.onEditLevel, required this.onEdit, required this.actions});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return Padding(
      // 2.4.0: com a seta de voltar no topo, menos espaço em cima.
      padding: EdgeInsets.fromLTRB(18, canPop ? 4 : 14, 18, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _HeaderBackButton(),
        LayoutBuilder(builder: (context, constraints) {
          // 64 px; em tela estreita, até 52.
          final crest = (constraints.maxWidth * .2).clamp(52.0, 64.0);
          return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            LevelCrest(level: character.level, diameter: crest, onTap: onEditLevel),
            const SizedBox(width: 10),
            Expanded(child: _HeaderNameBlock(character: character, system: system, onEdit: onEdit)),
            const SizedBox(width: 4),
            actions,
          ]);
        }),
        const SizedBox(height: 12),
        // Linha fina no destaque do tema, sumindo para a direita.
        Container(
          key: const ValueKey('sheet-header-rule'),
          height: 1,
          decoration: BoxDecoration(gradient: LinearGradient(colors: [palette.gold.withValues(alpha: .7), palette.gold.withValues(alpha: 0)])),
        ),
      ]),
    );
  }
}

/// Brasão de nível (1.3.97): o círculo do medalhão dos atributos com o nível
/// grande e "NÍVEL" em Cinzel. Tocar abre o diálogo "Nível".
class LevelCrest extends StatelessWidget {
  final int level;
  final double diameter;
  final VoidCallback? onTap;
  const LevelCrest({super.key, required this.level, this.diameter = 64, this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final cinzel = TextStyle(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, color: palette.goldLight);
    return Semantics(
      button: true,
      label: 'Nível $level. Toque para alterar',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('level-crest'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: diameter,
          height: diameter,
          decoration: abyssMedallionDecoration(palette),
          padding: EdgeInsets.all(diameter * .14),
          // O conteúdo diminui (nunca estoura) com texto grande ou 3 dígitos.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$level', key: const ValueKey('level-crest-number'), style: cinzel.copyWith(fontSize: 24, height: 1.05)),
              Text('NÍVEL', style: cinzel.copyWith(fontSize: 8, letterSpacing: 1.2, height: 1.2, color: palette.creamMuted)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Diálogo "Nível" (1.3.97): o número grande, − e + (1 a 999, a mesma faixa
/// do editor de dados), "Cancelar" e "Salvar". Devolve o nível novo, ou null.
class _LevelDialog extends StatefulWidget {
  final int initial;
  const _LevelDialog({required this.initial});

  @override
  State<_LevelDialog> createState() => _LevelDialogState();
}

class _LevelDialogState extends State<_LevelDialog> {
  late int _level = widget.initial.clamp(1, 999);

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    return AlertDialog(
      actionsOverflowDirection: VerticalDirection.up,
      title: const Text('Nível'),
      content: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        // 2.14.0: os mesmos botões circulares do "Editar <atributo>".
        IconButton(
          key: const ValueKey('level-minus'),
          tooltip: 'Diminuir',
          onPressed: _level > 1 ? () => setState(() => _level--) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$_level', key: const ValueKey('level-value'), style: Theme.of(context).textTheme.displaySmall?.copyWith(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, color: palette.goldLight)),
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('level-plus'),
          tooltip: 'Aumentar',
          onPressed: _level < 999 ? () => setState(() => _level++) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ]),
      actions: abyssDialogActions([
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, _level), child: const Text('Salvar')),
      ]),
    );
  }
}

/// 1.3.98: texto no fim de uma linha (valor, "Nível N", "N fixado(s)") que
/// reduz (scaleDown) só quando a linha não cabe: o limite é a largura da linha
/// menos [reserved] (ícone, botões e um mínimo para o título). No tamanho
/// normal o texto cabe e fica exatamente igual.
Widget _fittedTrailing(BoxConstraints constraints, Widget child, {required double reserved}) => ConstrainedBox(
      constraints: BoxConstraints(maxWidth: constraints.maxWidth.isFinite ? math.max(0.0, constraints.maxWidth - reserved) : double.infinity),
      child: FittedBox(fit: BoxFit.scaleDown, child: child),
    );
