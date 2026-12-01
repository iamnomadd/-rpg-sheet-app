// 1.3.91 — distribuição dos cartões de atributo (1 centralizado, triângulo,
// quadrado, face 5 do dado, sobra centralizada) e ajustes do medalhão.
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

const _names = ['Força', 'Destreza', 'Constituição', 'Inteligência', 'Sabedoria', 'Carisma', 'Sorte'];

Future<List<String>> _pump(WidgetTester tester, int count, {bool dice = false, Map<String, int>? values, double width = 800, double textScale = 1.0}) async {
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
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: values ?? {for (final n in names) n: 2}));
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
  return names;
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Finder _card(String name) => find.byKey(ValueKey('attribute-card-$name'));

void main() {
  test('linhas por quantidade', () {
    expect(attributeLayoutRows(0), isEmpty);
    expect(attributeLayoutRows(1), [1]);
    expect(attributeLayoutRows(2), [2]);
    expect(attributeLayoutRows(3), [2, 1]);
    expect(attributeLayoutRows(4), [2, 2]);
    expect(attributeLayoutRows(5), [2, 1, 2]);
    expect(attributeLayoutRows(6), [2, 2, 2]);
    expect(attributeLayoutRows(7), [2, 2, 2, 1]);
  });

  /// Centros dos cartões, na ordem dos atributos.
  List<Offset> centers(WidgetTester tester, List<String> names) => [for (final n in names) tester.getCenter(_card(n))];

  void expectSameSize(WidgetTester tester, List<String> names) {
    final sizes = {for (final n in names) tester.getSize(_card(n))};
    expect(sizes, hasLength(1), reason: 'todos com o mesmo tamanho');
  }

  testWidgets('1 atributo: um cartão centralizado, na largura de meia linha', (tester) async {
    final names = await _pump(tester, 1);
    final rect = tester.getRect(_card(names.single));
    final list = tester.getRect(find.ancestor(of: _card(names.single), matching: find.byType(Column)).first);
    expect(rect.center.dx, closeTo(list.center.dx, .5));
    expect(rect.width, closeTo((list.width - 8) / 2, .5));
    await _finish(tester);
  });

  testWidgets('3: triângulo (2 em cima, 1 centralizado embaixo)', (tester) async {
    final names = await _pump(tester, 3);
    final c = centers(tester, names);
    expect(c[0].dy, c[1].dy);
    expect(c[2].dy, greaterThan(c[0].dy));
    expect(c[2].dx, closeTo((c[0].dx + c[1].dx) / 2, .5));
    expectSameSize(tester, names);
    await _finish(tester);
  });

  testWidgets('4: quadrado 2 × 2', (tester) async {
    final names = await _pump(tester, 4);
    final c = centers(tester, names);
    expect(c[0].dy, c[1].dy);
    expect(c[2].dy, c[3].dy);
    expect(c[0].dx, c[2].dx);
    expect(c[1].dx, c[3].dx);
    expectSameSize(tester, names);
    await _finish(tester);
  });

  testWidgets('5: 2 em cima, 1 centralizado no meio e 2 embaixo (face 5 do dado)', (tester) async {
    final names = await _pump(tester, 5);
    final c = centers(tester, names);
    expect(c[0].dy, c[1].dy);
    expect(c[2].dy, greaterThan(c[0].dy));
    expect(c[3].dy, greaterThan(c[2].dy));
    expect(c[3].dy, c[4].dy);
    expect(c[2].dx, closeTo((c[0].dx + c[1].dx) / 2, .5));
    expect(c[3].dx, c[0].dx);
    expect(c[4].dx, c[1].dx);
    // Espaçamento igual entre as linhas.
    expect(c[2].dy - c[0].dy, closeTo(c[3].dy - c[2].dy, .5));
    expectSameSize(tester, names);
    await _finish(tester);
  });

  testWidgets('6: 2 por linha; 7: o último centralizado', (tester) async {
    var names = await _pump(tester, 6);
    var c = centers(tester, names);
    for (var i = 0; i < 6; i += 2) {
      expect(c[i].dy, c[i + 1].dy);
    }
    expectSameSize(tester, names);
    await _finish(tester);
    names = await _pump(tester, 7);
    c = centers(tester, names);
    expect(c[6].dy, greaterThan(c[4].dy));
    expect(c[6].dx, closeTo((c[4].dx + c[5].dx) / 2, .5));
    expectSameSize(tester, names);
    await _finish(tester);
  });

  testWidgets('ordem de leitura e toque: a ordem dos atributos do sistema', (tester) async {
    final names = await _pump(tester, 5);
    final c = centers(tester, names);
    // Ordem visual: por linha, da esquerda para a direita.
    for (var i = 1; i < names.length; i++) {
      final before = c[i - 1], after = c[i];
      expect(after.dy > before.dy || (after.dy == before.dy && after.dx > before.dx), isTrue, reason: names[i]);
    }
    await tester.tap(_card(names[2]));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Editar ${names[2]}'), findsOneWidget);
    await _finish(tester);
  });

  // 1.3.92: a regra do 0 fica no selo ("2d12 ▼"), sem a linha da dica.
  testWidgets('modo dados: todos os medalhões com o mesmo diâmetro, com e sem 0 pontos; selo na largura do conteúdo', (tester) async {
    final names = await _pump(tester, 4, dice: true, values: {'Força': 0, 'Destreza': 2, 'Constituição': 0, 'Inteligência': 4});
    expect(find.text('2d12 ▼'), findsNWidgets(2));
    final diameters = {
      for (final n in names) tester.getSize(find.descendant(of: _card(n), matching: find.byKey(const ValueKey('attribute-medallion')))).width,
    };
    expect(diameters, hasLength(1), reason: 'mesmo diâmetro em todos');
    for (final (name, text) in [('Força', '2d12 ▼'), ('Destreza', '2d12')]) {
      final card = tester.getSize(_card(name)).width;
      final badge = find.descendant(of: _card(name), matching: find.byKey(const ValueKey('attribute-value-badge')));
      expect(find.descendant(of: badge, matching: find.text(text)), findsOneWidget);
      final width = tester.getSize(badge).width;
      expect(width, greaterThanOrEqualTo(44));
      expect(width, lessThan(card * .6), reason: 'bem menor que o cartão');
      // Centralizado na base do medalhão.
      final medallion = find.descendant(of: _card(name), matching: find.byKey(const ValueKey('attribute-medallion')));
      expect(tester.getCenter(badge).dx, closeTo(tester.getCenter(medallion).dx, .5));
    }
    await _finish(tester);
  });

  for (final scale in [1.15, 2.0]) {
    for (final count in [1, 3, 5, 7]) {
      testWidgets('sem estouro em 320 px com texto $scale ($count atributos, modo dados)', (tester) async {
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
        await _pump(tester, count, dice: true, values: {for (final n in _names) n: n == 'Força' ? 0 : 4}, width: 320, textScale: scale);
        await _finish(tester);
        FlutterError.onError = previous;
        // A aba Em Cena (montada atrás) tem estouros antigos em 320 px com
        // texto grande; aqui valem o medalhão e a aba Status.
        expect(overflows.where((o) => o.contains('attribute_dice.dart') || o.contains('character_status_tab.dart')), isEmpty);
      });
    }
  }
}
