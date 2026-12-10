// 2.9.0 — listas sob demanda: as telas cujas listas crescem com os dados da
// pessoa (campanhas, NPCs, sistemas, jogadores, iniciativa) criam o widget de
// cada item só quando ele vai aparecer (ListView.builder). O visual é o mesmo
// da lista anterior (mesmos widgets, mesma ordem e o mesmo espaçamento).
import 'package:flutter/widgets.dart';

import 'card_spacing.dart';

/// Um grupo de itens da [LazyListView]: um widget por item de [items], criado
/// por [builder] só quando aparece. Com [spaced] true, os itens ficam
/// separados como no `spacedCards` (um `SizedBox(height: cardSpacing)` entre
/// dois itens). [items] é copiada na criação: a lista montada aos poucos não
/// muda se os dados mudarem antes da próxima reconstrução.
class LazyItems<T> {
  final List<T> items;
  final Widget Function(BuildContext context, T item) builder;
  final bool spaced;

  LazyItems(Iterable<T> items, this.builder, {this.spaced = false}) : items = List<T>.unmodifiable(items);

  /// Quantidade de filhos da lista (os itens e, com [spaced], os espaços).
  int get length => spaced && items.isNotEmpty ? items.length * 2 - 1 : items.length;

  Widget build(BuildContext context, int index) {
    if (!spaced) return builder(context, items[index]);
    return index.isOdd ? const SizedBox(height: cardSpacing) : builder(context, items[index ~/ 2]);
  }
}

/// ListView sob demanda. [children] tem widgets (fixos) e grupos
/// [LazyItems], na ordem da lista.
class LazyListView extends StatelessWidget {
  final EdgeInsetsGeometry? padding;
  final ScrollController? controller;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final List<Object> children;

  LazyListView({super.key, this.padding, this.controller, this.shrinkWrap = false, this.physics, required this.children})
      : assert(children.every((c) => c is Widget || c is LazyItems));

  /// Quantidade de filhos da lista.
  int get childCount => children.fold(0, (total, c) => total + (c is LazyItems ? c.length : 1));

  @override
  Widget build(BuildContext context) {
    // Índice do primeiro filho de cada entrada (busca binária na montagem).
    final starts = <int>[];
    var total = 0;
    for (final c in children) {
      starts.add(total);
      total += c is LazyItems ? c.length : 1;
    }
    return ListView.builder(
      padding: padding,
      controller: controller,
      shrinkWrap: shrinkWrap,
      physics: physics,
      itemCount: total,
      itemBuilder: (context, index) {
        var lo = 0, hi = starts.length - 1;
        while (lo < hi) {
          final mid = (lo + hi + 1) >> 1;
          if (starts[mid] <= index) {
            lo = mid;
          } else {
            hi = mid - 1;
          }
        }
        // Em empate (grupos vazios têm o início da entrada seguinte), fica a
        // última entrada com esse início, que é a que tem o filho.
        final entry = children[lo];
        return entry is LazyItems ? entry.build(context, index - starts[lo]) : entry as Widget;
      },
    );
  }
}
