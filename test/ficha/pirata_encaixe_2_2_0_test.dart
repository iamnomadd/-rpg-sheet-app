// 2.2.0 — Pirata esqueleto (arte pintada), a mesma área do personagem em
// todos os temas (260×212, contain, alinhada embaixo; card de 220) e as
// imagens próprias encaixadas (recorte do desenho, mesma escala entre os
// estados, pés na mesma linha; no envio, canvas comum; aviso de fundo opaco).
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_sprites.dart';
import 'package:rpg_sheet_app/screens/character/custom_sprite.dart';
import 'package:rpg_sheet_app/screens/character/custom_sprite_sheet.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _poses = ['incapacitated', 'critical', 'agony', 'normal'];
const _lifeFor = {'incapacitated': 0, 'critical': 2, 'agony': 4, 'normal': 10};

/// PNG [width]×[height] transparente com um retângulo opaco em [figure];
/// [background] pinta o fundo (imagem sem transparência).
Future<Uint8List> _figurePng(int width, int height, Rect figure, {Color color = const Color(0xFFCC8844), Color? background}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  if (background != null) canvas.drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), Paint()..color = background);
  canvas.drawRect(figure, Paint()..color = color);
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

String _uri(Uint8List png) => 'data:image/png;base64,${base64Encode(png)}';

/// Pixels de um data URI.
Future<({Uint8List rgba, int width, int height})> _pixels(String dataUri) async {
  final codec = await ui.instantiateImageCodec(customSpriteDataUriBytesOf(dataUri)!);
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final result = (rgba: data!.buffer.asUint8List(), width: image.width, height: image.height);
  image.dispose();
  return result;
}

Future<void> _settleAsync(WidgetTester tester, [int rounds = 20]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Ficha aberta na aba Em Cena (card "Estado do personagem").
Future<void> _pumpSheet(WidgetTester tester, {required String theme, int life = 10, bool reduceMotion = false, Size size = const Size(800, 4000), Map<String, String>? custom}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'theme_id': theme, 'reduce_animations': reduceMotion});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', resources: ['Vida']));
  state.characters.add(Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'sys',
    resourceValues: {'Vida': life},
    resourceMaxValues: {'Vida': 10},
    customSpriteEnabled: custom != null,
    customSpriteImages: custom ?? const {},
  ));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme(theme, false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await tester.pump(const Duration(milliseconds: 500));
}

Finder get _card => find.ancestor(of: find.text('Estado do personagem'), matching: find.byType(Card)).first;
Finder get _spriteImage => find.descendant(of: find.byKey(const ValueKey('character-sprite-area')), matching: find.byType(Image));

void main() {
  late String normal;
  late String agony;

  setUpAll(() async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    await binding.runAsync(() async {
      // Mesmo desenho (100×200), margens transparentes diferentes: no
      // Normal ele está embaixo; no Ferido, no alto e à esquerda.
      normal = _uri(await _figurePng(300, 400, const Rect.fromLTWH(100, 200, 100, 200)));
      agony = _uri(await _figurePng(300, 400, const Rect.fromLTWH(10, 10, 100, 200)));
    });
  });

  group('estilo e sprites', () {
    // 2.3.0: Vampírico e Cyberpunk também passaram a arte pintada (pedido).
    test("'parchment', 'arcane', 'vampire' e 'cyberpunk' = painted; o padrão = pixel", () {
      expect(characterArtStyleFor('parchment'), CharacterArtStyle.painted);
      expect(characterArtStyleFor('arcane'), CharacterArtStyle.painted);
      expect(characterArtStyleFor('vampire'), CharacterArtStyle.painted);
      expect(characterArtStyleFor('cyberpunk'), CharacterArtStyle.painted);
      for (final theme in ['classic', 'abyss']) {
        expect(characterArtStyleFor(theme), CharacterArtStyle.pixel, reason: theme);
      }
    });

    // 2.3.0: o Pirata passou ao capitão pirata (pedido).
    test('os 4 estados do Pirata apontam para pirate_captain_*.png', () {
      for (final pose in _poses) {
        expect(characterSpritePath(themeId: 'parchment', pose: pose), 'assets/character2d/pirate_captain_$pose.png');
      }
      expect(characterSpriteAreaWidth, 260);
      expect(characterSpriteAreaHeight, 212);
    });
  });

  group('card de combate', () {
    testWidgets('todos os temas: sprite com altura 212 e card de 220 nos 4 estados; filtro pelo estilo', (tester) async {
      // 2.3.0: sprites pintados novos (pedido).
      const themes = {'vampire': 'vampire_painted_', 'cyberpunk': 'cyber_merc_', 'parchment': 'pirate_captain_', 'arcane': 'arcane_', 'classic': 'assets/character2d/'};
      for (final entry in themes.entries) {
        final heights = <double>{};
        for (final pose in _poses) {
          await _pumpSheet(tester, theme: entry.key, life: _lifeFor[pose]!);
          final image = tester.widget<Image>(_spriteImage);
          // 2.7.0: a arte pintada vem num ResizeImage (tamanho exibido).
          final provider = image.image is ResizeImage ? (image.image as ResizeImage).imageProvider : image.image;
          expect((provider as AssetImage).assetName, contains(entry.value), reason: '${entry.key}/$pose');
          expect(tester.getSize(_spriteImage).height, 212, reason: '${entry.key}/$pose');
          expect(tester.getSize(_spriteImage).width, lessThanOrEqualTo(260), reason: '${entry.key}/$pose');
          expect(image.fit, BoxFit.contain);
          expect(image.alignment, Alignment.bottomCenter);
          expect(find.descendant(of: _card, matching: find.byWidgetPredicate((w) => w is SizedBox && w.height == 220)), findsOneWidget);
          final painted = characterArtStyleFor(entry.key) == CharacterArtStyle.painted;
          expect(image.filterQuality, painted ? FilterQuality.medium : FilterQuality.none, reason: entry.key);
          expect(image.isAntiAlias, painted, reason: entry.key);
          heights.add(tester.getSize(_card).height);
          await _finish(tester);
        }
        expect(heights, hasLength(1), reason: '${entry.key}: $heights');
      }
    });

    testWidgets('Crítico do Pirata: respiração leve (≤ 1,5%, topo ≤ 2 px, pés parados); com "reduzir movimento", parado', (tester) async {
      await _pumpSheet(tester, theme: 'parchment', life: 2);
      final breath = find.byKey(const ValueKey('painted-breath'));
      expect(breath, findsOneWidget);
      final bottom = tester.getRect(_spriteImage).bottom;
      var maxScale = 1.0;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final m = tester.widget<Transform>(breath).transform;
        expect(m.entry(1, 1), inInclusiveRange(1.0, 1.015));
        expect(m.entry(0, 1), 0.0);
        final rect = tester.getRect(_spriteImage);
        expect(rect.bottom, closeTo(bottom, .01));
        expect(rect.height - 212, inInclusiveRange(-.01, 2.01));
        if (m.entry(1, 1) > maxScale) maxScale = m.entry(1, 1);
      }
      expect(maxScale, greaterThan(1.003));
      await _finish(tester);

      await _pumpSheet(tester, theme: 'parchment', life: 2, reduceMotion: true);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.widget<Transform>(breath).transform.entry(1, 1), 1.0);
        expect(tester.getSize(_spriteImage).height, 212);
      }
      await _finish(tester);
    });
  });

  group('imagens próprias', () {

    test('bbox: só os pixels com alfa > 8; cantos opacos', () {
      final rgba = Uint8List(10 * 10 * 4);
      void alpha(int x, int y, int a) => rgba[(y * 10 + x) * 4 + 3] = a;
      alpha(2, 3, 9);
      alpha(6, 8, 255);
      alpha(9, 9, 8); // não conta
      expect(customSpriteAlphaBox(rgba, 10, 10), (left: 2, top: 3, width: 5, height: 6));
      expect(customSpriteAlphaBox(Uint8List(16), 2, 2), isNull);
      expect(customSpriteCornersOpaque(rgba, 10, 10), isFalse);
      expect(customSpriteCornersOpaque(Uint8List.fromList(List.filled(16, 255)), 2, 2), isTrue);
      expect(customSpriteSharedScale([(left: 0, top: 0, width: 100, height: 200), (left: 0, top: 0, width: 130, height: 50)], 260, 212), 212 / 200);
    });

    testWidgets('dois estados com margens diferentes: mesma escala e base na mesma linha', (tester) async {
      clearCustomSpriteBoundsCache();
      final images = {'normal': normal, 'agony': agony};
      final rects = <String, Rect>{};
      for (final pose in ['normal', 'agony']) {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: CustomSpriteView(dataUri: images[pose]!, pose: pose, breath: kAlwaysDismissedAnimation, reduceMotion: true, images: images),
              ),
            ),
          ),
        ));
        await _settleAsync(tester);
        final drawing = find.byKey(const ValueKey('custom-sprite-drawing'));
        expect(drawing, findsOneWidget, reason: pose);
        rects[pose] = tester.getRect(drawing);
        expect(tester.getSize(find.byType(CustomSpriteView)).height, 212);
      }
      // O desenho (100×200) ocupa a altura toda (212) nos dois.
      expect(rects['normal']!.size, rects['agony']!.size);
      expect(rects['normal']!.height, closeTo(212, .01));
      expect(rects['normal']!.width, closeTo(106, .01));
      expect(rects['normal']!.bottom, rects['agony']!.bottom);
      expect(rects['normal']!.center.dx, rects['agony']!.center.dx);
      // O bbox de cada imagem foi calculado uma vez (cache).
      expect(customSpriteBoundsComputations, 2);
      await tester.runAsync(() async {
        await customSpriteBoundsOf(normal);
        await customSpriteBoundsOf(agony);
      });
      expect(customSpriteBoundsComputations, 2);
      await _finish(tester);
    });

    testWidgets('no card de combate as imagens próprias também ficam na área de 212', (tester) async {
      clearCustomSpriteBoundsCache();
      await _pumpSheet(tester, theme: 'vampire', custom: {'normal': normal, 'agony': agony});
      await _settleAsync(tester);
      final drawing = tester.getRect(find.byKey(const ValueKey('custom-sprite-drawing')));
      expect(drawing.height, closeTo(212, .01));
      expect(find.descendant(of: _card, matching: find.byWidgetPredicate((w) => w is SizedBox && w.height == 220)), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('envio: as imagens saem recortadas, no mesmo canvas, com os pés na mesma linha', (tester) async {
      await tester.runAsync(() async {
        final result = await processCustomSpriteSeparate({
          'normal': await _figurePng(300, 400, const Rect.fromLTWH(100, 200, 100, 200)),
          'agony': await _figurePng(300, 400, const Rect.fromLTWH(10, 10, 100, 150)),
          'critical': await _figurePng(500, 500, const Rect.fromLTWH(300, 100, 80, 120)),
          'incapacitated': await _figurePng(300, 400, const Rect.fromLTWH(20, 300, 200, 60)),
        });
        expect(result.keys, ['normal', 'agony', 'critical', 'incapacitated']);
        final pixels = {for (final e in result.entries) e.key: await _pixels(e.value)};
        // Mesmo canvas: o maior bbox (200×200) mais 2% (4 px) de cada lado.
        for (final p in pixels.values) {
          expect((p.width, p.height), (208, 208));
        }
        final bottoms = {for (final e in pixels.entries) e.key: customSpriteAlphaBox(e.value.rgba, e.value.width, e.value.height)!};
        for (final entry in bottoms.entries) {
          final box = entry.value;
          expect(box.top + box.height, closeTo(204, 1), reason: '${entry.key}: pés na linha do chão');
          expect(box.left + box.width / 2, closeTo(104, 1), reason: '${entry.key}: centralizado');
        }
        // Mesma escala: os tamanhos do desenho se mantêm.
        expect(bottoms['normal']!.height, closeTo(200, 1));
        expect(bottoms['agony']!.height, closeTo(150, 1));
        expect(bottoms['critical']!.width, closeTo(80, 1));

        // Imagem única (fileira de 4) com margens diferentes: mesmo canvas.
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        for (final (i, top) in [100.0, 20.0, 60.0, 150.0].indexed) {
          canvas.drawRect(Rect.fromLTWH(i * 200 + 50, top, 90, 140), Paint()..color = const Color(0xFF8844CC));
        }
        final image = await recorder.endRecording().toImage(800, 300);
        final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
        image.dispose();
        final sheet = await processCustomSpriteSheet(png, CustomSpriteLayout.row4);
        final sizes = {for (final uri in sheet.values) await _pixels(uri)}.map((p) => (p.width, p.height)).toSet();
        expect(sizes, hasLength(1));
        expect(sizes.single.$2, lessThan(300), reason: 'recortada');
      });
    });

    testWidgets('fundo opaco: o diálogo mostra o aviso antes de salvar; com transparência, não', (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late Uint8List opaque;
      late Uint8List transparent;
      await tester.runAsync(() async {
        opaque = await _figurePng(800, 300, const Rect.fromLTWH(40, 40, 100, 200), background: const Color(0xFFFFFFFF));
        transparent = await _figurePng(800, 300, const Rect.fromLTWH(40, 40, 100, 200));
      });
      for (final (bytes, warns) in [(opaque, true), (transparent, false)]) {
        SharedPreferences.setMockInitialValues({'auto_sync': false});
        final state = AppState();
        final character = Character(id: 'c', name: 'C');
        state.characters.add(character);
        await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(onPressed: () => showCustomSpriteSheet(context, character, pick: () async => bytes), child: const Text('abrir')),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('abrir'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Adicionar imagem própria'));
        await tester.pump();
        await _settleAsync(tester, 40);
        expect(find.text(customSpriteOpaqueWarning), warns ? findsOneWidget : findsNothing);
        expect(find.text('Salvar'), findsOneWidget, reason: 'dá para salvar assim mesmo');
        await _finish(tester);
      }
    });
  });

  for (final size in const [Size(320, 568), Size(390, 844)]) {
    testWidgets('sem estouro em ${size.width.toInt()}x${size.height.toInt()} (Pirata e imagens próprias)', (tester) async {
      final overflows = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        final text = details.toString();
        if (text.contains('overflowed')) {
          overflows.add(text);
        } else {
          previous?.call(details);
        }
      };
      addTearDown(() => FlutterError.onError = previous);
      for (final pose in _poses) {
        await _pumpSheet(tester, theme: 'parchment', life: _lifeFor[pose]!, size: size);
        await _finish(tester);
      }
      await _pumpSheet(tester, theme: 'classic', size: size, custom: {'normal': normal, 'agony': agony});
      await _settleAsync(tester);
      await _finish(tester);
      FlutterError.onError = previous;
      expect(overflows.where((o) => o.contains('character_2d.dart') || o.contains('custom_sprite') || o.contains('character_painted_breath.dart')), isEmpty,
          reason: overflows.join('\n'));
    });
  }
}
