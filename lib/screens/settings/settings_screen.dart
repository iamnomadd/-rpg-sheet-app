import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/abyss_art_icon.dart';
import '../../app/abyss_theme.dart';
import '../../app/theme.dart';
import '../../services/app_state.dart';
import '../../services/app_state_select.dart';
import 'theme_screen.dart';
import 'beta_check_screen.dart';
import 'invite_manager_screen.dart';
import 'share_with_friend.dart';
import 'account_screen.dart';
import '../../services/cloud_service.dart';
import '../../core/app_version.dart';
import '../../app/wide_layout.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/danger_button.dart';
import '../../widgets/wide_button.dart';
import '../../widgets/short_buttons.dart';
import '../../widgets/keyboard_form.dart';
import '../../widgets/surge_dialog.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 2.9.0: observa só os dados do app (contagens e integridade) e as
    // preferências desta tela.
    context.select<AppState, (AppDataKey, bool, bool, bool, bool, bool)>((s) => (appDataKey(s), s.largeText, s.compactMode, s.reduceAnimations, s.oledBackground, s.masterToolsEnabled));
    final state = context.read<AppState>();
    return SafeArea(
      child: Scaffold(
        appBar: AppBar(title: const Text('Configurações')),
        body: CenteredContent(child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const AbyssTabTitle('Conta', compact: true),
            const SizedBox(height: 8),
            Card(
              child: FutureBuilder<CloudSession?>(
                future: CloudService.loadSession(),
                builder:(context,snap){
                  final session=snap.data;
                  return ListTile(
                    leading:AbyssArtIcon(abyssSettingsArt('cfg_account')),
                    title:Text(session?.isAnonymous==false?'Minha conta':'Conta e acesso'),
                    subtitle:Text(session?.email.isNotEmpty==true?session!.email:'Gerencie sua sessão e sincronização.'),
                    trailing:const Icon(Icons.chevron_right),
                    onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AccountScreen())),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            const AbyssTabTitle('Aparência', compact: true),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: AbyssArtIcon(abyssSettingsArt('cfg_theme')),
                    title: const Text('Aparência e temas'),
                    subtitle: Text('Escolha entre ${appThemes.length} estilos visuais para o Grimório.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ThemeScreen())),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: AbyssArtIcon(abyssSettingsArt('cfg_text')),
                    title: const Text('Texto maior'),
                    subtitle: const Text('Aumenta os textos do aplicativo para facilitar a leitura.'),
                    value: state.largeText,
                    onChanged: state.setLargeText,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: AbyssArtIcon(abyssSettingsArt('cfg_density')),
                    title: const Text('Modo compacto'),
                    subtitle: const Text('Usa uma densidade ainda menor para mostrar mais conteúdo na tela.'),
                    value: state.compactMode,
                    onChanged: state.setCompactMode,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: AbyssArtIcon(abyssSettingsArt('cfg_motion')),
                    title: const Text('Reduzir animações'),
                    subtitle: const Text('Desativa movimentos decorativos do personagem 2D.'),
                    value: state.reduceAnimations,
                    onChanged: state.setReduceAnimations,
                  ),
                  const Divider(height: 1),
                  // 2.8.0: fundo em preto absoluto (só neste aparelho).
                  SwitchListTile(
                    key: const ValueKey('settings-oled'),
                    secondary: AbyssArtIcon(abyssSettingsArt('cfg_theme')),
                    title: const Text('Fundo OLED'),
                    subtitle: Text(oledBackgroundDescription(state.oledBackground)),
                    value: state.oledBackground,
                    onChanged: state.setOledBackground,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const AbyssTabTitle('Mestre', compact: true),
            const SizedBox(height: 8),
            Card(
              child: SwitchListTile(
                secondary: const AbyssArtIcon('assets/icons/skills/skill_war.webp'),
                title: const Text('Ativar ferramentas de Mestre'),
                subtitle: const Text('Exibe a área Mestre na navegação. Você pode jogar e mestrar no mesmo aparelho.'),
                value: state.masterToolsEnabled,
                onChanged: state.setMasterToolsEnabled,
              ),
            ),
            const SizedBox(height: 16),
            // 1.3.91: Administração/Compartilhar sem piscar (ver abaixo).
            const _AdminShareSection(),
            const AbyssTabTitle('Manutenção', compact: true),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: AbyssArtIcon(abyssSettingsArt('cfg_storage')),
                    title: const Text('Resumo dos dados locais'),
                    subtitle: Text('${state.characters.length} fichas • ${state.systems.length} sistemas • ${state.campaigns.length} campanhas'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const AbyssArtIcon('assets/icons/skills/skill_investigation.webp'),
                    title: const Text('Verificação de integridade'),
                    subtitle: Text(
                      state.dataIntegrityIssues.isEmpty
                          ? 'Nenhum problema estrutural detectado.'
                          : '${state.dataIntegrityIssues.length} ponto(s) para revisar.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BetaCheckScreen()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Center(child: Text(appVersionDisplay)),
            const SizedBox(height: 12),
            // 2.6.0: botão largo de alerta com a arte de volta.
            WideButton(
              key: const ValueKey('settings-clear-data'),
              kind: WideButtonKind.danger,
              onPressed: () => _clear(context),
              icon: AbyssArtIcon(abyssSettingsArt('cfg_delete_data'), size: 24),
              label: 'Apagar todos os dados locais',
            ),
            const SizedBox(height: 20),
          ],
        )),
      ),
    );
  }

  Future<void> _clear(BuildContext context) async {
    final result = await showSurgeDialog<bool>(
      context: context,
      builder: (_) => const _ClearAllDialog(),
    );
    if (result == true && context.mounted) {
      await context.read<AppState>().clearAll();
      if (!context.mounted) return;
      showGrimorioNotice(context, 'Dados apagados deste aparelho. Sincronização automática desligada.', kind: GrimorioNoticeKind.success);
    }
  }
}

/// Confirmação do "Apagar todos os dados locais": só libera o botão depois de
/// digitar APAGAR.
class _ClearAllDialog extends StatefulWidget {
  const _ClearAllDialog();

  @override
  State<_ClearAllDialog> createState() => _ClearAllDialogState();
}

class _ClearAllDialogState extends State<_ClearAllDialog> {
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  bool get _ok => _confirm.text.trim().toUpperCase() == 'APAGAR';

  @override
  Widget build(BuildContext context) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Apagar todos os dados deste aparelho?'),
        contentPadding: kKeyboardFormDialogPadding,
        content: KeyboardFormContent(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Fichas, sistemas personalizados e campanhas serão apagados SÓ deste aparelho. A sincronização automática será desligada para não apagar o seu backup na nuvem. Para trazer os dados de volta, use Restaurar da nuvem em Dados e sincronização.'),
            const SizedBox(height: 14),
            TextField(
              controller: _confirm,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Digite APAGAR para confirmar'),
              onChanged: (_) => setState(() {}),
            ),
          ]),
        ),
        actions: abyssDialogActions([
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          DangerButton(onPressed: _ok ? () => Navigator.pop(context, true) : null, label: 'Apagar'),
        ]),
      );
}

/// "Administração" (admin) ou "Compartilhar" (os outros e sem sessão), com o
/// cartão "Compartilhar com um amigo" já no primeiro quadro (1.3.91).
///
/// O primeiro quadro usa o último "é admin" salvo; a verificação real roda
/// em seguida e, se o resultado mudar, atualiza a seção e o valor salvo. O
/// cartão de compartilhar tem a mesma key nas duas formas, então nunca é
/// removido e reinserido. Isto é só exibição: a tela de convites e o
/// servidor continuam exigindo admin.
class _AdminShareSection extends StatefulWidget {
  const _AdminShareSection();

  @override
  State<_AdminShareSection> createState() => _AdminShareSectionState();
}

class _AdminShareSectionState extends State<_AdminShareSection> {
  late bool _admin;

  @override
  void initState() {
    super.initState();
    _admin = context.read<AppState>().lastKnownAppAdmin;
    _verify();
  }

  Future<void> _verify() async {
    final state = context.read<AppState>();
    final bool admin;
    try {
      final session = await CloudService.loadSession();
      admin = session == null ? false : await CloudService.isAppAdmin(session);
    } catch (e) {
      // Sem resposta (rede, nuvem): fica o que já está na tela e o valor
      // salvo não muda.
      debugPrint('Verificar administrador falhou: $e');
      return;
    }
    await state.setLastKnownAppAdmin(admin);
    if (mounted && admin != _admin) setState(() => _admin = admin);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_admin) ...[
        const AbyssTabTitle('Administração', key: ValueKey('settings-admin-title'), compact: true),
        const SizedBox(height: 8),
        Card(
          key: const ValueKey('settings-invites'),
          child: ListTile(
            leading: const AbyssArtIcon('assets/icons/skills/skill_nobility.webp'),
            title: const Text('Gerenciar convites'),
            subtitle: const Text('Crie, copie e revogue códigos de acesso ao Grimório.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InviteManagerScreen())),
          ),
        ),
      ] else
        const AbyssTabTitle('Compartilhar', key: ValueKey('settings-share-title'), compact: true),
      const SizedBox(key: ValueKey('settings-share-gap'), height: 8),
      // Mesma key nas duas formas: o cartão nunca sai e volta.
      const ShareWithFriendCard(key: ValueKey('settings-share-card')),
      const SizedBox(height: 16),
    ]);
  }
}

/// 2.8.0: descrição do "Fundo OLED" (desligado / ligado).
String oledBackgroundDescription(bool on) => on
    ? 'A escuridão prevalece. Desligue para voltar ao padrão, onde a luz prevalece.'
    : 'Deixe a escuridão prevalecer. Fundo em preto absoluto, ideal para telas OLED.';
