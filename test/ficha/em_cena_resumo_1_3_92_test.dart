// 1.3.92 — título "Resumo" no topo do Em Cena, com o Personalizar na mesma
// linha.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, {double width = 800, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'dnd5e'));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// O botão Personalizar da linha do título "Resumo" (o card de Ações também
/// tem um Personalizar).
Finder _titleButton() => find.descendant(
      of: find.ancestor(of: find.widgetWithText(AbyssTabTitle, 'Resumo'), matching: find.byType(Row)).first,
      matching: find.widgetWithIcon(IconButton, Icons.tune),
    );

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('título "Resumo" e o botão Personalizar na mesma linha, à direita', (tester) async {
    await _pump(tester);
    final scroll = find.byKey(const ValueKey('em-cena-scroll'));
    final title = find.descendant(of: scroll, matching: find.widgetWithText(AbyssTabTitle, 'Resumo'));
    expect(title, findsOneWidget);
    final button = _titleButton();
    expect(button, findsOneWidget);
    expect(tester.widget<IconButton>(button).tooltip, 'Personalizar');
    // Mesma linha: o botão fica na altura do título, à direita dele.
    final row = find.ancestor(of: title, matching: find.byType(Row)).first;
    expect(find.descendant(of: row, matching: button), findsOneWidget);
    expect(tester.getCenter(button).dx, greaterThan(tester.getRect(title).right));
    // Sem linha vazia a mais: o primeiro card vem logo depois do título.
    final firstCard = find.descendant(of: scroll, matching: find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key! as ValueKey).value}'.startsWith('general-item-'))).first;
    expect(tester.getRect(firstCard).top - tester.getRect(row).bottom, lessThan(16));
    await _finish(tester);
  });

  testWidgets('o botão abre o Personalizar de sempre', (tester) async {
    await _pump(tester);
    await tester.tap(_titleButton());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Arraste os cards e escolha quais aparecem.'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('sem estouro em 320 px com texto 2.0; o botão não some', (tester) async {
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
    await _pump(tester, width: 320, textScale: 2.0);
    final button = _titleButton();
    expect(button, findsOneWidget);
    expect(tester.getRect(button).right, lessThanOrEqualTo(320));
    expect(find.widgetWithText(AbyssTabTitle, 'Resumo'), findsOneWidget);
    await _finish(tester);
    FlutterError.onError = previous;
    // Só a linha do título: a aba Em Cena tem estouros antigos em outros cards.
    expect(overflows.where((o) => o.contains('character_em_cena.dart:5') && o.contains('Row')), isEmpty);
  });
}
