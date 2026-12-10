part of 'character_screen.dart';

// 1.3.99 — painel SÓ DE LEITURA de um item ou habilidade: arte, nome,
// categoria, os dados que existirem e a descrição completa (2.0.4: novo
// visual: medalhão, Cinzel, card de status e bloco da descrição). Usado pelos
// cartões de ação rápida (Ações e Em Cena) e pelos itens/habilidades fixados
// do Em Cena. Não altera nem salva nada. 2.6.0: na carta de tarô.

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

/// Um dado do painel (2.0.4): [kind] escolhe o ícone; [line] é o texto de
/// antes ("Dano X", "Custo N recurso"...).
typedef ItemDetailsRow = ({String kind, String label, String value, String line});

/// Dados do painel, só com o que existir: dano, custo (com o recurso),
/// duração ("N turnos" / "Instantânea"), munição e reserva (só arma que usa
/// munição) e quantidade.
List<ItemDetailsRow> itemDetailsRows(Character character, String name, Map<String, dynamic> details, {required bool ability}) {
  final category = itemDetailsCategory(details, ability: ability);
  final rows = <ItemDetailsRow>[];
  final damage = details['damage']?.toString().trim() ?? '';
  if (damage.isNotEmpty) rows.add((kind: 'damage', label: 'Dano', value: damage, line: 'Dano $damage'));
  if (ability) {
    final cost = (details['cost'] as num?)?.toInt() ?? int.tryParse('${details['cost'] ?? ''}') ?? 0;
    final resource = details['resource']?.toString().isNotEmpty == true ? details['resource'].toString() : 'Energia';
    if (cost > 0) rows.add((kind: 'cost', label: 'Custo', value: '$cost $resource', line: 'Custo $cost $resource'));
    if (category != 'Passiva') {
      final duration = abilityDurationText(details);
      if (duration != null) rows.add((kind: 'duration', label: 'Duração', value: duration, line: duration == 'Instantânea' ? duration : 'Duração: $duration'));
    }
  } else {
    if (category == 'Arma' && itemUsesAmmo(name, details)) {
      final max = (details['ammoMax'] as num?)?.toInt() ?? 0;
      final ammo = (details['ammo'] as num?)?.toInt() ?? max;
      if (max > 0) rows.add((kind: 'ammo', label: 'Munição', value: '$ammo/$max', line: 'Munição $ammo/$max'));
      final linked = details['ammoItem']?.toString() ?? '';
      if (linked.isNotEmpty) {
        final reserve = '${character.inventoryDetails[linked]?['quantity'] ?? 0}';
        rows.add((kind: 'reserve', label: 'Reserva', value: reserve, line: 'Reserva $reserve'));
      }
    }
    if (category == 'Consumível' || category == 'Munição') {
      final qty = '${(details['quantity'] as num?)?.toInt() ?? 1}';
      rows.add((kind: 'quantity', label: 'Qtd.', value: qty, line: 'Qtd. $qty'));
    }
  }
  return rows;
}

/// Linha de dados do painel (os mesmos dados de [itemDetailsRows], em texto):
/// "Dano X", "Custo N recurso", "Duração: N turnos" / "Instantânea",
/// "Munição a/b", "Reserva N" e "Qtd. N".
List<String> itemDetailsLines(Character character, String name, Map<String, dynamic> details, {required bool ability}) =>
    [for (final row in itemDetailsRows(character, name, details, ability: ability)) row.line];

Widget _itemRowIcon(String kind) => switch (kind) {
      'damage' => const DetailSwordIcon(),
      'cost' => const Icon(Icons.water_drop_outlined),
      'duration' => const Icon(Icons.schedule),
      'ammo' => const Icon(Icons.gps_fixed),
      'reserve' => const Icon(Icons.inventory_2_outlined),
      _ => const Icon(Icons.layers_outlined),
    };

/// A mesma arte/ícone dos cartões de ação, no tamanho [size].
Widget itemDetailsArt(BuildContext context, Character character, String name, Map<String, dynamic> details, {required bool ability, required double size}) {
  final themeId = context.select<AppState, String>((s) => s.themeId);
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

/// Abre o painel de leitura do item/habilidade [name]. 2.6.0: na carta de
/// tarô ([TarotDialog]); "Fechar" fica fora da carta.
Future<void> showItemDetails(BuildContext context, Character character, String name, {required bool ability}) {
  final details = (ability ? character.abilityDetails[name] : character.inventoryDetails[name]) ?? const <String, dynamic>{};
  final reduceMotion = context.read<AppState>().reduceAnimations;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => TarotDialog(
      scrollKey: const ValueKey('item-details'),
      reduceMotion: reduceMotion,
      // 2.7.0: só o "Fechar" (do próprio TarotDialog) embaixo da carta.
      card: _ItemDetailsCard(character: character, name: name, details: details, ability: ability),
    ),
  );
}

/// Selo da carta do item: estrela (habilidade fora da árvore), espada
/// (arma) ou mochila (item comum).
TarotSeal itemDetailsSeal(Map<String, dynamic> details, {required bool ability}) {
  if (ability) return TarotSeal.star;
  // 2.7.0: sem diferenciar maiúsculas e aceitando o plural ("Arma"/"Armas").
  final category = itemDetailsCategory(details, ability: false).trim().toLowerCase();
  return category == 'arma' || category == 'armas' ? TarotSeal.sword : TarotSeal.backpack;
}

class _ItemDetailsCard extends StatelessWidget {
  final Character character;
  final String name;
  final Map<String, dynamic> details;
  final bool ability;

  const _ItemDetailsCard({required this.character, required this.name, required this.details, required this.ability});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AbyssPalette.of(context);
    final description = ((ability ? character.abilityDescriptions[name] : character.inventoryDescriptions[name]) ?? '').trim();
    final rows = itemDetailsRows(character, name, details, ability: ability);
    return TarotCard(
      seal: itemDetailsSeal(details, ability: ability),
      // A arte dos cartões de ação, grande, com o halo do tema.
      art: itemDetailsArt(context, character, name, details, ability: ability, size: 72),
      artKey: const ValueKey('detail-medallion'),
      category: itemDetailsCategory(details, ability: ability),
      categoryTextKey: const ValueKey('item-details-category'),
      title: name,
      titleKey: const ValueKey('item-details-name'),
      children: [
        if (rows.isNotEmpty) ...[
          DetailStatusCard(
            key: const ValueKey('item-details-data'),
            rows: [
              for (final row in rows) DetailStatusRow(key: ValueKey('item-details-row-${row.kind}'), icon: _itemRowIcon(row.kind), label: row.label, value: row.value),
            ],
          ),
          const SizedBox(height: 14),
        ],
        // As quebras de linha da descrição são mantidas.
        DetailDescription(
          child: Text(
            description.isEmpty ? 'Sem descrição.' : description,
            key: const ValueKey('item-details-description'),
            style: description.isEmpty ? theme.textTheme.bodyMedium?.copyWith(color: palette.creamMuted) : theme.textTheme.bodyMedium?.copyWith(color: palette.cream),
          ),
        ),
      ],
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
