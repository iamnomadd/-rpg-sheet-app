// 1.3.94 — a linha do cartão de recurso da aba Status (ícone, nome, −, valor,
// +) não estoura em 320 px com texto 1.15 e 2.0; "17 / 24" continua visível.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _pump(WidgetTester tester, {required double width, required double textScale, String resource = 'Vida'}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', attributes: ['Força'], resources: [resource]));
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: {'Força': 2}, resourceValues: {resource: 17}, resourceMaxValues: {resource: 24}));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await tester.pump(const Duration(milliseconds: 500));
  final tab = find.text('Status').first;
  await tester.ensureVisible(tab);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(tab);
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return state;
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final scale in [1.15, 2.0]) {
    for (final resource in ['Vida', 'Pontos de Determinação']) {
      testWidgets('320 px, texto $scale, "$resource": sem estouro e "17 / 24" visível; −/+ com 40 px ou mais', (tester) async {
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
        await _pump(tester, width: 320, textScale: scale, resource: resource);
        final value = find.byKey(ValueKey('resource-value-$resource'));
        expect(value, findsOneWidget);
        expect(tester.widget<Text>(value).data, '17 / 24');
        final rect = tester.getRect(value);
        expect(rect.width, greaterThan(0));
        expect(rect.right, lessThanOrEqualTo(320));
        for (final icon in [Icons.remove, Icons.add]) {
          final button = find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)).first;
          final size = tester.getSize(button);
          expect(size.width, greaterThanOrEqualTo(40));
          expect(size.height, greaterThanOrEqualTo(40));
          expect(tester.getRect(button).right, lessThanOrEqualTo(320));
        }
        await _finish(tester);
        FlutterError.onError = previous;
        expect(overflows.where((o) => o.contains('character_status_tab.dart')), isEmpty);
      });
    }
  }

  testWidgets('texto 1.0 em 360 px: o valor em tamanho normal (sem reduzir)', (tester) async {
    await _pump(tester, width: 360, textScale: 1.0);
    final value = find.byKey(const ValueKey('resource-value-Vida'));
    final box = find.ancestor(of: value, matching: find.byType(FittedBox)).first;
    // scaleDown sem reduzir: o FittedBox tem o tamanho do próprio texto.
    expect(tester.getSize(box), tester.getSize(value));
    await _finish(tester);
  });
}
