// 2.5.0 — botão de ação perigosa (excluir, remover, apagar): o mesmo esquema
// dos botões com texto, na cor de alerta [kDangerColor] (fundo 10%, borda
// cheia, texto na cor de alerta) e com a lixeira antes do texto.
import 'package:flutter/material.dart';

import '../app/abyss_theme.dart';

class DangerButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const DangerButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: abyssDangerButtonStyle(context),
        onPressed: onPressed,
        icon: const Icon(Icons.delete_outline),
        label: Text(label),
      );
}

/// 2.5.0 — lápis de editar (Icons.edit_outlined) na cor do tema (gold).
class EditIcon extends StatelessWidget {
  final double? size;
  const EditIcon({super.key, this.size});

  @override
  Widget build(BuildContext context) => Icon(Icons.edit_outlined, size: size, color: Theme.of(context).colorScheme.primary);
}

/// 2.5.0 — lixeira (Icons.delete_outline) na cor de alerta [kDangerColor].
/// Nos botões só de ícone continua sem borda e sem fundo.
class DeleteIcon extends StatelessWidget {
  final double? size;
  const DeleteIcon({super.key, this.size});

  @override
  Widget build(BuildContext context) => Icon(Icons.delete_outline, size: size, color: kDangerColor);
}
