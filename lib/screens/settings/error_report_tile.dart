// 2.0.0 — interruptor "Enviar relatórios de erro" (Configurações > Conta >
// Dados e sincronização, junto da nuvem).
// Padrão ligado; salvo no aparelho (SharedPreferences).
import 'package:flutter/material.dart';

import '../../services/error_reporter.dart';

class ErrorReportTile extends StatefulWidget {
  const ErrorReportTile({super.key});

  @override
  State<ErrorReportTile> createState() => _ErrorReportTileState();
}

class _ErrorReportTileState extends State<ErrorReportTile> {
  @override
  void initState() {
    super.initState();
    ErrorReporter.loadEnabled();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: ErrorReporter.enabled,
        builder: (context, enabled, _) => SwitchListTile(
          key: const ValueKey('error-reports-switch'),
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.bug_report_outlined),
          title: const Text('Enviar relatórios de erro'),
          subtitle: const Text('Ajuda a encontrar falhas. Não envia suas fichas.'),
          value: enabled,
          onChanged: ErrorReporter.setEnabled,
        ),
      );
}
