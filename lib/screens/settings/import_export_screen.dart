import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/abyss_art_icon.dart';
import '../../app/abyss_theme.dart';
import '../../models/campaign.dart';
import '../../models/character.dart';
import '../../models/rpg_system.dart';
import '../../services/app_state.dart';
import '../../services/app_state_select.dart';
import '../../services/rpg_file_service.dart';
import '../../app/wide_layout.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/danger_button.dart';
import '../../widgets/wide_button.dart';
import '../../widgets/short_buttons.dart';
import '../../widgets/lazy_list.dart';
import '../../widgets/surge_dialog.dart';

class ImportExportScreen extends StatefulWidget {
  const ImportExportScreen({super.key});

  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen> {
  bool busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      debugPrint('Importar/exportar falhou: $e');
      if (mounted) {
        showGrimorioNotice(context, 'Não foi possível concluir. Tente de novo.', kind: GrimorioNoticeKind.error);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _import(BuildContext context) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final state = context.read<AppState>();
      final report = await RpgFileService.importWithReport(state);
      final result = report.type;
      if (!mounted || result == 'cancelled') return;
      final done = switch (result) {
        'system' => 'Sistema importado com sucesso.',
        'character' => 'Ficha e sistema importados com sucesso.',
        'campaign' => 'Campanha, fichas e sistemas importados com sucesso.',
        'backup' => 'Backup restaurado com sucesso.',
        _ => 'Importação concluída.',
      };
      // 1.3.95: itens com problema são ignorados e os válidos entram.
      final message = report.skipped > 0 ? '$done ${ignoredItemsMessage(report.skipped)}' : done;
      showGrimorioNotice(context, message, kind: GrimorioNoticeKind.success);
    } catch (e) {
      debugPrint('Importar arquivo falhou: $e');
      if (mounted) {
        showGrimorioNotice(context, 'Arquivo inválido. Escolha um arquivo .rpg exportado pelo Grimório.', kind: GrimorioNoticeKind.error);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _restoreBackup(BuildContext context) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final data = await RpgFileService.pickBackupForRestore();
      if (!mounted || data == null) return;

      final summary = RpgFileService.backupSummary(data);
      var restoreGameData = true;
      var restorePreferences = true;

      final confirmed = await showSurgeDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            actionsOverflowDirection: VerticalDirection.up,
            title: const Text('Restaurar backup'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${summary['characters']} fichas • ${summary['systems']} sistemas • ${summary['campaigns']} campanhas',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Escolha o que deseja restaurar. As categorias selecionadas substituirão somente os dados equivalentes deste aparelho.',
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Fichas, sistemas e campanhas'),
                    subtitle: const Text('Restaura os dados principais em conjunto para manter os vínculos.'),
                    value: restoreGameData,
                    onChanged: (value) => setDialogState(() => restoreGameData = value ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Preferências'),
                    subtitle: const Text('Tema, texto maior e modo compacto quando disponíveis no backup.'),
                    value: restorePreferences,
                    onChanged: (value) => setDialogState(() => restorePreferences = value ?? false),
                  ),
                ],
              ),
            ),
            actions: abyssDialogActions([
              OutlinedButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar'),
              ),
              DangerButton(
                onPressed: restoreGameData || restorePreferences
                    ? () => Navigator.pop(dialogContext, true)
                    : null,
                label: 'Restaurar selecionados',
                icon: const Icon(Icons.restore),
              ),
            ]),
          ),
        ),
      );

      if (confirmed != true || !mounted) return;
      final skipped = await context.read<AppState>().restoreBackupSections(
            data,
            restoreGameData: restoreGameData,
            restorePreferences: restorePreferences,
          );
      if (mounted) {
        showGrimorioNotice(context, skipped > 0 ? 'Backup restaurado. ${ignoredItemsMessage(skipped)}' : 'Backup restaurado com sucesso.', kind: GrimorioNoticeKind.success);
      }
    } catch (e) {
      debugPrint('Restaurar backup falhou: $e');
      if (mounted) {
        showGrimorioNotice(context, 'Não foi possível restaurar. Confira se o arquivo é um backup .rpg válido.', kind: GrimorioNoticeKind.error);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _exportSystem(BuildContext context, RpgSystem system) =>
      _run(() => RpgFileService.exportSystem(system));

  Future<void> _exportCharacter(BuildContext context, Character character) async {
    final state = context.read<AppState>();
    final system = state.systems.firstWhere(
      (s) => s.id == character.systemId,
      orElse: () => state.systems.first,
    );
    await _run(() => RpgFileService.exportCharacter(character, system));
  }

  Future<void> _exportCampaign(BuildContext context, Campaign campaign, bool playerPackage) async {
    final state = context.read<AppState>();
    await _run(() => RpgFileService.exportCampaign(
          campaign,
          state,
          playerPackage: playerPackage,
        ));
  }

  @override
  Widget build(BuildContext context) {
    // 2.9.0: observa só os dados do app (ver app_state_select.dart).
    final state = context.watchAppData();
    return Scaffold(
      appBar: AppBar(title: const Text('Importar e exportar')),
      body: CenteredContent(child: LazyListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (busy) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Arquivos .rpg'),
              subtitle: Text('Use este formato para compartilhar dados, criar backups completos e migrar entre versões/dispositivos.'),
            ),
          ),
          const SizedBox(height: 12),
          // 2.6.0: botões largos (ícone em coluna fixa, texto centralizado).
          WideButton(
            kind: WideButtonKind.primary,
            onPressed: busy ? null : () => _import(context),
            icon: const Icon(Icons.file_open),
            label: 'Importar arquivo .rpg',
          ),
          const SizedBox(height: 8),
          WideButton(
            onPressed: busy ? null : () => _restoreBackup(context),
            icon: const Icon(Icons.restore),
            label: 'Restaurar backup seletivamente',
          ),
          const SizedBox(height: 24),
          const AbyssTabTitle('Exportar backup', compact: true),
          const SizedBox(height: 8),
          WideButton(
            onPressed: busy ? null : () => _run(() => RpgFileService.exportBackup(state)),
            icon: const Icon(Icons.backup),
            label: 'Criar backup completo',
          ),
          const SizedBox(height: 24),
          const AbyssTabTitle('Exportar sistemas', compact: true),
          const SizedBox(height: 8),
          LazyItems(state.systems, (_, system) => Card(
              child: ListTile(
                leading: AbyssArtIcon(abyssSettingsArt('cfg_system')),
                title: Text(system.name),
                subtitle: Text('${system.attributes.length} atributos • ${system.skills.length} perícias'),
                trailing: IconButton(
                  tooltip: 'Exportar sistema',
                  onPressed: busy ? null : () => _exportSystem(context, system),
                  icon: const Icon(Icons.ios_share),
                ),
              ),
            )),
          const SizedBox(height: 24),
          const AbyssTabTitle('Exportar fichas', compact: true),
          const SizedBox(height: 8),
          if (state.characters.isEmpty)
            const Text('Nenhuma ficha criada.')
          else
            LazyItems(state.characters, (_, character) => Card(
                child: ListTile(
                  leading: const Icon(Icons.person),
                  title: Text(character.name),
                  subtitle: Text('Nível ${character.level}'),
                  trailing: IconButton(
                    tooltip: 'Exportar ficha',
                    onPressed: busy ? null : () => _exportCharacter(context, character),
                    icon: const Icon(Icons.ios_share),
                  ),
                ),
              )),
          const SizedBox(height: 24),
          const AbyssTabTitle('Compartilhar campanhas', compact: true),
          const SizedBox(height: 8),
          if (state.campaigns.isEmpty)
            const Text('Nenhuma campanha criada.')
          else
            LazyItems(state.campaigns, (_, campaign) => Card(
                child: ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: Text(campaign.name),
                  subtitle: const Text('Escolha pacote para jogadores ou cópia completa.'),
                  trailing: PopupMenuButton<String>(
                    enabled: !busy,
                    icon: const Icon(Icons.ios_share),
                    onSelected: (value) => _exportCampaign(context, campaign, value == 'player'),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'player', child: Text('Pacote para jogadores')),
                      PopupMenuItem(value: 'master', child: Text('Cópia completa do mestre')),
                    ],
                  ),
                ),
              )),
        ],
      )),
    );
  }
}
