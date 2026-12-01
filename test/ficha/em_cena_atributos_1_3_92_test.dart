// 1.3.92 — atributos do Em Cena em medalhões compactos lado a lado.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/widgets/attribute_dice.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _names = ['Força', 'Destreza', 'Constituição', 'Inteligência', 'Sabedoria', 'Carisma', 'Sorte', 'Malícia', 'Têmpera', 'Engenho'];

Future<List<String>> _pump(WidgetTester tester, int count, {bool dice = false, double width = 800, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  final names = _names.take(count).toList();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', attributes: names, attributeMode: dice ? 'dice' : 'value'));
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: {for (final n in names) n: 2}));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.ensureVisible(find.byKey(const ValueKey('general-attributes')));
  await tester.pump();
  return names;
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Finder _item(String name) => find.byKey(ValueKey('em-cena-attribute-$name'));

/// Quantos itens há em cada linha (pela altura do centro).
List<int> _rows(WidgetTester tester, List<String> names) {
  final ys = <double, int>{};
  for (final n in names) {
    final y = tester.getCenter(_item(n)).dy.roundToDouble();
    ys[y] = (ys[y] ?? 0) + 1;
  }
  return (ys.keys.toList()..sort()).map((y) => ys[y]!).toList();
}

void main() {
  test('linhas do Em Cena', () {
    expect(attributeEmCenaRows(3), [3]);
    expect(attributeEmCenaRows(5), [5]);
    expect(attributeEmCenaRows(6), [3, 3]);
    expect(attributeEmCenaRows(7), [4, 3]);
    expect(attributeEmCenaRows(8), [4, 4]);
    expect(attributeEmCenaRows(10), [5, 5]);
    expect(attributeEmCenaRows(11), [4, 4, 3]);
    expect(attributeEmCenaRows(6, 2), [2, 2, 2], reason: 'sem espaço: no máximo 2 por linha');
  });

  testWidgets('medalhões no lugar dos chips; o cartão "Atributos" continua com o título', (tester) async {
    final names = await _pump(tester, 3);
    final card = find.byKey(const ValueKey('general-attributes'));
    expect(find.descendant(of: card, matching: find.byType(Chip)), findsNothing);
    expect(find.descendant(of: card, matching: find.text('Atributos')), findsOneWidget);
    for (final n in names) {
      final medallion = find.descendant(of: _item(n), matching: find.byKey(const ValueKey('attribute-medallion')));
      expect(medallion, findsOneWidget, reason: n);
      expect(tester.getSize(medallion).width, inInclusiveRange(44, 60));
      expect(tester.getSize(find.descendant(of: _item(n), matching: find.byKey(ValueKey('attribute-art-$n')))).width, closeTo(tester.getSize(medallion).width * .85, .01));
      expect(find.descendant(of: _item(n), matching: find.text('2')), findsOneWidget, reason: 'selo com o valor');
      expect(find.descendant(of: _item(n), matching: find.text(n)), findsOneWidget);
    }
    await _finish(tester);
  });

  for (final (count, expected) in [(3, [3]), (5, [5]), (6, [3, 3]), (7, [4, 3])]) {
    testWidgets('$count atributos → linhas $expected, cada linha centralizada', (tester) async {
      final names = await _pump(tester, count);
      expect(_rows(tester, names), expected);
      final card = tester.getRect(find.byKey(const ValueKey('general-attributes')));
      // Cada linha centralizada no cartão.
      var i = 0;
      for (final perRow in expected) {
        final first = tester.getRect(_item(names[i]));
        final last = tester.getRect(_item(names[i + perRow - 1]));
        expect((first.left + last.right) / 2, closeTo(card.center.dx, 1), reason: 'linha de $perRow');
        i += perRow;
      }
      await _finish(tester);
    });
  }

  for (final dice in [false, true]) {
    testWidgets('tocar no medalhão abre a edição (${dice ? 'seletor de pontos' : 'campo de valor'})', (tester) async {
      await _pump(tester, 3, dice: dice);
      await tester.tap(_item('Destreza'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Editar Destreza'), findsOneWidget);
      if (dice) {
        expect(find.byKey(const ValueKey('attribute-points-plus')), findsOneWidget);
        expect(find.text('Rola 2d12 e fica com o maior'), findsOneWidget);
      } else {
        expect(find.widgetWithText(TextField, 'Valor'), findsOneWidget);
      }
      await _finish(tester);
    });
  }

  for (final count in [5, 7, 10]) {
    testWidgets('sem estouro em 320 px com texto 2.0 ($count atributos)', (tester) async {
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
      final names = await _pump(tester, count, dice: true, width: 320, textScale: 2.0);
      for (final n in names) {
        final rect = tester.getRect(_item(n));
        expect(rect.left, greaterThanOrEqualTo(0), reason: n);
        expect(rect.right, lessThanOrEqualTo(320), reason: n);
        expect(tester.getSize(find.descendant(of: _item(n), matching: find.byKey(const ValueKey('attribute-medallion')))).width, greaterThanOrEqualTo(44));
      }
      await _finish(tester);
      FlutterError.onError = previous;
      expect(overflows.where((o) => o.contains('attribute_dice.dart')), isEmpty);
    });
  }
}
