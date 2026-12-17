import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/abyss_art_icon.dart';
import '../../app/abyss_theme.dart';
import '../../services/app_state.dart';
import '../../services/app_state_select.dart';
import '../../services/cloud_service.dart';
import '../../services/rpg_file_service.dart';
import '../../utils/error_message.dart';
import 'error_report_tile.dart';
import 'import_export_screen.dart';
import '../../app/wide_layout.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/danger_button.dart';
import '../../widgets/wide_button.dart';
import '../../widgets/short_buttons.dart';
import '../../widgets/keyboard_form.dart';
import '../../widgets/surge_dialog.dart';

class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key});

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> with WidgetsBindingObserver {
  final protectEmail = TextEditingController();
  final protectPassword = TextEditingController();
  bool busy = false;
  CloudSession? session;
  String? connectionError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadSession();
  }

  Future<void> _loadSession() async {
    try {
      final loaded = CloudService.configured
          ? await CloudService.ensureSession()
          : await CloudService.loadSession();
      if (!mounted) return;
      setState(() {
        session = loaded;
        connectionError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        connectionError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadSession();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    protectEmail.dispose();
    protectPassword.dispose();
    super.dispose();
  }

  void _message(String value, {GrimorioNoticeKind kind = GrimorioNoticeKind.warning}) {
    if (!mounted) return;
    showGrimorioNotice(context, value, kind: kind);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      debugPrint('Sincronização falhou: $e');
      _message(appErrorMessage(e) ?? genericErrorMessage, kind: GrimorioNoticeKind.error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _activateAnonymous() => _run(() async {
        final result = await CloudService.signInAnonymously();
        if (!mounted) return;
        setState(() {
          session = result;
          connectionError = null;
        });
        await context.read<AppState>().syncNow(silent: true);
      });

  Future<void> _protectCloud() => _run(() async {
        final current = session;
        if (current == null) return;
        final result = await CloudService.protectAnonymousWithEmail(
          current,
          email: protectEmail.text,
          password: protectPassword.text,
        );
        if (!mounted) return;
        setState(() => session = result);
        protectPassword.clear();
        _message(
          result.isAnonymous
              ? 'Verifique o e-mail enviado para concluir a proteção da nuvem.'
              : 'Nuvem protegida com sucesso.',
          kind: result.isAnonymous ? GrimorioNoticeKind.warning : GrimorioNoticeKind.success,
        );
      });

  Future<void> _signInExisting() async {
    final email = TextEditingController();
    final password = TextEditingController();
    final credentials = await showSurgeDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Recuperar nuvem protegida'),
        contentPadding: kKeyboardFormDialogPadding,
        content: KeyboardFormContent(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Use o e-mail e a senha vinculados anteriormente. Se houver um backup na conta, ele substituirá os dados locais deste aparelho.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'E-mail',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Senha',
                prefixIcon: Icon(Icons.lock_outline),
              ),
            ),
          ],
        )),
        actions: abyssDialogActions([
          OutlinedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, [email.text, password.text]),
            child: const Text('Entrar e recuperar'),
          ),
        ]),
      ),
    );
    email.dispose();
    password.dispose();
    if (credentials == null || credentials.length != 2 || !mounted) return;

    await _run(() async {
      final result = await CloudService.signIn(credentials[0], credentials[1]);
      final data = await CloudService.downloadBackup(result);
      if (data != null && mounted) {
        await context.read<AppState>().replaceFromBackup(data);
      } else if (mounted) {
        await CloudService.uploadBackup(result, context.read<AppState>().cloudPayload());
      }
      if (!mounted) return;
      setState(() => session = result);
      _message(data == null ? 'Conta conectada. Dados locais enviados para a nuvem.' : 'Nuvem recuperada neste aparelho.', kind: GrimorioNoticeKind.success);
    });
  }

  Future<void> _upload() => _run(() async {
        final current = await CloudService.ensureSession();
        if (!mounted) return;
        setState(() => session = current);
        final state = context.read<AppState>();
        // Aparelho vazio por cima de um backup com dados: só com confirmação.
        if (state.isLocalEmpty) {
          final cloud = await CloudService.downloadSnapshot(current);
          if (!mounted) return;
          if (state.wouldOverwriteCloudWithEmpty(cloud?.payload)) {
            final counts = AppState.backupCounts(cloud!.payload);
            final confirm = await showSurgeDialog<bool>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Substituir o backup da nuvem?'),
                content: Text('Este aparelho está vazio. Enviar agora vai substituir o backup da nuvem, que tem ${counts.characters} ficha(s) e ${counts.campaigns} campanha(s). Continuar?'),
                actions: abyssDialogActions([
                  OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
                  DangerButton(onPressed: () => Navigator.pop(dialogContext, true), label: 'Substituir', icon: const Icon(Icons.cloud_upload_outlined)),
                ]),
              ),
            );
            if (confirm != true || !mounted) return;
          }
        } else if (state.cloudRestorePending) {
          // Aparelho apagado e depois alterado: também só com confirmação.
          final cloud = await CloudService.downloadSnapshot(current);
          if (!mounted) return;
          if (AppState.backupHasData(cloud?.payload)) {
            final counts = AppState.backupCounts(cloud!.payload);
            final confirm = await showSurgeDialog<bool>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Substituir o backup da nuvem?'),
                content: Text('Este aparelho foi apagado e depois alterado. Enviar agora vai substituir o backup da nuvem, que tem ${counts.characters} ficha(s) e ${counts.campaigns} campanha(s). Continuar?'),
                actions: abyssDialogActions([
                  OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
                  DangerButton(onPressed: () => Navigator.pop(dialogContext, true), label: 'Substituir', icon: const Icon(Icons.cloud_upload_outlined)),
                ]),
              ),
            );
            if (confirm != true || !mounted) return;
          }
        }
        await CloudService.uploadBackup(current, state.cloudPayload());
        // Enviado: a nuvem passa a ser este aparelho.
        if (state.cloudRestorePending) await state.setCloudRestorePending(false);
        _message('Dados enviados para a nuvem.', kind: GrimorioNoticeKind.success);
      });

  Future<void> _download() => _run(() async {
        final current = await CloudService.ensureSession();
        if (!mounted) return;
        setState(() => session = current);
        final data = await CloudService.downloadBackup(current);
        if (data == null) {
          _message('Nenhum backup encontrado na nuvem.');
          return;
        }
        if (!mounted) return;
        final confirm = await showSurgeDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            actionsOverflowDirection: VerticalDirection.up,
            title: const Text('Restaurar da nuvem?'),
            content: const Text('Os dados locais de fichas, sistemas, campanhas e preferências serão substituídos pelo backup da nuvem.'),
            actions: abyssDialogActions([
              OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
              DangerButton(onPressed: () => Navigator.pop(dialogContext, true), label: 'Restaurar', icon: const Icon(Icons.restore)),
            ]),
          ),
        );
        if (confirm != true || !mounted) return;
        final state = context.read<AppState>();
        await state.replaceFromBackup(data);
        // A nuvem voltou: fim da proteção do "Apagar todos os dados".
        await state.setCloudRestorePending(false);
        _message('Dados restaurados da nuvem.', kind: GrimorioNoticeKind.success);
      });

  /// "Enviar mesmo assim" (1.3.96): confirma e envia sem os itens da nuvem
  /// que não puderam ser lidos (só com a cópia guardada).
  Future<void> _sendWithoutUnreadable() async {
    final confirmed = await showSurgeDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Enviar mesmo assim?'),
        content: const Text('Estes itens serão removidos da nuvem. Uma cópia continua guardada neste aparelho.'),
        actions: abyssDialogActions([
          OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Enviar')),
        ]),
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      final result = await context.read<AppState>().sendWithoutUnreadable();
      _message(result);
    });
  }

  Future<void> _syncNow() => _run(() async {
        final result = await context.read<AppState>().syncNow();
        final refreshed = await CloudService.loadSession();
        if (mounted) setState(() => session = refreshed);
        _message(result);
      });

  Future<void> _backupFile() => _run(() async {
        await RpgFileService.exportBackup(context.read<AppState>());
        _message('Backup local gerado.', kind: GrimorioNoticeKind.success);
      });

  @override
  Widget build(BuildContext context) {
    // 2.9.0: observa só o que a tela mostra (dados, uso do armazenamento e
    // estado da sincronização).
    context.select<AppState, (AppDataKey, List<String>, int, bool, String, DateTime?)>((s) => (appDataKey(s), s.cloudUnreadableItems, s.storageUsage, s.autoSync, s.syncStatus, s.lastSyncUtc));
    final state = context.read<AppState>();
    final current = session;
    final anonymous = current?.isAnonymous ?? false;
    final connected = current != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Dados e sincronização')),
      body: CenteredContent(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (state.cloudUnreadableItems.isNotEmpty) ...[
            _CloudUnreadableWarning(
              items: state.cloudUnreadableItems,
              busy: busy,
              onKeep: state.keepUnreadableInCloud,
              onSend: _sendWithoutUnreadable,
            ),
            const SizedBox(height: 12),
          ],
          _StorageUsageText(bytes: state.storageUsage),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: AbyssArtIcon(abyssSettingsArt('cfg_import_export')),
              title: const Text('Importar, exportar e backup local'),
              subtitle: const Text('Compartilhe fichas, sistemas e campanhas ou restaure arquivos .rpg.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportExportScreen())),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(
                !CloudService.configured
                    ? Icons.cloud_off_outlined
                    : connected
                        ? anonymous
                            ? Icons.cloud_outlined
                            : Icons.cloud_done_outlined
                        : Icons.cloud_sync_outlined,
              ),
              title: Text(
                !CloudService.configured
                    ? 'Nuvem aguardando configuração'
                    : connected
                        ? anonymous
                            ? 'Nuvem ativa'
                            : 'Nuvem protegida'
                        : 'Nuvem indisponível',
              ),
              subtitle: Text(
                !CloudService.configured
                    ? 'A conexão com a nuvem não está configurada neste site/PWA.'
                    : connected
                        ? anonymous
                            ? 'Seus dados sincronizam sem cadastro. Proteja a nuvem para poder recuperá-la em outro aparelho.'
                            : 'Protegida por ${current.email}.'
                        : connectionError ?? 'Não foi possível iniciar a sincronização.',
              ),
              trailing: busy ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2)) : null,
            ),
          ),
          if (!connected && CloudService.configured) ...[
            const SizedBox(height: 12),
            WideButton(
              kind: WideButtonKind.primary,
              onPressed: busy ? null : _activateAnonymous,
              icon: const Icon(Icons.cloud_sync_outlined),
              label: 'Tentar ativar nuvem',
            ),
          ],
          if (connected && anonymous) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AbyssTabTitle('Proteja sua nuvem', compact: true),
                    const SizedBox(height: 6),
                    const Text('Opcional. Vincule um e-mail para recuperar suas fichas caso troque de aparelho, remova o PWA ou limpe os dados do navegador.'),
                    const SizedBox(height: 14),
                    TextField(
                      controller: protectEmail,
                      enabled: !busy,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'E-mail', prefixIcon: Icon(Icons.email_outlined)),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: protectPassword,
                      enabled: !busy,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Senha', prefixIcon: Icon(Icons.lock_outline)),
                    ),
                    const SizedBox(height: 12),
                    WideButton(
                      kind: WideButtonKind.primary,
                      onPressed: busy ? null : _protectCloud,
                      icon: const Icon(Icons.shield_outlined),
                      label: 'Proteger minha nuvem',
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (connected) ...[
            const SizedBox(height: 12),
            WideButton(kind: WideButtonKind.primary, onPressed: busy ? null : _syncNow, icon: const Icon(Icons.sync), label: 'Sincronizar agora'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: state.autoSync,
              onChanged: busy ? null : state.setAutoSync,
              title: const Text('Sincronização automática'),
              subtitle: Text(state.syncStatus),
              secondary: AbyssArtIcon(abyssSettingsArt('cfg_sync')),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Opções manuais'),
              children: [
                ListTile(leading: const Icon(Icons.cloud_upload_outlined), title: const Text('Forçar envio deste aparelho'), onTap: busy ? null : _upload),
                ListTile(leading: const Icon(Icons.cloud_download_outlined), title: const Text('Restaurar cópia da nuvem'), onTap: busy ? null : _download),
              ],
            ),
          ],
          const SizedBox(height: 8),
          WideButton(
            onPressed: busy || !CloudService.configured ? null : _signInExisting,
            icon: const Icon(Icons.restore_outlined),
            label: 'Já protegi minha nuvem — recuperar conta',
          ),
          const SizedBox(height: 8),
          // 2.0.0: privacidade — relatórios de erro (padrão ligado).
          const ErrorReportTile(),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const AbyssTabTitle('Dados deste aparelho', compact: true),
                const SizedBox(height: 10),
                Text('${state.characters.length} fichas • ${state.systems.length} sistemas'),
                Text('${state.campaigns.length} campanhas'),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          WideButton(onPressed: busy ? null : _backupFile, icon: const Icon(Icons.save_alt), label: 'Gerar backup local .rpg'),
          const SizedBox(height: 14),
          Text(state.lastSyncUtc == null ? 'Ainda não houve sincronização neste aparelho.' : 'Última sincronização: ${state.lastSyncUtc!.toLocal()}'),
          const SizedBox(height: 6),
          const Text('A nuvem anônima funciona sem cadastro. O vínculo de e-mail é opcional e serve para recuperação em outros aparelhos.'),
        ],
      )),
    );
  }
}

/// "Espaço usado neste aparelho: X,X MB de cerca de 5 MB" (na cor de alerta
/// acima de 80%).
class _StorageUsageText extends StatelessWidget {
  final int bytes;
  const _StorageUsageText({required this.bytes});

  @override
  Widget build(BuildContext context) {
    final megabytes = (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');
    final high = bytes > storageQuotaBytes * .8;
    final scheme = Theme.of(context).colorScheme;
    return Row(children: [
      Icon(Icons.storage_outlined, size: 18, color: high ? scheme.error : scheme.onSurfaceVariant),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          'Espaço usado neste aparelho: $megabytes MB de cerca de 5 MB',
          key: const ValueKey('storage-usage'),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: high ? scheme.error : scheme.onSurfaceVariant, fontWeight: high ? FontWeight.w700 : null),
        ),
      ),
    ]);
  }
}

/// 1.3.96 — itens da nuvem que este aparelho não conseguiu ler (mesmo estilo
/// dos avisos do app). "Manter na nuvem" não envia nada; "Enviar mesmo assim"
/// pede confirmação e envia sem eles.
class _CloudUnreadableWarning extends StatelessWidget {
  final List<String> items;
  final bool busy;
  final VoidCallback onKeep;
  final VoidCallback onSend;

  const _CloudUnreadableWarning({required this.items, required this.busy, required this.onKeep, required this.onSend});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = TextStyle(color: scheme.onErrorContainer);
    return MaterialBanner(
      key: const ValueKey('cloud-unreadable-warning'),
      backgroundColor: scheme.errorContainer,
      leading: Icon(Icons.cloud_off_outlined, color: scheme.onErrorContainer),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Estes itens da nuvem não puderam ser lidos neste aparelho:', style: text),
          const SizedBox(height: 6),
          for (final item in items) Text('• $item', style: text.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Uma cópia foi guardada neste aparelho e vai junto no backup exportado.', style: text),
        ],
      ),
      actions: [
        OutlinedButton(onPressed: busy ? null : onKeep, child: const Text('Manter na nuvem')),
        FilledButton(onPressed: busy ? null : onSend, child: const Text('Enviar mesmo assim')),
      ],
    );
  }
}
