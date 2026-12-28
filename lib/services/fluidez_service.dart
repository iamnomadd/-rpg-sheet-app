// 2.18.0 — estado da fluidez nativa (web/rpg_fluidez.js) para o app: a linha
// "Fluidez" da Verificação de integridade e o registro único de uma falha.
import 'error_reporter.dart';
import 'fluidez_stub.dart' if (dart.library.js_interop) 'fluidez_web.dart' as platform;

/// Como a fluidez está nesta abertura.
enum FluidezState {
  /// Script ativo: desenha na taxa da tela.
  active,

  /// Sem o script (fora do Chrome do Android, ou ele não carregou).
  browserDefault,

  /// Desligada por 7 dias depois de uma falha.
  off,
}

class FluidezStatus {
  final FluidezState state;
  final int fps;
  const FluidezStatus(this.state, [this.fps = 0]);
}

/// Texto da linha "Fluidez" da Verificação de integridade.
String fluidezLabel(FluidezStatus status) => switch (status.state) {
      FluidezState.active => '${status.fps} quadros por segundo',
      FluidezState.off => 'Desligada após uma falha',
      FluidezState.browserDefault => 'Padrão do navegador',
    };

class FluidezService {
  FluidezService._();

  /// Lê o estado do rpg_fluidez.js (fora da web: padrão do navegador).
  static FluidezStatus status() {
    try {
      final raw = platform.readFluidez();
      if (raw == null) return const FluidezStatus(FluidezState.browserDefault);
      return switch (raw.state) {
        'active' => FluidezStatus(FluidezState.active, raw.fps < 0 ? 0 : raw.fps),
        'off' => const FluidezStatus(FluidezState.off),
        _ => const FluidezStatus(FluidezState.browserDefault),
      };
    } catch (_) {
      return const FluidezStatus(FluidezState.browserDefault);
    }
  }

  /// Depois de uma falha da vigia, registra uma vez no ErrorReporter
  /// ('manual', mensagem genérica, sem dados pessoais). Espera o interruptor
  /// salvo ("Enviar relatórios de erro") antes de decidir.
  static Future<void> reportPendingFailure() async {
    try {
      if (!platform.fluidezPendingReport()) return;
      await ErrorReporter.loadEnabled();
      if (!ErrorReporter.configured || !ErrorReporter.enabled.value) return;
      ErrorReporter.report('manual', 'Fluidez nativa desligada após uma falha', null);
      platform.fluidezMarkReported();
    } catch (_) {}
  }
}
