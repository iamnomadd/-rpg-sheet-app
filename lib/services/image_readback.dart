import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'web_platform.dart';

/// Leitura dos pixels de uma imagem (`toByteData`) segura com o skwasm em
/// várias threads (2.12.0).
///
/// Causa: no build Wasm com COOP/COEP (crossOriginIsolated), o skwasm
/// rasteriza numa thread de trabalho e usa a MESMA superfície para desenhar os
/// quadros da tela e para ler imagens. Cada uso muda o tamanho dela e espera a
/// resposta da outra thread; se um quadro da tela começa nesse intervalo, ele
/// devolve a superfície ao tamanho da tela antes da leitura, e a imagem sai
/// cortada no tamanho da tela (exportação) ou com pixels errados (bbox das
/// imagens próprias). Em uma thread só (sem os cabeçalhos) e no JS não há essa
/// intercalação.
///
/// Contorno: com crossOriginIsolated, os quadros da tela esperam durante a
/// leitura (o pedido de quadro é refeito no fim), e a leitura é repetida até
/// dar o mesmo resultado duas vezes seguidas. Sem crossOriginIsolated (ou fora
/// do Web) é só `image.toByteData`, como antes.
Future<ByteData?> readImageBytes(ui.Image image, {ui.ImageByteFormat format = ui.ImageByteFormat.rawRgba}) {
  if (!kIsWeb || !WebPlatform.instance.isCrossOriginIsolated()) return image.toByteData(format: format);
  return _withFramesPaused(() async {
    // Deixa terminar um quadro que já estava sendo desenhado.
    await Future<void>.delayed(_settle);
    var last = await image.toByteData(format: format);
    for (var i = 0; i < _maxAttempts; i++) {
      final next = await image.toByteData(format: format);
      if (sameImageBytes(last, next)) return next;
      last = next;
      await Future<void>.delayed(_settle);
    }
    throw StateError('Leitura da imagem instável.');
  });
}

const _settle = Duration(milliseconds: 50);
const _maxAttempts = 6;

/// Se as duas leituras são iguais byte a byte.
bool sameImageBytes(ByteData? a, ByteData? b) {
  if (a == null || b == null) return a == b;
  if (a.lengthInBytes != b.lengthInBytes) return false;
  final x = a.buffer.asUint8List(a.offsetInBytes, a.lengthInBytes);
  final y = b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes);
  for (var i = 0; i < x.length; i++) {
    if (x[i] != y[i]) return false;
  }
  return true;
}

var _pauseDepth = 0;
ui.FrameCallback? _savedBeginFrame;
ui.VoidCallback? _savedDrawFrame;
var _frameMissed = false;
var _paused = false;
Timer? _pauseLimit;

/// Tempo máximo com os quadros em espera: passado isso, a tela volta a
/// desenhar mesmo que a leitura não tenha terminado (nunca fica parada).
const framesPauseLimit = Duration(seconds: 5);

/// Segura os quadros da tela enquanto [body] roda: o quadro pedido nesse
/// tempo é refeito no fim (nada se perde; a tela só espera).
Future<T> _withFramesPaused<T>(Future<T> Function() body) async {
  if (_pauseDepth++ == 0) _pauseFrames();
  try {
    return await body();
  } finally {
    if (--_pauseDepth == 0) _resumeFrames();
  }
}

void _pauseFrames() {
  final dispatcher = ui.PlatformDispatcher.instance;
  _savedBeginFrame = dispatcher.onBeginFrame;
  _savedDrawFrame = dispatcher.onDrawFrame;
  _frameMissed = false;
  _paused = true;
  dispatcher.onBeginFrame = (_) => _frameMissed = true;
  dispatcher.onDrawFrame = () {};
  _pauseLimit = Timer(framesPauseLimit, _resumeFrames);
}

void _resumeFrames() {
  _pauseLimit?.cancel();
  _pauseLimit = null;
  if (!_paused) return;
  _paused = false;
  final dispatcher = ui.PlatformDispatcher.instance;
  dispatcher.onBeginFrame = _savedBeginFrame;
  dispatcher.onDrawFrame = _savedDrawFrame;
  _savedBeginFrame = null;
  _savedDrawFrame = null;
  if (_frameMissed) dispatcher.scheduleFrame();
}
