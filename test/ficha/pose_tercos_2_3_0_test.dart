// 2.3.0 — pose por vida em terços no card de combate: o rótulo ("Estável",
// "Ferido", "Crítico", "Incapacitado", "Afetado") e o sprite seguem a mesma
// regra de characterPoseFor (bordas exatas 20/30 e 10/30).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpSheet(WidgetTester tester, {required int life, int lifeMax = 30, List<String> conditions = const []}) async {
  tester.view.physicalSize = const Size(800, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'theme_id': 'classic', 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', resources: ['Vida']));
  state.characters.add(Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'sys',
    resourceValues: {'Vida': life},
    resourceMaxValues: {'Vida': lifeMax},
    conditions: conditions,
  ));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('classic', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  // (vida, pose, rótulo) com máximo 30.
  const cases = [
    (30, 'normal', 'Estável'),
    (21, 'normal', 'Estável'),
    (20, 'agony', 'Ferido'),
    (11, 'agony', 'Ferido'),
    (10, 'critical', 'Crítico'),
    (1, 'critical', 'Crítico'),
    (0, 'incapacitated', 'Incapacitado'),
  ];
  for (final c in cases) {
    testWidgets('máximo 30, vida ${c.$1}: ${c.$2} / "${c.$3}"', (tester) async {
      await _pumpSheet(tester, life: c.$1);
      expect(find.byKey(ValueKey('${c.$2}-${c.$3}')), findsOneWidget);
      await _finish(tester);
    });
  }

  testWidgets('condição negativa com vida acima de 2/3: agony / "Afetado"', (tester) async {
    await _pumpSheet(tester, life: 25, conditions: const ['Envenenado']);
    expect(find.byKey(const ValueKey('agony-Afetado')), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('condição negativa com vida em 2/3: continua "Ferido"', (tester) async {
    await _pumpSheet(tester, life: 20, conditions: const ['Envenenado']);
    expect(find.byKey(const ValueKey('agony-Ferido')), findsOneWidget);
    await _finish(tester);
  });
}
