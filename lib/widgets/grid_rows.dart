import 'package:flutter/widgets.dart';

// 2.16.0 — grade simples para listas preguiçosas (ListView.builder): cada
// linha da lista tem [columns] itens lado a lado. Com 1 coluna, a linha é o
// próprio item (o celular fica exatamente como antes). Só layout, sem medir
// alturas (cada item fica com a própria altura, alinhado em cima).

/// Quantas linhas para [items] itens em [columns] colunas.
int gridRowCount(int items, int columns) => columns <= 1 ? items : (items + columns - 1) ~/ columns;

/// A linha [row] da grade: os itens dela lado a lado, com [gap] entre eles;
/// a última linha incompleta guarda o espaço das colunas vazias.
Widget gridRow({
  required int row,
  required int columns,
  required int items,
  required Widget Function(int index) build,
  double gap = 10,
  Key? key,
}) {
  if (columns <= 1) return build(row);
  final children = <Widget>[];
  for (var c = 0; c < columns; c++) {
    if (c > 0) children.add(SizedBox(width: gap));
    final index = row * columns + c;
    children.add(Expanded(child: index < items ? build(index) : const SizedBox.shrink()));
  }
  return Row(key: key, crossAxisAlignment: CrossAxisAlignment.start, children: children);
}
