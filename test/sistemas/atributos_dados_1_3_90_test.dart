// 1.3.90 — modo de atributos por dados (pega o maior), configurável no
// sistema. O app não rola: só mostra o que rolar.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/systems/system_editor_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/widgets/attribute_dice.dart';
import 'package:shared_preferences/shared_preferences.dart';

RpgSystem _dice({int die = 12, int maxPoints = 4, int total = 0}) => RpgSystem(
      id: 'sys',
      name: 'Sistema',
      attributes: ['Força', 'Destreza'],
      attributeMode: 'dice',
      attributeDie: die,
      attributeMaxPoints: maxPoints,
      attributePointsTotal: total,
    );

void main() {
  group('modelo e JSON', () {
    test('sistema antigo (sem os campos) = modo valor; padrões não são gravados', () {
      final old = RpgSystem.fromJson({'id': 'x', 'name': 'Antigo', 'attributes': ['Força']});
      expect(old.attributeMode, 'value');
      expect(old.attributeDiceMode, isFalse);
      expect([old.attributeDie, old.attributeMaxPoints, old.attributeFailMax, old.attributePartialMax, old.attributePointsTotal], [12, 4, 5, 9, 0]);
      final json = old.toJson();
      for (final key in ['attributeMode', 'attributeDie', 'attributeMaxPoints', 'attributeFailMax', 'attributePartialMax', 'attributePointsTotal']) {
        expect(json.containsKey(key), isFalse, reason: key);
      }
      // Modo dados com o resto no padrão: só a chave do modo.
      final onlyMode = RpgSystem(id: 'y', name: 'Y', attributeMode: 'dice').toJson();
      expect(onlyMode['attributeMode'], 'dice');
      expect(onlyMode.containsKey('attributeDie'), isFalse);
    });

    test('ida e volta dos campos novos', () {
      final system = RpgSystem(id: 'x', name: 'X', attributeMode: 'dice', attributeDie: 20, attributeMaxPoints: 6, attributeFailMax: 7, attributePartialMax: 14, attributePointsTotal: 12);
      final again = RpgSystem.fromJson(jsonDecode(jsonEncode(system.toJson())) as Map<String, dynamic>);
      expect([again.attributeMode, again.attributeDie, again.attributeMaxPoints, again.attributeFailMax, again.attributePartialMax, again.attributePointsTotal], ['dice', 20, 6, 7, 14, 12]);
      final copy = system.copyWith(id: 'z');
      expect([copy.attributeMode, copy.attributeDie, copy.attributeMaxPoints, copy.attributeFailMax, copy.attributePartialMax, copy.attributePointsTotal], ['dice', 20, 6, 7, 14, 12]);
    });

    test('padrões das faixas por dado e validação (inválido volta ao padrão)', () {
      const defaults = {6: (2, 4), 8: (3, 6), 10: (4, 7), 12: (5, 9), 20: (8, 15)};
      for (final entry in defaults.entries) {
        final system = RpgSystem(id: 'x', name: 'X', attributeMode: 'dice', attributeDie: entry.key);
        expect((system.attributeFailMax, system.attributePartialMax), entry.value, reason: 'd${entry.key}');
      }
      RpgSystem with12(int? fail, int? partial) => RpgSystem(id: 'x', name: 'X', attributeDie: 12, attributeFailMax: fail, attributePartialMax: partial);
      expect((with12(3, 8).attributeFailMax, with12(3, 8).attributePartialMax), (3, 8));
      expect((with12(1, 10).attributeFailMax, with12(1, 10).attributePartialMax), (1, 10), reason: 'problema ≤ face − 2');
      for (final (fail, partial) in [(0, 5), (6, 6), (7, 5), (5, 11), (5, 12)]) {
        expect((with12(fail, partial).attributeFailMax, with12(fail, partial).attributePartialMax), (5, 9), reason: '$fail/$partial');
      }
      expect(RpgSystem(id: 'x', name: 'X', attributeDie: 7).attributeDie, 12);
      expect(RpgSystem(id: 'x', name: 'X', attributeMaxPoints: 0).attributeMaxPoints, 4);
      expect(RpgSystem(id: 'x', name: 'X', attributeMaxPoints: 11).attributeMaxPoints, 4);
      expect(RpgSystem(id: 'x', name: 'X', attributePointsTotal: -2).attributePointsTotal, 0);
      expect(RpgSystem(id: 'x', name: 'X', attributeMode: 'outro').attributeMode, 'value');
    });

    test('selo, dica de 0 pontos, prévia e texto de rolagem', () {
      final system = _dice();
      expect(attributeBadgeText(system, 3), '3d12');
      expect(attributeBadgeText(system, 0), '0');
      expect(attributeZeroHint(system, 0), '2d12 • menor');
      expect(attributeZeroHint(system, 2), isNull);
      // Ficha antiga com 10: mostra o máximo (4).
      expect(attributeBadgeText(system, 10), '4d12');
      expect(attributeBadgeText(RpgSystem(id: 'v', name: 'V'), 10), '10');
      expect(attributeRangesPreview(system), 'Falha 1–5 • Com problema 6–9 • Sucesso 10–11 • Crítico 12');
      expect(attributeRangesPreview(_dice(die: 6)), 'Falha 1–2 • Com problema 3–4 • Sucesso 5 • Crítico 6');
      expect(attributeRollText(system, 3), 'Rola 3d12 e fica com o maior');
      expect(attributeRollText(system, 0), 'Rola 2d12 e fica com o menor');
    });
  });

  group('na ficha', () {
    Future<(AppState, Character)> pumpSheet(WidgetTester tester, RpgSystem system, Map<String, int> attributes) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
      final state = AppState();
      await state.load();
      state.systems.insert(0, system);
      final c = Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: attributes);
      state.characters.add(c);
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
      return (state, c);
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> finish(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }

    Finder badgeOf(String name) => find.descendant(
          of: find.ancestor(of: find.byKey(ValueKey('attribute-art-$name')), matching: find.byType(Card)).first,
          matching: find.byKey(const ValueKey('attribute-value-badge')),
        );

    testWidgets('selo "3d12"; com 0, "0" e "2d12 • menor"; ficha antiga com 10 mostra o máximo sem mudar o salvo', (tester) async {
      final (_, c) = await pumpSheet(tester, _dice(), {'Força': 3, 'Destreza': 0});
      expect(find.descendant(of: badgeOf('Força'), matching: find.text('3d12')), findsOneWidget);
      expect(find.descendant(of: badgeOf('Destreza'), matching: find.text('0')), findsOneWidget);
      expect(find.text('2d12 • menor'), findsOneWidget);
      await finish(tester);
      final (_, old) = await pumpSheet(tester, _dice(), {'Força': 10, 'Destreza': 1});
      expect(find.descendant(of: badgeOf('Força'), matching: find.text('4d12')), findsOneWidget);
      expect(old.attributes['Força'], 10, reason: 'o valor salvo não muda sozinho');
      expect(c.attributes['Força'], 3);
      await finish(tester);
    });

    testWidgets('seletor de 0 ao máximo com "Rola …"; salvar grava os pontos', (tester) async {
      final (_, c) = await pumpSheet(tester, _dice(), {'Força': 3, 'Destreza': 0});
      await tester.tap(badgeOf('Força'));
      await settle(tester);
      expect(find.text('Editar Força'), findsOneWidget);
      expect(find.byType(TextField), findsNothing, reason: 'no modo dados não há campo de texto');
      expect(find.text('Rola 3d12 e fica com o maior'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('attribute-points-plus')));
      await tester.pump();
      expect(find.text('Rola 4d12 e fica com o maior'), findsOneWidget);
      expect(tester.widget<IconButton>(find.byKey(const ValueKey('attribute-points-plus'))).onPressed, isNull, reason: 'máximo 4');
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(const ValueKey('attribute-points-minus')));
        await tester.pump();
      }
      expect(find.text('Rola 2d12 e fica com o menor'), findsOneWidget);
      expect(tester.widget<IconButton>(find.byKey(const ValueKey('attribute-points-minus'))).onPressed, isNull, reason: 'mínimo 0');
      await tester.tap(find.byKey(const ValueKey('attribute-points-plus')));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      await settle(tester);
      expect(c.attributes['Força'], 1);
      await finish(tester);
    });

    testWidgets('total de pontos: "Pontos: X de Y" e o + bloqueia no total', (tester) async {
      final (_, c) = await pumpSheet(tester, _dice(total: 5), {'Força': 3, 'Destreza': 1});
      expect(find.text('Pontos: 4 de 5'), findsOneWidget);
      await tester.tap(badgeOf('Destreza'));
      await settle(tester);
      final plus = find.byKey(const ValueKey('attribute-points-plus'));
      expect(tester.widget<IconButton>(plus).onPressed, isNotNull);
      await tester.tap(plus);
      await tester.pump();
      expect(tester.widget<IconButton>(plus).onPressed, isNull, reason: '3 + 2 = 5, o total');
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      await settle(tester);
      expect(c.attributes['Destreza'], 2);
      expect(find.text('Pontos: 5 de 5'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('acima do total: número em vermelho e nada muda sozinho', (tester) async {
      final (_, c) = await pumpSheet(tester, _dice(total: 3), {'Força': 4, 'Destreza': 2});
      final line = find.byKey(const ValueKey('attribute-points-total'));
      expect(tester.widget<Text>(line).data, 'Pontos: 6 de 3');
      final context = tester.element(line);
      expect(tester.widget<Text>(line).style!.color, Theme.of(context).colorScheme.error);
      expect(c.attributes, {'Força': 4, 'Destreza': 2});
      // O + do seletor fica bloqueado.
      await tester.tap(badgeOf('Destreza'));
      await settle(tester);
      expect(tester.widget<IconButton>(find.byKey(const ValueKey('attribute-points-plus'))).onPressed, isNull);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Cancelar'));
      await settle(tester);
      expect(c.attributes, {'Força': 4, 'Destreza': 2});
      await finish(tester);
    });

    for (final (die, ranges) in [
      (12, ['Falha (1–5)', 'Com problema (6–9)', 'Sucesso (10–11)', 'Crítico (12)']),
      (6, ['Falha (1–2)', 'Com problema (3–4)', 'Sucesso (5)', 'Crítico (6)']),
    ]) {
      testWidgets('"Como rolar" mostra as faixas do d$die', (tester) async {
        await pumpSheet(tester, _dice(die: die), {'Força': 2, 'Destreza': 1});
        await tester.ensureVisible(find.byKey(const ValueKey('attribute-roll-help')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('attribute-roll-help')));
        await settle(tester);
        for (final text in ranges) {
          expect(find.text(text), findsOneWidget, reason: text);
        }
        expect(find.text('Não consegue e a cena complica.'), findsOneWidget);
        expect(find.text('Consegue, mas com um custo ou uma reviravolta.'), findsOneWidget);
        expect(find.text('Consegue sem problemas.'), findsOneWidget);
        expect(find.textContaining('Consegue e escolhe um bônus'), findsOneWidget);
        expect(find.text('0 pontos: rola 2 dados e fica com o menor.'), findsOneWidget);
        await finish(tester);
      });
    }

    testWidgets('modo valor continua igual: campo de texto, sem "Como rolar" nem "Pontos"', (tester) async {
      final (_, c) = await pumpSheet(tester, RpgSystem(id: 'sys', name: 'S', attributes: ['Força', 'Destreza']), {'Força': 15, 'Destreza': 10});
      expect(find.byKey(const ValueKey('attribute-roll-help')), findsNothing);
      expect(find.byKey(const ValueKey('attribute-points-total')), findsNothing);
      expect(find.descendant(of: badgeOf('Força'), matching: find.text('15')), findsOneWidget);
      await tester.tap(badgeOf('Força'));
      await settle(tester);
      // O diálogo de sempre: campo de texto "Valor" com o número salvo.
      expect(find.widgetWithText(TextField, 'Valor'), findsOneWidget);
      expect(tester.widget<TextField>(find.widgetWithText(TextField, 'Valor')).controller!.text, '15');
      expect(find.byKey(const ValueKey('attribute-points-plus')), findsNothing);
      expect(find.widgetWithText(OutlinedButton, 'Cancelar'), findsOneWidget);
      expect(c.attributes['Força'], 15);
      // (O diálogo não é fechado aqui: fechar o diálogo de valor de antes
      // descarta o controller durante a animação de saída — erro antigo da
      // main, fora do escopo desta versão.)
      await finish(tester);
    });
  });

  group('editor de sistema', () {
    testWidgets('"Valor" / "Dados": campos só no modo dados, padrões ao trocar o dado, prévia e salvar', (tester) async {
      tester.view.physicalSize = const Size(900, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      final state = AppState();
      await state.load();
      final system = RpgSystem(id: 'custom', name: 'Meu', attributes: ['Força']);
      await state.addSystem(system);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: buildAppTheme('abyss', false),
          home: Builder(builder: (context) => Scaffold(body: FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SystemEditorScreen(system: system))), child: const Text('abrir')))),
        ),
      ));
      await tester.tap(find.text('abrir'));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const ValueKey('attribute-die')), findsNothing);
      await tester.ensureVisible(find.text('Dados (pega o maior)'));
      await tester.tap(find.text('Dados (pega o maior)'));
      await tester.pump();
      expect(find.byKey(const ValueKey('attribute-die')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('attribute-ranges-preview'))).data, 'Falha 1–5 • Com problema 6–9 • Sucesso 10–11 • Crítico 12');
      // Trocar para d20 preenche os padrões dele.
      await tester.tap(find.byKey(const ValueKey('attribute-die')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('d20').last);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<TextField>(find.byKey(const ValueKey('attribute-fail-max'))).controller!.text, '8');
      expect(tester.widget<TextField>(find.byKey(const ValueKey('attribute-partial-max'))).controller!.text, '15');
      expect(tester.widget<Text>(find.byKey(const ValueKey('attribute-ranges-preview'))).data, 'Falha 1–8 • Com problema 9–15 • Sucesso 16–19 • Crítico 20');
      await tester.enterText(find.byKey(const ValueKey('attribute-max-points')), '5');
      await tester.enterText(find.byKey(const ValueKey('attribute-points-total-field')), '10');
      await tester.ensureVisible(find.text('Salvar sistema'));
      await tester.tap(find.text('Salvar sistema'));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final saved = state.systems.firstWhere((s) => s.id == 'custom');
      expect([saved.attributeMode, saved.attributeDie, saved.attributeMaxPoints, saved.attributeFailMax, saved.attributePartialMax, saved.attributePointsTotal], ['dice', 20, 5, 8, 15, 10]);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
