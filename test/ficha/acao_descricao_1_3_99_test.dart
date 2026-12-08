// 1.3.99 — tocar num cartão de ação rápida (ou num item/habilidade fixado do
// Em Cena) abre um painel só de leitura com arte, nome, categoria, dados e a
// descrição. Os botões do cartão continuam fazendo a ação, sem abrir o painel.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fireDescription = 'Uma esfera de fogo explode no alvo.\nAtinge quem estiver a 6 m.';

Character _sheet({String fireDescription = _fireDescription}) => Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'sys',
      resourceValues: {'Vida': 10, 'Energia': 8},
      resourceMaxValues: {'Vida': 10, 'Energia': 12},
      inventory: ['Espada longa', 'Pistola', 'Poção de cura'],
      inventoryDescriptions: {'Espada longa': 'Lâmina de aço.\nForjada em Bravia.', 'Pistola': 'Pistola de pederneira.', 'Poção de cura': ''},
      inventoryDetails: {
        'Espada longa': {'category': 'Arma', 'damage': '1d8', 'showInScene': true},
        'Pistola': {'category': 'Arma', 'damage': '2d6', 'usesAmmo': true, 'ammo': 2, 'ammoMax': 3},
        'Poção de cura': {'category': 'Consumível', 'quantity': 2, 'effectResource': 'Vida', 'effectValue': 2},
      },
      abilities: ['Bola de Fogo', 'Fúria'],
      abilityDescriptions: {'Bola de Fogo': fireDescription, 'Fúria': 'Entra em fúria.'},
      abilityDetails: {
        'Bola de Fogo': {'category': 'Magia', 'damage': '8d6', 'cost': 3, 'resource': 'Energia', 'durationType': 'instant', 'showInScene': true},
        'Fúria': {'category': 'Habilidade', 'durationType': 'turns', 'turns': '3'},
      },
    );

late AppState _state;

Future<Character> _pump(WidgetTester tester, {Character? c, double width = 800, double height = 5000, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', resources: ['Vida', 'Energia']));
  final character = c ?? _sheet();
  _state.characters.add(character);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await _settle(tester);
  return character;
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
Finder get _sheetPanel => find.byKey(const ValueKey('item-details'));

String _text(WidgetTester tester, String key) => tester.widget<Text>(find.descendant(of: _sheetPanel, matching: find.byKey(ValueKey(key)))).data!;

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

Future<void> _close(WidgetTester tester) async {
  final close = find.descendant(of: _sheetPanel, matching: find.widgetWithText(OutlinedButton, 'Fechar'));
  expect(close, findsOneWidget);
  await tester.tap(close);
  await _settle(tester);
  expect(_sheetPanel, findsNothing);
}

void main() {
  for (final (name, category, data, description) in [
    ('Espada longa', 'Arma', 'Dano 1d8', 'Lâmina de aço.\nForjada em Bravia.'),
    ('Pistola', 'Arma', 'Dano 2d6 • Munição 2/3', 'Pistola de pederneira.'),
    ('Bola de Fogo', 'Magia', 'Dano 8d6 • Custo 3 Energia • Instantânea', _fireDescription),
    ('Fúria', 'Habilidade', 'Duração: 3 turnos', 'Entra em fúria.'),
    ('Poção de cura', 'Consumível', 'Qtd. 2', 'Sem descrição.'),
  ]) {
    testWidgets('ação rápida "$name": painel com nome, categoria, dados e descrição; só "Fechar"; nada muda', (tester) async {
      final c = await _pump(tester);
      final before = jsonEncode(c.toJson());
      final prefs = await SharedPreferences.getInstance();
      final savedBefore = prefs.getString('characters');
      final card = find.descendant(of: _quickActions, matching: find.text(name));
      await tester.tap(card);
      await _settle(tester);
      expect(_sheetPanel, findsOneWidget);
      expect(_text(tester, 'item-details-name'), name);
      expect(_text(tester, 'item-details-category'), category);
      expect(_data(tester, _sheetPanel), data);
      expect(_text(tester, 'item-details-description'), description, reason: 'quebras de linha mantidas');
      // Só leitura: nenhum botão além de "Fechar".
      expect(find.descendant(of: _sheetPanel, matching: find.byWidgetPredicate((w) => w is ButtonStyleButton || w is IconButton)), findsOneWidget);
      await _close(tester);
      expect(jsonEncode(c.toJson()), before, reason: 'abrir e fechar não altera a ficha');
      expect(prefs.getString('characters'), savedBefore, reason: 'nem salva');
      await _finish(tester);
    });
  }

  testWidgets('Semantics do cartão: "<nome>. Toque para ver a descrição"', (tester) async {
    await _pump(tester);
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp(r'^Bola de Fogo\. Toque para ver a descrição')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp(r'^Espada longa\. Toque para ver a descrição')), findsWidgets);
    handle.dispose();
    await _finish(tester);
  });

  testWidgets('Atacar, Lançar, Usar e Recarregar fazem a ação e NÃO abrem o painel', (tester) async {
    final c = await _pump(tester);
    Future<void> press(Finder finder) async {
      await tester.tap(finder);
      await _settle(tester);
      expect(_sheetPanel, findsNothing);
    }

    // Lançar: gasta 3 de Energia.
    final fireCard = find.ancestor(of: find.descendant(of: _quickActions, matching: find.text('Bola de Fogo')), matching: find.byType(Card)).first;
    await press(find.descendant(of: fireCard, matching: find.text('Lançar')));
    expect(c.resourceValues['Energia'], 5);
    // Atacar com a pistola: gasta 1 de munição; Recarregar: volta ao máximo.
    final pistolCard = find.ancestor(of: find.descendant(of: _quickActions, matching: find.text('Pistola')), matching: find.byType(Card)).first;
    await press(find.descendant(of: pistolCard, matching: find.text('Atacar')));
    expect(c.inventoryDetails['Pistola']!['ammo'], 1);
    await press(find.descendant(of: pistolCard, matching: find.byTooltip('Recarregar')));
    expect(c.inventoryDetails['Pistola']!['ammo'], 3);
    // Usar a poção: a quantidade cai.
    final potionCard = find.ancestor(of: find.descendant(of: _quickActions, matching: find.text('Poção de cura')), matching: find.byType(Card)).first;
    await press(find.descendant(of: potionCard, matching: find.text('Usar')));
    expect(c.inventoryDetails['Poção de cura']!['quantity'], 1);
    await _finish(tester);
  });

  testWidgets('itens e habilidades fixados do Em Cena abrem o mesmo painel', (tester) async {
    final c = await _pump(tester);
    final before = jsonEncode(c.toJson());
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('general-inventory')), matching: find.text('Espada longa')));
    await _settle(tester);
    expect(_text(tester, 'item-details-name'), 'Espada longa');
    expect(_text(tester, 'item-details-description'), 'Lâmina de aço.\nForjada em Bravia.');
    await _close(tester);
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('general-abilities')), matching: find.text('Bola de Fogo')));
    await _settle(tester);
    expect(_text(tester, 'item-details-category'), 'Magia');
    expect(_data(tester, _sheetPanel), 'Dano 8d6 • Custo 3 Energia • Instantânea');
    await _close(tester);
    expect(jsonEncode(c.toJson()), before);
    await _finish(tester);
  });

  testWidgets('320 px com texto 2.0 e descrição longa: sem estouro; o painel rola', (tester) async {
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
    final long = List.generate(40, (i) => 'Linha $i da descrição muito longa da magia.').join('\n');
    // A ficha toda na tela para tocar no cartão; depois, a tela de um celular.
    await _pump(tester, c: _sheet(fireDescription: long), width: 320, height: 12000, textScale: 2.0);
    await tester.tap(find.descendant(of: _quickActions, matching: find.text('Bola de Fogo')));
    await _settle(tester);
    tester.view.physicalSize = const Size(320, 900);
    await _settle(tester);
    expect(_sheetPanel, findsOneWidget);
    expect(find.descendant(of: _sheetPanel, matching: find.byType(Scrollable)), findsWidgets);
    expect(tester.getRect(_sheetPanel).height, lessThanOrEqualTo(900));
    final close = find.descendant(of: _sheetPanel, matching: find.widgetWithText(OutlinedButton, 'Fechar'));
    await tester.dragUntilVisible(close, _sheetPanel, const Offset(0, -600), maxIteration: 200);
    await _settle(tester);
    expect(close.hitTestable(), findsOneWidget, reason: 'rola até o "Fechar"');
    await _finish(tester);
    FlutterError.onError = previous;
    expect(overflows, isEmpty);
  });
}
