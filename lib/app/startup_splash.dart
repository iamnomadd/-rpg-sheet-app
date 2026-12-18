// 2.17.0 — abertura só com a carta do index.html. O splash fica até a
// PRIMEIRA tela real estar desenhada: os dados carregados (AppState.loaded)
// e o AccessGate com a primeira checagem feita (tela inicial ou de acesso).
// Só então, depois do quadro seguinte, o Flutter chama window.rpgHideSplash;
// o tempo mínimo de 3 s e o fade ficam no index.html. Acontece uma vez por
// carregamento da página (abertura a frio); voltar do segundo plano ou
// navegar no app não mostra a carta.
import 'package:flutter/widgets.dart';

import '../services/web_platform.dart';

class StartupSplash {
  StartupSplash._();

  static bool _dataLoaded = false;
  static bool _gateReady = false;
  static bool _hidden = false;

  /// Quem tira o splash (trocado nos testes).
  @visibleForTesting
  static void Function() hide = () => WebPlatform.instance.hideSplash();

  /// O splash já foi pedido para sair.
  static bool get hidden => _hidden;

  /// Os dados do app terminaram de carregar.
  static void dataLoaded() {
    if (_dataLoaded) return;
    _dataLoaded = true;
    _maybeHide();
  }

  /// O AccessGate terminou a primeira checagem (vai mostrar o app ou a tela
  /// de acesso).
  static void gateReady() {
    if (_gateReady) return;
    _gateReady = true;
    _maybeHide();
  }

  static void _maybeHide() {
    if (_hidden || !_dataLoaded || !_gateReady) return;
    _hidden = true;
    // Depois do quadro com a tela pronta, para não aparecer fundo vazio.
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) => hide());
    binding.scheduleFrame();
  }

  @visibleForTesting
  static void reset() {
    _dataLoaded = false;
    _gateReady = false;
    _hidden = false;
    hide = () => WebPlatform.instance.hideSplash();
  }
}
