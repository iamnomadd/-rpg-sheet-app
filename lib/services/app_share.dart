import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import 'web_platform.dart';

/// Ponto único de compartilhamento do app (2.11.0).
///
/// No Web, o share_plus 12 só cai no contorno (baixar o arquivo ou abrir o
/// mailto) quando o navegador tem navigator.canShare; sem ele, o build Wasm
/// falha em vez de cair no contorno. Aqui, sem navigator.canShare, o app faz
/// o mesmo contorno do share_plus no build JS: baixa cada arquivo com o mesmo
/// nome ou abre `mailto:?subject=...&body=...`. Com canShare, segue o
/// share_plus normalmente. Nos testes, troque [instance] por uma versão falsa.
class AppShare {
  static AppShare instance = AppShare();

  Future<void> share(ShareParams params) async {
    if (kIsWeb && !WebPlatform.instance.hasCanShare()) {
      await _fallback(params);
      return;
    }
    await SharePlus.instance.share(kIsWeb ? webParams(params) : params);
  }

  /// O mesmo contorno do share_plus 12.0.2 no Web (downloadFallbackEnabled e
  /// mailToFallbackEnabled, ambos ligados por padrão).
  Future<void> _fallback(ShareParams params) async {
    final web = WebPlatform.instance;
    final files = params.files;
    if (files != null && files.isNotEmpty) {
      for (final (index, file) in files.indexed) {
        final bytes = await file.readAsBytes();
        final name = params.fileNameOverrides?.elementAt(index) ?? file.name;
        if (!web.download(bytes, name, 'application/octet-stream')) {
          throw Exception('Failed to to download files');
        }
      }
      return;
    }
    final url = shareMailtoUrl(params);
    if (!web.openUrl(url)) throw Exception('Navigator.canShare() is unavailable');
  }
}

/// No Web, texto sem arquivo com navigator.canShare: o share_plus 10 (o de
/// antes) só abria o mailto quando faltava o canShare; com canShare false ou
/// erro no navigator.share ele dava erro (o resumo avisa a falha e o convite
/// copia a mensagem). O 12 abriria o mailto nesses casos; desligar o contorno
/// de mailto mantém o comportamento de antes. Arquivos seguem iguais (o 10 e o
/// 12 baixam nos mesmos casos).
ShareParams webParams(ShareParams params) {
  final files = params.files;
  if (files != null && files.isNotEmpty) return params;
  return ShareParams(
    text: params.text,
    subject: params.subject,
    title: params.title,
    uri: params.uri,
    sharePositionOrigin: params.sharePositionOrigin,
    mailToFallbackEnabled: false,
  );
}

/// `mailto:?subject=...&body=...`, codificado como no share_plus.
String shareMailtoUrl(ShareParams params) {
  final subject = params.subject;
  final query = {
    if (subject != null) 'subject': subject,
    'body': params.text ?? params.uri?.toString() ?? '',
  };
  return Uri(
    scheme: 'mailto',
    query: query.entries.map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}').join('&'),
  ).toString();
}
