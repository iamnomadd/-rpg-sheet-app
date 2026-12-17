import 'package:flutter/material.dart';

import 'danger_button.dart';
import 'short_buttons.dart';
import 'surge_dialog.dart';

/// Pergunta antes de excluir. Retorna true só se o usuário confirmar; Cancelar
/// ou fechar tocando fora retorna false.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Excluir',
}) async {
  final result = await showSurgeDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      actionsOverflowDirection: VerticalDirection.up,
      title: Text(title),
      content: Text(message),
      actions: abyssDialogActions([
        OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
        // 2.5.0: ação perigosa na cor de alerta, com a lixeira.
        DangerButton(onPressed: () => Navigator.pop(dialogContext, true), label: confirmLabel),
      ]),
    ),
  );
  return result == true;
}
