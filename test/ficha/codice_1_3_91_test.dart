// 1.3.91 — "Como rolar" virou "Códice": botão nos dois modos, as 2 linhas dos
// dados (só no modo dados) e cada atributo com a arte, o nome e uma descrição.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_attribute_art.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/attribute_descriptions.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/campaigns/npc_sheet_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rpg_sheet_app/widgets/tarot_card.dart';

const _pirate = ['Têmpera', 'Engenharia', 'Malícia'];

Future<void> _settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Future<AppState> _state(RpgSystem system) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, system);
  return state;
}

void _view(WidgetTester tester, {double width = 800, double textScale = 1.0}) {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _openSheetCodex(WidgetTester tester, RpgSystem system, {double width = 800, double textScale = 1.0}) async {
  _view(tester, width: width, textScale: textScale);
  final state = await _state(system);
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: system.id, attributes: {for (final a in system.attributes) a: 2}));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await tester.pump(const Duration(milliseconds: 500));
  final tab = find.text('Status').first;
  await tester.ensureVisible(tab);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(tab);
  await _settle(tester);
  final button = find.byKey(const ValueKey('attribute-codex'));
  expect(button, findsOneWidget);
  expect(find.descendant(of: button, matching: find.text('Codex')), findsOneWidget);
  expect(find.descendant(of: button, matching: find.byIcon(Icons.menu_book_outlined)), findsOneWidget);
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await _settle(tester);
  expect(find.descendant(of: find.byType(TarotDialog), matching: find.text('Codex')), findsOneWidget);
}

void main() {
  group('descrições', () {
    test('regras próprias, regras gerais e genérico', () {
      expect(attributeDescription('Têmpera'), 'Corpo e resistência: força bruta, aguentar golpes, bloquear, lutar corpo a corpo e esforço físico.');
      expect(attributeDescription('Engenharia'), startsWith('Mente e improviso:'));
      expect(attributeDescription('Engenho'), startsWith('Mente e improviso:'));
      expect(attributeDescription('Malícia'), 'Esperteza e jeito: ler pessoas, mentir, enganar, roubar, esquivar, mirar e perícias em geral.');
      expect(attributeDescription('Força'), 'Potência física: levantar, empurrar, golpes corpo a corpo e testes de músculo.');
      expect(attributeDescription('FOR'), attributeDescription('Força'));
      expect(attributeDescription('Destreza'), startsWith('Precisão e coordenação:'));
      expect(attributeDescription('Carisma'), 'Presença social: convencer, liderar, enganar e encantar.');
      expect(attributeDescription('Sorte'), isNull);
      expect(attributeDescription('Temperatura'), isNull, reason: 'palavra inteira');
      for (final kind in attributeKindDescriptions.keys) {
        expect(attributeKindDescriptions[kind], isNotEmpty);
      }
      // O detector de arte não mudou.
      expect(abyssAttributeKind('Têmpera'), 'attr_strength');
    });
  });

  group('ficha', () {
    testWidgets('modo valor: "Códice" sem o bloco de dados; atributos com arte, nome e descrição', (tester) async {
      await _openSheetCodex(tester, RpgSystem(id: 'sys', name: 'S', attributes: ['Força', 'Destreza', 'Carisma', 'Sorte']));
      expect(find.byKey(const ValueKey('codex-dice')), findsNothing);
      expect(find.textContaining('Role tantos'), findsNothing);
      for (final name in ['Força', 'Destreza', 'Carisma', 'Sorte']) {
        final row = find.byKey(ValueKey('codex-attribute-$name'));
        expect(row, findsOneWidget, reason: name);
        final art = find.descendant(of: row, matching: find.byKey(ValueKey('attribute-art-$name')));
        expect(tester.getSize(art), const Size(28, 28));
        expect(tester.widget<Text>(find.descendant(of: row, matching: find.text(name))).style!.fontWeight, FontWeight.w700);
      }
      expect(find.text(attributeDescription('Força')!), findsOneWidget);
      expect(find.text(attributeDescription('Carisma')!), findsOneWidget);
      // Sorte: só o nome.
      final sorte = find.byKey(const ValueKey('codex-attribute-Sorte'));
      expect(find.descendant(of: sorte, matching: find.byType(Text)), findsOneWidget);
      expect(find.textContaining('sem descrição'), findsNothing);
      // Ordem do sistema.
      expect(tester.getTopLeft(find.byKey(const ValueKey('codex-attribute-Força'))).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey('codex-attribute-Carisma'))).dy));
      await _finish(tester);
    });

    testWidgets('modo dados: só as 2 linhas dos dados, sem as faixas; descrições do Pirata', (tester) async {
      await _openSheetCodex(tester, RpgSystem(id: 'sys', name: 'S', attributes: _pirate, attributeMode: 'dice'));
      expect(find.byKey(const ValueKey('codex-dice')), findsOneWidget);
      expect(find.text('Role tantos d12 quantos forem os pontos do atributo e fique com o maior.'), findsOneWidget);
      expect(find.text('0 pontos: rola 2 dados e fica com o menor.'), findsOneWidget);
      for (final range in ['Falha', 'Com problema', 'Sucesso', 'Crítico']) {
        expect(find.textContaining(range), findsNothing, reason: range);
      }
      // Bloco "Dados" antes de "Atributos".
      expect(tester.getTopLeft(find.byKey(const ValueKey('codex-dice'))).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey('codex-attributes'))).dy));
      for (final name in _pirate) {
        expect(find.text(attributeDescription(name)!), findsOneWidget, reason: name);
      }
      await _finish(tester);
    });

    testWidgets('sistema sem atributos: sem botão', (tester) async {
      _view(tester);
      final state = await _state(RpgSystem(id: 'sys', name: 'S'));
      state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys'));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
      ));
      await tester.pump(const Duration(milliseconds: 500));
      final tab = find.text('Status').first;
      await tester.ensureVisible(tab);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(tab);
      await _settle(tester);
      expect(find.byKey(const ValueKey('attribute-codex')), findsNothing);
      await _finish(tester);
    });

    for (final dice in [false, true]) {
      testWidgets('diálogo sem estouro em 320 px com texto 2.0 (${dice ? 'dados' : 'valor'})', (tester) async {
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
        await _openSheetCodex(
          tester,
          RpgSystem(id: 'sys', name: 'S', attributes: [..._pirate, 'Força', 'Destreza', 'Constituição', 'Sabedoria'], attributeMode: dice ? 'dice' : 'value'),
          width: 320,
          textScale: 2.0,
        );
        // O diálogo rola.
        expect(find.descendant(of: find.byType(TarotDialog), matching: find.byType(SingleChildScrollView)), findsOneWidget);
        await _finish(tester);
        FlutterError.onError = previous;
        expect(overflows.where((o) => o.contains('attribute_dice.dart') || o.contains('character_status_tab.dart') || o.contains('AlertDialog')), isEmpty);
      });
    }
  });

  testWidgets('NPC: o mesmo botão "Códice" (modo valor) e o diálogo', (tester) async {
    _view(tester);
    final system = RpgSystem(id: 'sys', name: 'S', attributes: ['Força', 'Malícia']);
    final state = await _state(system);
    final sheet = Character(id: 'n1', name: 'Orc', systemId: 'sys', attributes: {'Força': 3, 'Malícia': 1});
    state.campaigns.add(Campaign(id: 'c1', name: 'Mesa', npcSheets: [
      {'id': 'n1', 'name': 'Orc', 'kind': 'Monstro', 'sheet': sheet.toJson()},
    ]));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: const NpcSheetScreen(campaignId: 'c1', npcId: 'n1')),
    ));
    await _settle(tester);
    final button = find.byKey(const ValueKey('npc-attribute-codex'));
    expect(find.descendant(of: button, matching: find.text('Codex')), findsOneWidget);
    expect(find.descendant(of: button, matching: find.byIcon(Icons.menu_book_outlined)), findsOneWidget);
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await _settle(tester);
    expect(find.descendant(of: find.byType(TarotDialog), matching: find.text('Codex')), findsOneWidget);
    expect(find.text(attributeDescription('Malícia')!), findsOneWidget);
    expect(find.byKey(const ValueKey('codex-dice')), findsNothing);
    await _finish(tester);
  });
}
