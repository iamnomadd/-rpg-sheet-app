// 1.3.100 — duração no cartão de ação rápida de habilidades e magias (depois
// do custo, separada por " • "), com o mesmo texto do painel de descrição.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Character _sheet() => Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'sys',
      resourceValues: {'Vida': 10, 'Êxtase': 5, 'Pacto': 5},
      resourceMaxValues: {'Vida': 10, 'Êxtase': 5, 'Pacto': 5},
      abilities: ['Golpe', 'Pacto sombrio', 'Bênção', 'Grito', 'Foco', 'Raio'],
      abilityDetails: {
        'Golpe': {'category': 'Habilidade', 'cost': 1, 'resource': 'Êxtase', 'durationType': 'instant'},
        'Pacto sombrio': {'category': 'Técnica', 'cost': 1, 'resource': 'Pacto', 'durationType': 'turns', 'turns': '3'},
        'Bênção': {'category': 'Habilidade', 'durationType': 'turns', 'turns': '1'},
        'Grito': {'category': 'Habilidade', 'durationType': 'instant'},
        'Foco': {'category': 'Habilidade', 'cost': 1, 'resource': 'Êxtase'},
        'Raio': {'category': 'Magia', 'damage': '2d6', 'cost': 2, 'resource': 'Pacto', 'durationType': 'turns', 'turns': '2'},
      },
      inventory: ['Espada', 'Poção'],
      inventoryDetails: {
        'Espada': {'category': 'Arma', 'damage': '1d8', 'durationType': 'instant'},
        'Poção': {'category': 'Consumível', 'quantity': 2, 'durationType': 'turns', 'turns': '3'},
      },
    );

Future<void> _pump(WidgetTester tester, {double width = 800, double height = 5000, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', resources: ['Vida', 'Êxtase', 'Pacto']));
  state.characters.add(_sheet());
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Finder get _quickActions => find.byKey(const ValueKey('general-item-quickActions'));

/// 2.0.4: os dados viraram linhas do card de status (rótulo + valor); esta
/// leitura monta o mesmo texto de antes ("Dano X • Custo N recurso • ...").
String _data(WidgetTester tester, Finder panel) {
  final rows = find.descendant(of: panel, matching: find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('item-details-row-')));
  return [
    for (final row in rows.evaluate())
      () {
        final texts = tester.widgetList<Text>(find.descendant(of: find.byWidget(row.widget), matching: find.byType(Text))).map((t) => t.data!).toList();
        final (label, value) = (texts.first, texts.last);
        if (label == 'Duração') return value == 'Instantânea' ? value : 'Duração: $value';
        return '$label $value';
      }(),
  ].join(' • ');
}

/// Cartão de ação rápida de [name].
Finder _card(String name) => find.ancestor(of: find.descendant(of: _quickActions, matching: find.text(name)), matching: find.byType(Card)).first;

/// Textos do cartão (nome e linha de baixo), sem os dos botões.
List<String> _cardTexts(WidgetTester tester, String name) => [
      for (final text in tester.widgetList<Text>(find.descendant(of: _card(name), matching: find.byType(Text))))
        if (text.data != null && !const ['Usar', 'Lançar', 'Atacar'].contains(text.data)) text.data!,
    ];

void main() {
  testWidgets('cartões de habilidade e magia: custo • duração; sem duração, só o custo', (tester) async {
    await _pump(tester);
    for (final (name, line) in [
      ('Golpe', '1 Êxtase • Instantânea'),
      ('Pacto sombrio', '1 Pacto • 3 turnos'),
      ('Bênção', '1 turno'),
      ('Grito', 'Instantânea'),
      ('Foco', '1 Êxtase'),
      ('Raio', 'Dano 2d6 • 2 Pacto • 2 turnos'),
    ]) {
      expect(_cardTexts(tester, name), [name, line], reason: name);
    }
    await _finish(tester);
  });

  testWidgets('arma e consumível não mostram duração (mesmo com durationType nos detalhes)', (tester) async {
    await _pump(tester);
    expect(_cardTexts(tester, 'Espada'), ['Espada', 'Dano 1d8']);
    expect(_cardTexts(tester, 'Poção'), ['Poção', 'Qtd. 2']);
    for (final name in ['Espada', 'Poção']) {
      for (final text in _cardTexts(tester, name)) {
        expect(text.contains('Instantânea') || text.contains('turno'), isFalse, reason: name);
      }
    }
    await _finish(tester);
  });

  testWidgets('o painel de descrição continua com a mesma duração', (tester) async {
    await _pump(tester);
    for (final (name, data) in [
      ('Golpe', 'Custo 1 Êxtase • Instantânea'),
      ('Pacto sombrio', 'Custo 1 Pacto • Duração: 3 turnos'),
      ('Bênção', 'Duração: 1 turno'),
      ('Raio', 'Dano 2d6 • Custo 2 Pacto • Duração: 2 turnos'),
    ]) {
      await tester.tap(find.descendant(of: _quickActions, matching: find.text(name)));
      await _settle(tester);
      final panel = find.byKey(const ValueKey('item-details'));
      expect(_data(tester, panel), data, reason: name);
      await tester.tap(find.descendant(of: panel, matching: find.widgetWithText(OutlinedButton, 'Fechar')));
      await _settle(tester);
    }
    // "Foco" (sem durationType): o painel mostra só o custo.
    await tester.tap(find.descendant(of: _quickActions, matching: find.text('Foco')));
    await _settle(tester);
    expect(_data(tester, find.byKey(const ValueKey('item-details'))), 'Custo 1 Êxtase');
    await _finish(tester);
  });

  testWidgets('320 px com texto 2.0: sem estouro (a linha de baixo quebra)', (tester) async {
    final overflows = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.toString().contains('overflowed')) {
        overflows.add(details.toString());
      } else {
        previous?.call(details);
      }
    };
    addTearDown(() => FlutterError.onError = previous);
    await _pump(tester, width: 320, height: 14000, textScale: 2.0);
    final line = find.descendant(of: _card('Pacto sombrio'), matching: find.text('1 Pacto • 3 turnos'));
    expect(line, findsOneWidget);
    expect(tester.getRect(line).right, lessThanOrEqualTo(320));
    await _finish(tester);
    FlutterError.onError = previous;
    expect(overflows, isEmpty);
  });
}
