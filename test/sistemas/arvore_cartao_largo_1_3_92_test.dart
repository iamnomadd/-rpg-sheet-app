// 1.3.92 — cartões da árvore: com 1 por linha, o cartão usa a largura do
// conteúdo (até 420); nenhuma palavra é partida no meio.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, {required double width, double textScale = 1.0, bool branches = true, String className = 'Pirata'}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  final system = RpgSystem(id: 'sys', name: 'S', resources: ['PV', 'PM'], treeBranches: branches);
  state.systems.insert(0, system);
  final g = SkillTreeTemplates.generate(className, resources: system.resources);
  // Vigor no nível 2: a linha do bônus fala de "deslocamento".
  for (final n in g.nodes) {
    if (n['name'] == 'Vigor') setNodeRank(n, 2);
  }
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', className: className, skillTree: g.nodes, skillTreeBranches: g.branches));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SkillTreeScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// A palavra [word] do texto [finder] está inteira numa linha só.
void _expectWordWhole(WidgetTester tester, Finder finder, String word) {
  final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: finder, matching: find.byType(RichText)).first);
  final text = paragraph.text.toPlainText();
  final start = text.indexOf(word);
  expect(start, greaterThanOrEqualTo(0), reason: '"$word" em "$text"');
  final boxes = paragraph.getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: start + word.length));
  expect(boxes, isNotEmpty);
  // Numa linha só, todas as caixas se sobrepõem na vertical (os tops podem
  // variar um pouco pelas métricas de cada glifo, como o "ê").
  final maxTop = boxes.map((b) => b.top).reduce((a, b) => a > b ? a : b);
  final minBottom = boxes.map((b) => b.bottom).reduce((a, b) => a < b ? a : b);
  expect(maxTop, lessThan(minBottom), reason: '"$word" partida em "$text"');
}

/// O cartão (Positioned) do nó [name].
Finder _card(String name) => find.ancestor(of: find.text(name).last, matching: find.byType(Positioned)).first;

void main() {
  test('layout: 1 por linha usa a largura do conteúdo até 420; com colunas, até 154', () {
    final chain = [for (var i = 0; i < 4; i++) {'id': '$i', 'name': 'N$i', 'parentId': i == 0 ? '' : '${i - 1}', 'level': i + 1, 'unlocked': false}];
    expect(computeSkillTreeLayout(chain, 360).nodeWidth, 360 - 32);
    expect(computeSkillTreeLayout(chain, 1024).nodeWidth, skillTreeSingleCardMaxWidth);
    final siblings = [for (var i = 0; i < 4; i++) {'id': '$i', 'name': 'N$i', 'parentId': '', 'level': 1, 'unlocked': false}];
    expect(computeSkillTreeLayout(siblings, 1024).nodeWidth, skillTreeCardMaxWidth);
  });

  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.15]) {
      testWidgets('Pirata com ramos, $width px, texto $scale: cartão largo e "Resistência"/"deslocamento" inteiras', (tester) async {
        await _pump(tester, width: width, textScale: scale);
        final card = tester.getRect(_card('Resistência'));
        expect(card.width, greaterThan(skillTreeCardMaxWidth), reason: 'mais largo que antes');
        expect(card.width, lessThanOrEqualTo(skillTreeSingleCardMaxWidth));
        expect(card.left, greaterThanOrEqualTo(0));
        expect(card.right, lessThanOrEqualTo(width));
        _expectWordWhole(tester, find.text('Resistência').last, 'Resistência');
        final vigorLabel = find.descendant(of: _card('Vigor'), matching: find.textContaining('deslocamento'));
        expect(vigorLabel, findsOneWidget);
        _expectWordWhole(tester, vigorLabel, 'deslocamento');
        // Ícone, textos e cadeado alinhados igual nos cartões.
        expect(tester.getRect(_card('PV')).left, card.left);
        expect(tester.getRect(_card('PV')).width, card.width);
        await _finish(tester);
      });
    }
  }

  testWidgets('NoWordBreak: palavra sozinha maior que a largura diminui (não parte)', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 60,
            child: NoWordBreak(
              text: 'Resistência',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              builder: (style) => Text('Resistência', key: const ValueKey('word'), maxLines: 2, style: style),
            ),
          ),
        ),
      ),
    ));
    final text = tester.widget<Text>(find.byKey(const ValueKey('word')));
    expect(text.style!.fontSize, lessThan(14), reason: 'a fonte diminuiu');
    _expectWordWhole(tester, find.byKey(const ValueKey('word')), 'Resistência');
    // Cabendo, nada muda.
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 400,
            child: NoWordBreak(
              text: 'Resistência',
              style: const TextStyle(fontSize: 14),
              builder: (style) => Text('Resistência', key: const ValueKey('word'), style: style),
            ),
          ),
        ),
      ),
    ));
    expect(tester.widget<Text>(find.byKey(const ValueKey('word'))).style!.fontSize, 14);
  });

  for (final (width, branches) in [(320.0, true), (320.0, false), (360.0, false)]) {
    testWidgets('texto 2.0, $width px, ${branches ? 'com' : 'sem'} ramos: nenhuma palavra partida e sem estouro', (tester) async {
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
      await _pump(tester, width: width, textScale: 2.0, branches: branches);
      _expectWordWhole(tester, find.text('Resistência').last, 'Resistência');
      await _finish(tester);
      FlutterError.onError = previous;
      expect(overflows, isEmpty);
    });
  }

  testWidgets('outra árvore (Guerreiro, ramos ligados): cartões largos e sem estouro em 320 px', (tester) async {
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
    await _pump(tester, width: 320, className: 'Guerreiro');
    expect(tester.getRect(_card('Pele Grossa')).width, greaterThan(skillTreeCardMaxWidth));
    _expectWordWhole(tester, find.text('Última Resistência').last, 'Resistência');
    await _finish(tester);
    FlutterError.onError = previous;
    expect(overflows, isEmpty);
  });
}
