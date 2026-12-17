import 'dart:typed_data';

import 'web_platform_stub.dart' if (dart.library.js_interop) 'web_platform_web.dart' as impl;

/// Estado da instalação do app (PWA) neste navegador.
enum InstallState {
  /// Já instalado (display-mode standalone) ou fora do Web: não mostra nada.
  none,

  /// Android/Chrome com o evento beforeinstallprompt disponível: botão.
  prompt,

  /// iPhone/iPad no navegador: instrução curta (não há botão possível).
  ios,
}

/// Ponte com o navegador (baixar arquivo, compartilhar, instalar o app).
/// Nos testes, troque [instance] por uma versão falsa.
class WebPlatform {
  static WebPlatform instance = WebPlatform();

  /// Se o navegador consegue compartilhar arquivos de imagem (navigator.canShare).
  /// 2.0.8: [count] imagens no mesmo compartilhamento (páginas da imagem da ficha).
  bool canShareFiles({int count = 1}) => impl.canShareFiles(count: count);

  /// Se o navegador tem o compartilhamento de texto (navigator.share).
  bool canShareText() => impl.canShareText();

  /// Se a página está com crossOriginIsolated (2.12.0: COOP/COEP do
  /// web/_headers; skwasm em várias threads).
  bool isCrossOriginIsolated() => impl.isCrossOriginIsolated();

  /// Se o navegador tem navigator.canShare (2.11.0: sem ele, o AppShare faz
  /// o contorno do share_plus).
  bool hasCanShare() => impl.hasCanShare();

  /// 2.14.0: tira o splash do index.html (a única tela de carregamento),
  /// chamado quando o app termina de carregar os dados. Fora do Web: nada.
  void hideSplash() => impl.hideSplash();

  /// Abre [url] numa nova janela (como o url_launcher_web). false se falhar.
  bool openUrl(String url) => impl.openUrl(url);

  /// Baixa [bytes] como o arquivo [fileName]. false fora do Web ou se falhar.
  bool download(Uint8List bytes, String fileName, String mimeType) => impl.download(bytes, fileName, mimeType);

  InstallState installState() => switch (impl.installState()) {
        'prompt' => InstallState.prompt,
        'ios' => InstallState.ios,
        _ => InstallState.none,
      };

  /// Abre o pedido de instalação do navegador; true se a pessoa aceitou.
  Future<bool> promptInstall() => impl.promptInstall();

  /// Avisa [onChange] quando a instalação fica disponível ou termina.
  /// Devolve a função que cancela o aviso.
  void Function() onInstallStateChange(void Function() onChange) => impl.onInstallStateChange(onChange);
}
