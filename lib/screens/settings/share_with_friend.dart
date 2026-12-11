import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/app_share.dart';
import '../../services/web_platform.dart';
import '../../app/abyss_art_icon.dart';
import '../../widgets/install_app_prompt.dart';
import '../../widgets/grimorio_notice.dart';

/// Endereço do próprio site (sem domínio fixo no código); vazio fora do Web.
String currentSiteOrigin() => kIsWeb ? Uri.base.origin : '';

/// Mensagem do "Compartilhar com um amigo" com o endereço [origin] do site.
String friendShareMessage(String origin) => origin.isEmpty
    ? '⚔️ Um novo tomo foi aberto. No Grimório, cada ficha guarda sua história.'
    : '⚔️ Um novo tomo foi aberto. No Grimório, cada ficha guarda sua história. Abra o portão e instale no celular: $origin';

/// Abre o compartilhamento do sistema com a mensagem; sem compartilhamento
/// disponível (ou se falhar), copia a mensagem e avisa "Mensagem copiada".
/// Não tem relação com o código de vínculo da ficha com o Mestre.
Future<void> shareWithFriend(BuildContext context, {String? origin}) async {
  final message = friendShareMessage(origin ?? currentSiteOrigin());
  final notice = grimorioNoticeTarget(context);
  if (!kIsWeb || WebPlatform.instance.canShareText()) {
    try {
      await AppShare.instance.share(ShareParams(text: message, subject: 'Grimório'));
      return;
    } catch (_) {
      // Sem compartilhamento: copia abaixo.
    }
  }
  await Clipboard.setData(ClipboardData(text: message));
  notice?.show('Mensagem copiada', kind: GrimorioNoticeKind.success);
}

/// Cartão "Compartilhar com um amigo" (com o "Instalar app"), o mesmo para
/// todos (1.3.90: separado do título para ir na Administração).
class ShareWithFriendCard extends StatelessWidget {
  const ShareWithFriendCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('share-with-friend'),
      child: Column(children: [
        ListTile(
          leading: AbyssArtIcon(abyssSettingsArt('cfg_share_friend')),
          title: const Text('Compartilhar com um amigo'),
          subtitle: const Text('Envia o endereço do Grimório para alguém instalar.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => shareWithFriend(context),
        ),
        const InstallAppPrompt(asListTile: true),
      ]),
    );
  }
}
