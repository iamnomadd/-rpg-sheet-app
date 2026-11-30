import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/abyss_art_icon.dart';
import '../../app/abyss_theme.dart';
import '../../app/theme.dart';
import '../../services/app_state.dart';
import 'theme_screen.dart';
import 'beta_check_screen.dart';
import 'invite_manager_screen.dart';
import 'share_with_friend.dart';
import 'account_screen.dart';
import '../../services/cloud_service.dart';
import '../../core/app_version.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return SafeArea(
      child: Scaffold(
        appBar: AppBar(title: const Text('Configurações')),
        body: ListView(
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
            FutureBuilder<CloudSession?>(
              future: CloudService.loadSession(),
              builder: (context, snap) {
                // 1.3.90: "Compartilhar com um amigo" fica aqui, antes de
                // "Manutenção": na Administração (admin) ou na seção
                // "Compartilhar" (os outros e sem sessão).
                if(snap.connectionState!=ConnectionState.done) return const SizedBox.shrink();
                final session=snap.data;
                if(session==null) return const ShareWithFriendSection();
                return FutureBuilder<bool>(
                  future: CloudService.isAppAdmin(session),
                  builder:(context,adminSnap){
                    if(adminSnap.connectionState!=ConnectionState.done) return const SizedBox.shrink();
                    if(adminSnap.data!=true) return const ShareWithFriendSection();
                    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                      const AbyssTabTitle('Administração', compact: true),
                      const SizedBox(height:8),
                      Card(child:ListTile(
                        leading:const AbyssArtIcon('assets/icons/skills/skill_nobility.webp'),
                        title:const Text('Gerenciar convites'),
                        subtitle:const Text('Crie, copie e revogue códigos de acesso ao Grimório.'),
                        trailing:const Icon(Icons.chevron_right),
                        onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const InviteManagerScreen())),
                      )),
                      const SizedBox(height:8),
                      const ShareWithFriendCard(),
                      const SizedBox(height:16),
                    ]);
                  },
                );
              },
            ),
            const AbyssTabTitle('Manutenção', compact: true),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: AbyssArtIcon(abyssSettingsArt('cfg_storage')),
                    title: const Text('Resumo dos dados locais'),
                    subtitle: Text('${state.characters.length} fichas • ${state.systems.length} sistemas • ${state.campaigns.length} campanhas • ${state.diceHistory.length} rolagens'),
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
                  const Divider(height: 1),
                  ListTile(
                    leading: const AbyssArtIcon('assets/icons/skills/skill_generic.webp'),
                    title: const Text('Limpar histórico de dados'),
                    subtitle: const Text('Remove somente o histórico de rolagens.'),
                    onTap: state.diceHistory.isEmpty ? null : () => _clearDice(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Center(child: Text(appVersionDisplay)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _clear(context),
              icon: AbyssArtIcon(abyssSettingsArt('cfg_delete_data'), size: 24),
              label: const Text('Apagar todos os dados locais'),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _clearDice(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Limpar histórico?'),
        content: const Text('As fichas, sistemas e campanhas não serão alterados.'),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Limpar')),
        ],
      ),
    );
    if (result == true && context.mounted) {
      context.read<AppState>().clearDiceHistory();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Histórico de rolagens limpo.')));
    }
  }

  Future<void> _clear(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => const _ClearAllDialog(),
    );
    if (result == true && context.mounted) {
      await context.read<AppState>().clearAll();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dados apagados deste aparelho. Sincronização automática desligada.')));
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
        title: const Text('Apagar todos os dados deste aparelho?'),
        content: SingleChildScrollView(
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
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: _ok ? () => Navigator.pop(context, true) : null, child: const Text('Apagar')),
        ],
      );
}
