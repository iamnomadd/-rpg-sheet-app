// 2.18.0 — movimento contínuo do personagem parado (respiração e vento) a
// cerca de 30 quadros por segundo. Com o app desenhando na taxa da tela
// (90 ou 120 Hz no Android), um AnimationController comum pede um quadro novo
// a cada atualização da tela e esquenta o celular à toa. Este ticker espera
// ~33 ms entre um quadro e o pedido do próximo; o valor da animação continua
// vindo do tempo do quadro, então amplitude, duração, curvas e poses não
// mudam (só há menos quadros por segundo).
//
// Fica parado quando a página está fora da tela (TickerMode, como o
// SingleTickerProviderStateMixin) e quando o app está em segundo plano (sem
// quadros, o pedido espera). "Reduzir movimento" é tratado por quem usa
// (o controlador fica parado).
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Intervalo entre os quadros do movimento contínuo (~30 por segundo).
const Duration kLowRateTickInterval = Duration(microseconds: 33333);

/// Margem para o quadro seguinte cair perto do intervalo (meio quadro a
/// 120 Hz): a espera é [kLowRateTickInterval] menos esta margem.
const Duration kLowRateTickLead = Duration(milliseconds: 4);

/// [Ticker] que pede no máximo um quadro a cada [interval].
class LowRateTicker extends Ticker {
  LowRateTicker(super.onTick, {this.interval = kLowRateTickInterval, super.debugLabel});

  final Duration interval;
  Timer? _wait;

  @override
  bool get shouldScheduleTick => super.shouldScheduleTick && _wait == null;

  @override
  void scheduleTick({bool rescheduling = false}) {
    // O primeiro quadro (start) sai na hora; os seguintes esperam.
    if (!rescheduling) {
      super.scheduleTick();
      return;
    }
    final delay = interval - kLowRateTickLead;
    _wait = Timer(delay > Duration.zero ? delay : Duration.zero, () {
      _wait = null;
      if (super.shouldScheduleTick) super.scheduleTick();
    });
  }

  @override
  void unscheduleTick() {
    _wait?.cancel();
    _wait = null;
    super.unscheduleTick();
  }

  @override
  void dispose() {
    _wait?.cancel();
    _wait = null;
    super.dispose();
  }
}

/// Como o [SingleTickerProviderStateMixin], mas com um [LowRateTicker].
mixin LowRateTickerProviderStateMixin<T extends StatefulWidget> on State<T> implements TickerProvider {
  LowRateTicker? _ticker;
  ValueListenable<TickerModeData>? _tickerModeNotifier;

  @override
  Ticker createTicker(TickerCallback onTick) {
    assert(_ticker == null, '$runtimeType: LowRateTickerProviderStateMixin cria um ticker só.');
    _ticker = LowRateTicker(onTick, debugLabel: kDebugMode ? 'created by ${describeIdentity(this)}' : null);
    _updateTickerModeNotifier();
    _updateTicker();
    return _ticker!;
  }

  @override
  void activate() {
    super.activate();
    _updateTickerModeNotifier();
    _updateTicker();
  }

  @override
  void dispose() {
    _tickerModeNotifier?.removeListener(_updateTicker);
    _tickerModeNotifier = null;
    super.dispose();
  }

  void _updateTicker() {
    final values = _tickerModeNotifier?.value;
    if (_ticker == null || values == null) return;
    _ticker!.muted = !values.enabled;
    _ticker!.forceFrames = values.forceFrames;
  }

  void _updateTickerModeNotifier() {
    final notifier = TickerMode.getValuesNotifier(context);
    if (notifier == _tickerModeNotifier) return;
    _tickerModeNotifier?.removeListener(_updateTicker);
    notifier.addListener(_updateTicker);
    _tickerModeNotifier = notifier;
  }
}
