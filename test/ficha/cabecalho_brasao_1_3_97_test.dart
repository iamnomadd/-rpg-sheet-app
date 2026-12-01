// 1.3.97 — cabeçalho da ficha: brasão de nível (toque abre "Nível"), nome em
// Cinzel, só os dados preenchidos, sistema em texto pequeno; o nome na AppBar
// só quando o cabeçalho sai da tela.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState _state;

Future<Character> _pump(WidgetTester tester, Character c, {double width = 600, double height = 1000, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  _state = AppState();
  await _state.load();
  _state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: CharacterScreen(characterId: c.id)),
  ));
  await _settle(tester);
  return c;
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

Finder get _crest => find.byKey(const ValueKey('level-crest'));
Finder get _appBarName => find.descendant(of: find.byType(AppBar), matching: find.byKey(const ValueKey('appbar-name')));

void main() {
  testWidgets('brasão com o nível e "NÍVEL"; nome em Cinzel (uma vez só na tela); sistema pequeno, sem chip', (tester) async {
    await _pump(tester, Character(id: 'p1', name: 'Aaron', systemId: 'generic', race: 'Elfo', className: 'Guerreiro', level: 7));
    expect(find.descendant(of: _crest, matching: find.text('7')), findsOneWidget);
    expect(find.descendant(of: _crest, matching: find.text('NÍVEL')), findsOneWidget);
    expect(tester.getSize(_crest).width, closeTo(64, .5));
    final name = tester.widget<Text>(find.byKey(const ValueKey('sheet-header-name')));
    expect(name.style?.fontFamily, abyssTitleFontFamily);
    expect(name.maxLines, 2);
    expect(find.text('Aaron'), findsOneWidget, reason: 'sem repetir o nome na AppBar');
    expect(tester.widget<Text>(find.byKey(const ValueKey('sheet-header-details'))).data, 'Elfo • Guerreiro');
    final systemRow = find.byKey(const ValueKey('sheet-header-system'));
    expect(find.descendant(of: systemRow, matching: find.byIcon(Icons.auto_awesome)), findsOneWidget);
    final systemText = tester.widget<Text>(find.descendant(of: systemRow, matching: find.byType(Text)));
    final context = tester.element(systemRow);
    expect(systemText.style!.fontSize, lessThanOrEqualTo(Theme.of(context).textTheme.labelSmall!.fontSize!));
    final chip = find.ancestor(of: systemRow, matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).border != null));
    expect(chip, findsNothing, reason: 'sistema sem chip');
    expect(find.text('Sem raça'), findsNothing);
    expect(find.byKey(const ValueKey('sheet-header-rule')), findsOneWidget);
    expect(tester.getSemantics(_crest).label, 'Nível 7. Toque para alterar');
    await _finish(tester);
  });

  testWidgets('só o que estiver preenchido: sem "Sem raça"/"Sem classe"; deslocamento só com valor; nada → sem a linha', (tester) async {
    await _pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'generic'));
    expect(find.byKey(const ValueKey('sheet-header-details')), findsNothing);
    expect(find.textContaining('Sem raça'), findsNothing);
    expect(find.textContaining('Sem classe'), findsNothing);
    expect(find.textContaining('Desloc.'), findsNothing);
    await _finish(tester);
    await _pump(tester, Character(id: 'p2', name: 'Bia', systemId: 'generic', className: 'Ladina', movement: 9));
    expect(tester.widget<Text>(find.byKey(const ValueKey('sheet-header-details'))).data, 'Ladina • Desloc. 9 m');
    await _finish(tester);
    await _pump(tester, Character(id: 'p3', name: 'Caio', systemId: 'generic', race: 'Anão'));
    expect(tester.widget<Text>(find.byKey(const ValueKey('sheet-header-details'))).data, 'Anão');
    await _finish(tester);
  });

  group('nível pelo brasão', () {
    final errors = <String>[];
    setUp(errors.clear);
    void collect() {
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details.toString());
        previous?.call(details);
      };
      addTearDown(() => FlutterError.onError = previous);
    }

    Future<void> openLevel(WidgetTester tester) async {
      await tester.tap(_crest);
      await _settle(tester);
      expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Nível')), findsOneWidget);
    }

    String value(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('level-value'))).data!;

    testWidgets('+ e Salvar sobe o nível e grava; − não passa de 1', (tester) async {
      collect();
      final c = await _pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'generic', level: 1));
      await openLevel(tester);
      expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('level-minus'))).onPressed, isNull, reason: 'não passa de 1');
      await tester.tap(find.byKey(const ValueKey('level-plus')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('level-plus')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('level-minus')));
      await tester.pump();
      expect(value(tester), '2');
      final save = tester.getRect(find.widgetWithText(FilledButton, 'Salvar'));
      final cancel = tester.getRect(find.widgetWithText(OutlinedButton, 'Cancelar'));
      expect(save.left, greaterThan(cancel.right), reason: '"Salvar" à direita');
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(c.level, 2);
      expect(find.descendant(of: _crest, matching: find.text('2')), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      final saved = (jsonDecode(prefs.getString('characters')!) as List).single as Map;
      expect(saved['level'], 2, reason: 'gravado');
      expect(errors.where((e) => e.contains('used after being disposed')), isEmpty);
      await _finish(tester);
    });

    testWidgets('+ não passa de 999; Cancelar não muda nada', (tester) async {
      collect();
      final c = await _pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'generic', level: 998));
      await openLevel(tester);
      await tester.tap(find.byKey(const ValueKey('level-plus')));
      await tester.pump();
      expect(value(tester), '999');
      expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('level-plus'))).onPressed, isNull, reason: 'não passa de 999');
      await tester.tap(find.widgetWithText(OutlinedButton, 'Cancelar'));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(c.level, 998);
      expect(find.byType(AlertDialog), findsNothing);
      expect(errors.where((e) => e.contains('used after being disposed')), isEmpty);
      await _finish(tester);
    });
  });

  testWidgets('AppBar: sem o nome com o cabeçalho visível; com o nome depois de rolar (Em Cena e Status)', (tester) async {
    await _pump(
      tester,
      Character(id: 'p1', name: 'Aaron', systemId: 'generic', abilities: [for (var i = 0; i < 30; i++) 'Habilidade $i'], inventory: [for (var i = 0; i < 30; i++) 'Item $i']),
      height: 700,
    );
    final reduce = _state.reduceAnimations;
    expect(reduce, isTrue);
    for (final tab in ['Em Cena', 'Habilidades']) {
      final cell = find.descendant(of: find.byType(AbyssTabCell), matching: find.text(tab));
      await tester.tap(cell.first);
      await _settle(tester);
      // Volta ao topo: cabeçalho visível, sem título.
      await tester.drag(find.byType(NestedScrollView), const Offset(0, 2000));
      await _settle(tester);
      expect(find.byKey(const ValueKey('sheet-header-name')).hitTestable(), findsOneWidget);
      expect(_appBarName, findsNothing, reason: '$tab: cabeçalho visível');
      // Rola até o cabeçalho sumir.
      await tester.drag(find.byType(NestedScrollView), const Offset(0, -600));
      await _settle(tester);
      expect(find.byKey(const ValueKey('sheet-header-name')).hitTestable(), findsNothing);
      expect(_appBarName, findsOneWidget, reason: '$tab: cabeçalho fora da tela');
      expect(tester.widget<Text>(_appBarName).data, 'Aaron');
    }
    await _finish(tester);
  });

  for (final scale in [1.15, 2.0]) {
    testWidgets('320 px com texto $scale e nome longo: sem estouro; nome em até 2 linhas; brasão ≥ 52 px', (tester) async {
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
      await _pump(tester, Character(id: 'p1', name: 'Aldebaran Montenegro de Vasconcelos Albuquerque', systemId: 'generic', race: 'Meio-elfo', className: 'Feiticeiro', movement: 10.5, level: 120), width: 320, height: 1400, textScale: scale);
      final crest = tester.getSize(_crest);
      expect(crest.width, greaterThanOrEqualTo(52));
      expect(crest.width, lessThanOrEqualTo(64));
      expect(tester.getRect(find.byKey(const ValueKey('sheet-header-name'))).right, lessThanOrEqualTo(320));
      await tester.tap(_crest);
      await _settle(tester);
      expect(find.text('Nível'), findsOneWidget);
      await _finish(tester);
      FlutterError.onError = previous;
      // Os cartões do Em Cena já estouram em 320 px com texto 2.0 na fonte dos
      // testes (igual na main); aqui valem o cabeçalho, o brasão e o diálogo.
      final source = File('lib/screens/character/character_em_cena.dart').readAsLinesSync();
      final start = source.indexWhere((l) => l.startsWith('class _Header')) + 1;
      final end = source.length;
      bool inHeader(String o) {
        final line = int.tryParse(RegExp(r'character_em_cena\.dart:(\d+)').firstMatch(o)?.group(1) ?? '');
        return line != null && line >= start && line <= end;
      }
      expect(overflows.where((o) => inHeader(o) || o.contains('character_screen.dart')), isEmpty);
    });
  }
}
