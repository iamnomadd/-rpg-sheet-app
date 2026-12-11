// 2.12.0+232 — skwasm em várias threads (web/_headers com COOP/COEP) com a
// leitura de pixels segura (exportar imagem e imagens próprias iguais às de
// antes).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/services/image_readback.dart';
import 'package:rpg_sheet_app/services/web_platform.dart';

Future<ui.Image> _pattern(int w, int h) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = const Color(0xFFFF0000));
  canvas.drawRect(Rect.fromLTWH(w - 2.0, h - 2.0, 2, 2), Paint()..color = const Color(0xFF0000FF));
  return recorder.endRecording().toImage(w, h);
}

void main() {
  group('1) leitura de pixels', () {
    testWidgets('fora do Web (e sem crossOriginIsolated) é o toByteData de antes', (tester) async {
      await tester.runAsync(() async {
        final image = await _pattern(8, 6);
        final direct = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final read = await readImageBytes(image);
        expect(sameImageBytes(direct, read), isTrue);
        final rgba = read!.buffer.asUint8List();
        expect(rgba.length, 8 * 6 * 4);
        expect(rgba.sublist(0, 4), [255, 0, 0, 255]);
        expect(rgba.sublist(rgba.length - 4), [0, 0, 255, 255]);
        final png = await readImageBytes(image, format: ui.ImageByteFormat.png);
        expect(png!.buffer.asUint8List().sublist(1, 4), 'PNG'.codeUnits);
        image.dispose();
      });
      expect(WebPlatform().isCrossOriginIsolated(), isFalse);
    });

    test('sameImageBytes: tamanho e conteúdo', () {
      ByteData b(List<int> v) => ByteData.sublistView(Uint8List.fromList(v));
      expect(sameImageBytes(b([1, 2, 3]), b([1, 2, 3])), isTrue);
      expect(sameImageBytes(b([1, 2, 3]), b([1, 2, 4])), isFalse);
      expect(sameImageBytes(b([1, 2, 3]), b([1, 2])), isFalse);
      expect(sameImageBytes(null, null), isTrue);
      expect(sameImageBytes(b([1]), null), isFalse);
    });

    test('exportar imagem e imagens próprias leem os pixels pelo readImageBytes', () {
      final direct = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final path = f.path.replaceAll('\\', '/');
        // O de fora do Web (custom_sprite_encoder_io) não roda no navegador.
        if (path.endsWith('services/image_readback.dart') || path.endsWith('custom_sprite_encoder_io.dart')) continue;
        if (f.readAsStringSync().contains('.toByteData(')) direct.add(path);
      }
      expect(direct, isEmpty);
      expect(File('lib/screens/character/character_share_image.dart').readAsStringSync(), contains('readImageBytes(image, format: ui.ImageByteFormat.png)'));
      expect(RegExp(r'readImageBytes\(image\)').allMatches(File('lib/screens/character/custom_sprite_fit.dart').readAsStringSync()).length, 3);
      expect(File('lib/screens/character/custom_sprite_encoder_web.dart').readAsStringSync(), contains('readImageBytes(image, format: ui.ImageByteFormat.png)'));
    });

    test('com crossOriginIsolated: quadros em espera, leitura repetida até repetir o resultado', () {
      final src = File('lib/services/image_readback.dart').readAsStringSync();
      expect(src, contains('if (!kIsWeb || !WebPlatform.instance.isCrossOriginIsolated()) return image.toByteData(format: format);'));
      expect(src, contains('dispatcher.onBeginFrame = (_) => _frameMissed = true;'));
      expect(src, contains('_pauseLimit = Timer(framesPauseLimit, _resumeFrames);'));
      expect(framesPauseLimit, const Duration(seconds: 5));
      expect(src, contains('if (_frameMissed) dispatcher.scheduleFrame();'));
      expect(src, contains('if (sameImageBytes(last, next)) return next;'));
    });
  });

  group('2) web/_headers', () {
    test('COOP same-origin e COEP credentialless para todas as rotas (formato do Cloudflare Pages)', () {
      expect(File('web/_headers').readAsStringSync(), '/*\n  Cross-Origin-Opener-Policy: same-origin\n  Cross-Origin-Embedder-Policy: credentialless\n');
    });

    test('CLAUDE.md: o web/_headers e como desfazer', () {
      final md = File('CLAUDE.md').readAsStringSync();
      final deploy = md.substring(md.indexOf('### Deploy'), md.indexOf('## Contexto do projeto'));
      expect(deploy, contains('web/_headers define COOP same-origin e COEP credentialless para o skwasm rodar em várias threads; para desfazer, basta apagar o arquivo.'));
      expect(deploy, isNot(contains('Não usamos `web/_headers`')));
    });

    test('versão 2.12.0+232 nos 4 arquivos', () {
      expect(File('pubspec.yaml').readAsStringSync(), contains('version: 2.12.0+232'));
      expect(File('lib/core/app_version.dart').readAsStringSync(), allOf(contains("appVersion = '2.12.0'"), contains('appBuildNumber = 232')));
      expect(File('web/version.json').readAsStringSync(), contains('"fullVersion": "2.12.0+232"'));
      expect(File('web/rpg_service_worker.js').readAsStringSync(), contains("const VERSION='2.12.0+232';"));
    });
  });
}
