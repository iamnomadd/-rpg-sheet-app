part of 'character_screen.dart';

// 1.3.99 — painel SÓ DE LEITURA de um item ou habilidade: arte, nome,
// categoria, os dados que existirem e a descrição completa. Usado pelos
// cartões de ação rápida (Ações e Em Cena) e pelos itens/habilidades fixados
// do Em Cena. Não altera nem salva nada.

/// Categoria mostrada (com o padrão quando vazia).
String itemDetailsCategory(Map<String, dynamic> details, {required bool ability}) {
  final category = details['category']?.toString().trim() ?? '';
  if (category.isNotEmpty) return category;
  return ability ? 'Habilidade' : 'Outro';
}

/// Duração de uma habilidade/magia (1.3.100): "N turnos" ("1 turno"),
/// "Instantânea", ou null sem duração. Usada pelo painel de descrição e pelo
/// cartão de ação rápida.
String? abilityDurationText(Map<String, dynamic> details) {
  final durationType = details['durationType']?.toString() ?? '';
  final turns = details['turns']?.toString().trim() ?? '';
  if (durationType == 'turns' && turns.isNotEmpty) return '$turns ${turns == '1' ? 'turno' : 'turnos'}';
  if (durationType == 'instant') return 'Instantânea';
  return null;
}

/// Linha de dados do painel, só com o que existir: "Dano X", "Custo N
/// recurso", "Duração: N turnos" / "Instantânea", "Munição a/b" e "Reserva N"
/// (só arma que usa munição) e "Qtd. N".
List<String> itemDetailsLines(Character character, String name, Map<String, dynamic> details, {required bool ability}) {
  final category = itemDetailsCategory(details, ability: ability);
  final lines = <String>[];
  final damage = details['damage']?.toString().trim() ?? '';
  if (damage.isNotEmpty) lines.add('Dano $damage');
  if (ability) {
    final cost = (details['cost'] as num?)?.toInt() ?? int.tryParse('${details['cost'] ?? ''}') ?? 0;
    final resource = details['resource']?.toString().isNotEmpty == true ? details['resource'].toString() : 'Energia';
    if (cost > 0) lines.add('Custo $cost $resource');
    if (category != 'Passiva') {
      final duration = abilityDurationText(details);
      if (duration != null) lines.add(duration == 'Instantânea' ? duration : 'Duração: $duration');
    }
  } else {
    if (category == 'Arma' && itemUsesAmmo(name, details)) {
      final max = (details['ammoMax'] as num?)?.toInt() ?? 0;
      final ammo = (details['ammo'] as num?)?.toInt() ?? max;
      if (max > 0) lines.add('Munição $ammo/$max');
      final linked = details['ammoItem']?.toString() ?? '';
      if (linked.isNotEmpty) lines.add('Reserva ${character.inventoryDetails[linked]?['quantity'] ?? 0}');
    }
    if (category == 'Consumível' || category == 'Munição') {
      lines.add('Qtd. ${(details['quantity'] as num?)?.toInt() ?? 1}');
    }
  }
  return lines;
}

/// A mesma arte/ícone dos cartões de ação, no tamanho [size].
Widget itemDetailsArt(BuildContext context, Character character, String name, Map<String, dynamic> details, {required bool ability, required double size}) {
  final themeId = context.watch<AppState>().themeId;
  final category = itemDetailsCategory(details, ability: ability);
  final kind = ability
      ? (category == 'Magia' ? ActionArtKind.spell : ActionArtKind.ability)
      : (category == 'Arma' ? ActionArtKind.weapon : ActionArtKind.item);
  final icon = switch (kind) {
    ActionArtKind.spell => Icons.auto_awesome,
    ActionArtKind.ability => Icons.bolt_outlined,
    ActionArtKind.weapon => Icons.gps_fixed,
    ActionArtKind.item => category == 'Consumível' ? Icons.local_drink_outlined : Icons.inventory_2_outlined,
  };
  return ActionIconSlot(
    themeId: themeId,
    artPath: ActionArtResolver.resolve(
      kind: kind,
      name: name,
      description: (ability ? character.abilityDescriptions[name] : character.inventoryDescriptions[name]) ?? '',
      category: category,
    ),
    size: size,
    fallback: Icon(icon, size: size * .55, color: Theme.of(context).colorScheme.primary),
  );
}

/// Abre o painel de leitura do item/habilidade [name].
Future<void> showItemDetails(BuildContext context, Character character, String name, {required bool ability}) {
  final details = (ability ? character.abilityDetails[name] : character.inventoryDetails[name]) ?? const <String, dynamic>{};
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _ItemDetailsSheet(character: character, name: name, details: details, ability: ability),
  );
}

class _ItemDetailsSheet extends StatelessWidget {
  final Character character;
  final String name;
  final Map<String, dynamic> details;
  final bool ability;

  const _ItemDetailsSheet({required this.character, required this.name, required this.details, required this.ability});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final description = ((ability ? character.abilityDescriptions[name] : character.inventoryDescriptions[name]) ?? '').trim();
    final lines = itemDetailsLines(character, name, details, ability: ability);
    final compact = context.watch<AppState>().compactMode;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
        child: SingleChildScrollView(
          key: const ValueKey('item-details'),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              itemDetailsArt(context, character, name, details, ability: ability, size: actionArtSize(compact) * 1.4),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, key: const ValueKey('item-details-name'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(itemDetailsCategory(details, ability: ability), key: const ValueKey('item-details-category'), style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w700)),
              ])),
            ]),
            if (lines.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(lines.join(' • '), key: const ValueKey('item-details-data'), style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
            const SizedBox(height: 12),
            // As quebras de linha da descrição são mantidas.
            Text(
              description.isEmpty ? 'Sem descrição.' : description,
              key: const ValueKey('item-details-description'),
              style: description.isEmpty ? theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant) : theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Área tocável de um cartão/linha que abre o painel (os botões de dentro
/// continuam com a própria ação).
class ItemDetailsTapTarget extends StatelessWidget {
  final Character character;
  final String name;
  final bool ability;
  final Widget child;
  final BorderRadius? borderRadius;

  const ItemDetailsTapTarget({super.key, required this.character, required this.name, required this.ability, required this.child, this.borderRadius});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        label: '$name. Toque para ver a descrição',
        child: InkWell(
          key: ValueKey('item-details-tap-$name'),
          borderRadius: borderRadius,
          onTap: () => showItemDetails(context, character, name, ability: ability),
          child: child,
        ),
      );
}
