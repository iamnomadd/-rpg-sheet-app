// 1.3.95 — aviso discreto na tela inicial quando alguns dados salvos não
// puderam ser lidos (mesmo estilo do aviso de falha ao salvar).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_state.dart';
import '../services/safe_items.dart';
import 'short_buttons.dart';
import 'surge_dialog.dart';

const loadWarningMessage = 'Alguns dados salvos não puderam ser lidos e foram guardados à parte.';

class LoadWarningBanner extends StatelessWidget {
  final LoadWarning warning;

  const LoadWarningBanner({super.key, required this.warning});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Botões secundários com contorno (regra da 1.3.82); dispensar é o "x".
    return MaterialBanner(
      key: const ValueKey('load-warning-banner'),
      backgroundColor: scheme.errorContainer,
      leading: Icon(Icons.report_gmailerrorred_outlined, color: scheme.onErrorContainer),
      content: Text(loadWarningMessage, style: TextStyle(color: scheme.onErrorContainer)),
      actions: [
        OutlinedButton(
          key: const ValueKey('load-warning-details'),
          onPressed: () => showLoadWarningDetails(context, warning),
          child: const Text('Detalhes'),
        ),
        IconButton(
          key: const ValueKey('load-warning-dismiss'),
          tooltip: 'Dispensar',
          onPressed: () => context.read<AppState>().dismissLoadWarning(),
          icon: Icon(Icons.close, color: scheme.onErrorContainer),
        ),
      ],
    );
  }
}

/// Quantos itens de cada tipo foram pulados e onde a cópia ficou.
Future<void> showLoadWarningDetails(BuildContext context, LoadWarning warning) => showSurgeDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Dados não lidos'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in warning.detailLines) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(line)),
              const SizedBox(height: 6),
              Text(
                warning.saveBlocked.isEmpty
                    ? 'Uma cópia do que não pôde ser lido foi guardada neste aparelho e vai junto no backup .rpg exportado. Nada foi apagado.'
                    : 'Não foi possível guardar uma cópia; para não apagar os dados originais, ${warning.saveBlocked.map((l) => dataListLabels[l] ?? l).join(', ')} não ${warning.saveBlocked.length == 1 ? 'será gravado' : 'serão gravados'} nesta sessão.',
              ),
            ],
          ),
        ),
        actions: abyssDialogActions([
          FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fechar')),
        ]),
      ),
    );
