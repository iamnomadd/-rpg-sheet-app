// 2.8.0 — ações da carta do nó da árvore numa linha só, embaixo da carta:
// lixeira à esquerda (quadrado de 46 px com a moldura chanfrada dos botões,
// na cor de alerta do tema), a ação principal no meio ocupando o resto e o
// lápis à direita (quadrado de 46 px, na cor do tema). Sem ação principal,
// só a lixeira e o lápis, nas pontas. O "Fechar" continua embaixo, centrado.
part of 'skill_tree_screen.dart';

/// Lado dos botões quadrados (lixeira e lápis) da carta do nó.
const double kNodeSquareButtonSize = 46;

/// Largura mínima do meio para a ação principal e a secundária lado a lado.
const double kNodeMiddleRowMinWidth = 300;

class SkillNodeActionRow extends StatelessWidget {
  /// Ação principal (Desbloquear/Aprimorar/Reduzir) e, se houver, as
  /// secundárias ao lado dela; ocupam o espaço entre a lixeira e o lápis.
  final List<Widget> middle;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  const SkillNodeActionRow({super.key, this.middle = const [], required this.onDelete, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final p = AbyssPalette.of(context);
    Widget square({required Key key, required String tooltip, required Color color, required Widget icon, required VoidCallback onPressed}) => SizedBox.square(
          dimension: kNodeSquareButtonSize,
          child: Tooltip(
            message: tooltip,
            child: OutlinedButton(
              key: key,
              style: abyssButtonStyle(p, accent: color, content: color).copyWith(
                padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                minimumSize: const WidgetStatePropertyAll(Size.square(kNodeSquareButtonSize)),
                fixedSize: const WidgetStatePropertyAll(Size.square(kNodeSquareButtonSize)),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onPressed,
              child: icon,
            ),
          ),
        );
    return Row(
      key: const ValueKey('node-actions-row'),
      children: [
        square(key: const ValueKey('node-delete'), tooltip: 'Excluir', color: p.danger, icon: const DeleteIcon(), onPressed: onDelete),
        if (middle.isEmpty)
          const Spacer()
        else ...[
          const SizedBox(width: 8),
          Expanded(
            child: middle.length == 1
                ? middle.single
                // Com uma ação a mais (ex.: "Reduzir" ao lado de "Aprimorar"):
                // lado a lado se couber; senão, uma embaixo da outra no meio.
                : LayoutBuilder(
                    builder: (context, constraints) => constraints.maxWidth >= kNodeMiddleRowMinWidth
                        ? Row(children: [for (var i = 0; i < middle.length; i++) ...[if (i > 0) const SizedBox(width: 6), i == 0 ? Expanded(child: middle[i]) : middle[i]]])
                        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (var i = 0; i < middle.length; i++) ...[if (i > 0) const SizedBox(height: 6), middle[i]]]),
                  ),
          ),
          const SizedBox(width: 8),
        ],
        square(key: const ValueKey('node-edit'), tooltip: 'Editar', color: p.gold, icon: const EditIcon(), onPressed: onEdit),
      ],
    );
  }
}
