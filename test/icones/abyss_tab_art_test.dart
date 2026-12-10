import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_art_size.dart';
import 'package:rpg_sheet_app/app/abyss_tab_art.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/theme.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 2.9.0: os ícones são decodificados no tamanho exibido (ResizeImage sobre o
// AssetImage).
AssetImage _assetImage(ImageProvider p) => (p is ResizeImage ? p.imageProvider : p) as AssetImage;

const _files = ['tab_scene', 'tab_status', 'tab_abilities', 'tab_actions', 'tab_tree', 'tab_skills', 'tab_inventory', 'tab_sections'];
const _sheetTabs = ['general', 'attributesResources', 'abilities', 'skills', 'inventory', 'skillTree', 'sections'];

Future<void> _loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) fail('Fontes do SDK não encontradas em ${dir.path}.');
  for (final (family, files) in [
    ('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']),
    ('MaterialIcons', ['MaterialIcons-Regular.otf']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('${dir.path}/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

Future<AppState> _pumpSheet(WidgetTester tester, String themeId, {bool compact = false}) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false});
  final state = AppState();
  await state.setTheme(themeId);
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força'], resources: ['Vida', 'Energia']));
  // 1.3.96: classe com modelo de árvore e uma perícia para as 7 abas aparecerem.
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', className: 'Paladino', skills: ['Atletismo'], attributes: {'Força': 2}, abilities: ['Golpe'], inventory: ['Corda']));
  final theme = buildAppTheme(themeId, compact);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')), home: const CharacterScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return state;
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

String? _assetOf(Image image) => image.image is AssetImage || image.image is ResizeImage ? _assetImage(image.image).assetName : null;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadRealFonts();
  });

  test('os 8 arquivos existem e a pasta está declarada no pubspec', () {
    final onDisk = Directory('assets/icons/tabs').listSync().map((f) => f.uri.pathSegments.last).toSet();
    expect(onDisk, _files.map((f) => '$f.webp').toSet());
    expect(File('pubspec.yaml').readAsStringSync(), contains('    - assets/icons/action/\n    - assets/icons/tabs/\n'));
  });

  test('todo papel do mapa aponta para arquivo existente e nenhum arquivo fica de fora', () {
    for (final role in abyssTabArtFiles.keys) {
      final path = abyssTabArt(role)!;
      expect(File(path).existsSync(), isTrue, reason: role);
    }
    expect(abyssTabArtFiles.values.toSet(), _files.toSet());
    expect(abyssTabArt('resources'), isNull);
    expect(abyssTabArt('combat'), isNull);
  });

  group('no Abissal', () {
    testWidgets('as abas da ficha mostram a arte; selecionada 1.0, as outras 0.55', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpSheet(tester, 'abyss');
      for (final role in _sheetTabs) {
        final opacity = tester.widget<Image>(find.byKey(ValueKey('abyss-tab-art-$role'))).opacity?.value ?? 1.0;
        expect(opacity, role == 'general' ? 1.0 : abyssTabArtUnselectedOpacity, reason: role);
        final image = tester.widget<Image>(find.byKey(ValueKey('abyss-tab-art-$role')));
        expect(_assetOf(image), abyssTabArt(role));
        expect(image.width, closeTo(22 * abyssTabArtScale, .01));
        expect(image.fit, BoxFit.contain);
        expect(image.filterQuality, FilterQuality.medium);
      }
      // Trocar de aba troca o destaque.
      await tester.tap(find.text('Status').first);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect((tester.widget<Image>(find.byKey(const ValueKey('abyss-tab-art-attributesResources'))).opacity?.value ?? 1.0), 1.0);
      expect((tester.widget<Image>(find.byKey(const ValueKey('abyss-tab-art-general'))).opacity?.value ?? 1.0), abyssTabArtUnselectedOpacity);
      await _finish(tester);
    });

    testWidgets('a 8ª arte (actions) e papéis sem arte', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Column(children: [
        themedCharacterTabIcon('abyss', 'actions', size: 22, color: AbyssColors.goldLight),
        themedCharacterTabIcon('abyss', 'resources', size: 22),
        themedCharacterTabIcon('abyss', 'combat', size: 22),
        const ThemedSectionIcon('abyss', 'resources'),
        const ThemedSectionIcon('abyss', 'combat', size: 20),
      ])));
      expect(find.byType(Image), findsOneWidget);
      expect(_assetOf(tester.widget<Image>(find.byType(Image))), abyssTabArt('actions'));
      expect(find.byType(Icon), findsNWidgets(4));
    });

    testWidgets('títulos dos cards: arte de sections/ no tamanho padrão 40/36 (normal/compacto) no Em Cena, Status e listas', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpSheet(tester, 'abyss');
      Iterable<Image> titleArt() => tester.widgetList<Image>(find.byType(Image)).where((i) => (_assetOf(i) ?? '').startsWith(abyssSectionArtFolder));
      final emCena = titleArt().map(_assetOf).toSet();
      expect(emCena, containsAll([abyssSectionArt('attributes'), abyssSectionArt('inventory'), abyssSectionArt('abilities')]));
      for (final image in titleArt()) {
        expect(image.width, abyssArtIconSize(false), reason: 'título: tamanho padrão do Abissal');
      }
      Future<void> openTab(String label) async {
        await tester.tap(find.text(label).first);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      // 1.3.80: o título do topo das abas Status, Inventário e Habilidades é o
      // AbyssTabTitle (Cinzel com ornamento), sem a arte.
      await openTab('Status');
      expect(find.widgetWithText(AbyssTabTitle, 'Atributos'), findsOneWidget, reason: 'cabeçalho Status');
      await openTab('Inventário');
      expect(find.widgetWithText(AbyssTabTitle, 'Inventário'), findsOneWidget, reason: 'cabeçalho da lista');
      await openTab('Habilidades');
      expect(find.widgetWithText(AbyssTabTitle, 'Habilidades'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });

    testWidgets('se a arte falhar, volta para o Icon de hoje (errorBuilder)', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Column(children: [
        themedCharacterTabIcon('abyss', 'general', size: 22, color: AbyssColors.goldLight),
        const ThemedSectionIcon('abyss', 'inventory', size: 20),
      ])));
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(2));
      final context = tester.element(find.byType(Column));
      // 2.7.0: aba não selecionada → o ícone vem com a mesma opacidade da arte.
      final raw = images[0].errorBuilder!(context, Exception('falhou'), null);
      final tabFallback = (raw is Opacity ? raw.child : raw)! as Icon;
      expect(tabFallback.icon, themedIcon('abyss', 'general'));
      expect(tabFallback.size, 22);
      expect(tabFallback.color, AbyssColors.goldLight);
      final titleFallback = images[1].errorBuilder!(context, Exception('falhou'), null) as Icon;
      expect(titleFallback.icon, themedIcon('abyss', 'inventory'));
      expect(titleFallback.size, 20);
    });
  });

  group('barra de abas do Abissal (altura 72)', () {
    for (final compact in [false, true]) {
      for (final scale in [1.0, 1.15, 2.0]) {
        testWidgets('compacto $compact • texto $scale', (tester) async {
          tester.view.physicalSize = const Size(411, 1600);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          Future<List<String>> overflowsOf(String themeId) async {
            final errors = <String>[];
            final previous = FlutterError.onError;
            FlutterError.onError = (d) => errors.add(d.exceptionAsString().split('\n').first);
            try {
              await _pumpSheet(tester, themeId, compact: compact);
              if (themeId == 'abyss') {
                for (final cell in find.byType(AbyssTabCell).evaluate()) {
                  final size = (cell.renderObject! as RenderBox).size;
                  if (scale <= abyssTabArtMaxTextScale) expect(size.height, lessThanOrEqualTo(72), reason: 'cabe na barra');
                }
                final art = tester.widget<Image>(find.byKey(const ValueKey('abyss-tab-art-general')));
                expect(art.width, scale <= abyssTabArtMaxTextScale ? closeTo(22 * abyssTabArtScale, .01) : 22.0);
              }
              await _finish(tester);
            } finally {
              FlutterError.onError = previous;
            }
            return errors;
          }

          final abyss = await overflowsOf('abyss');
          if (scale <= abyssTabArtMaxTextScale) {
            expect(abyss, isEmpty, reason: 'sem overflow em 1.0 e 1.15');
          } else {
            // Em 2.0 o rótulo já não cabe na barra de 72 em todos os temas
            // (estouro que já existia); a arte não pode piorar isso.
            final classic = await overflowsOf('classic');
            expect(abyss.length, lessThanOrEqualTo(classic.length));
            for (final error in abyss.where((e) => e.contains('on the bottom'))) {
              final px = double.parse(RegExp(r'by ([\d.]+) pixels').firstMatch(error)!.group(1)!);
              expect(px, lessThanOrEqualTo(5.4 + .01), reason: 'igual ao estouro de hoje no Abissal (5,4 px)');
            }
          }
        });
      }
    }
  });
}
