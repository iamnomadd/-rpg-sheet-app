// 2.18.1+241 — correção da 2.18.0: a fluidez nativa (flutter_shim.js e
// rpg_fluidez.js) saiu, e o app volta a desenhar no ritmo do navegador, como
// na 2.17.1. Os cards de recurso do Em Cena e da aba Status voltaram ao
// desenho da 2.17.1 (barra de 14 px com o ponto).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'theme_id': 'vampire'});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', attributes: ['Força'], resources: ['PV', 'Pacto']));
  state.characters.add(Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'sys',
    attributes: {'Força': 2},
    resourceValues: {'PV': 18, 'Pacto': 2},
    resourceMaxValues: {'PV': 30, 'Pacto': 3},
  ));
  return state;
}

Future<void> _pump(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _checkBars(WidgetTester tester, String where) {
  final bars = find.byType(AbyssResourceBar);
  expect(bars, findsWidgets, reason: where);
  for (final bar in bars.evaluate()) {
    final finder = find.byWidget(bar.widget);
    expect(tester.getSize(finder).height, 14, reason: where);
    expect(find.descendant(of: finder, matching: find.byKey(const ValueKey('resource-bar-dot'))), findsOneWidget, reason: where);
  }
}

void main() {
  group('sem a fluidez nativa', () {
    test('os arquivos não existem', () {
      for (final f in [
        'web/rpg_fluidez.js',
        'web/flutter_shim.js',
        'web/flutter_shim.LICENSE.txt',
        'lib/services/fluidez_service.dart',
        'lib/services/fluidez_stub.dart',
        'lib/services/fluidez_web.dart',
        'lib/screens/character/resource_card.dart',
        'web/_headers',
      ]) {
        expect(File(f).existsSync(), isFalse, reason: f);
      }
    });

    test('index.html, service worker e lib/ sem referência a rpg_fluidez, flutter_shim ou FluidezService', () {
      final pattern = RegExp(r'rpg_fluidez|flutter_shim|FluidezService|rpgFluidezStart|forceSingleThreadedSkwasm');
      final files = [
        File('web/index.html'),
        File('web/rpg_service_worker.js'),
        ...Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')),
      ];
      for (final f in files) {
        expect(pattern.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
      }
      expect(RegExp(r'_flutter\.loader\.load\(\);').hasMatch(File('web/index.html').readAsStringSync()), isTrue);
    });
  });

  group('cards de recurso no desenho da 2.17.1', () {
    testWidgets('Em Cena e Status: barra de 14 px com o ponto', (tester) async {
      tester.view.physicalSize = const Size(390, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state();
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme(state.themeId, false), home: const CharacterScreen(characterId: 'p1')),
      ));
      await _pump(tester);
      expect(find.text('Em Cena'), findsWidgets);
      _checkBars(tester, 'Em Cena');
      final tab = find.text('Status').first;
      await tester.ensureVisible(tab);
      await tester.tap(tab);
      await _pump(tester, 8);
      expect(find.byKey(const ValueKey('resource-value-PV')), findsOneWidget);
      _checkBars(tester, 'Status');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  test('versão 2.18.1+241 nos 4 arquivos', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: 2.18.1+241'));
    expect(File('lib/core/app_version.dart').readAsStringSync(), allOf(contains("appVersion = '2.18.1'"), contains('appBuildNumber = 241')));
    expect(File('web/version.json').readAsStringSync(), allOf(contains('"version": "2.18.1"'), contains('"build": 241'), contains('"fullVersion": "2.18.1+241"')));
    expect(File('web/rpg_service_worker.js').readAsStringSync(), contains("const VERSION='2.18.1+241';"));
  });
}
