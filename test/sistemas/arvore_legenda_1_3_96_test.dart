// 1.3.96 — a legenda da árvore saiu do topo e fica no botão "?" (diálogo
// "Legenda"); com o Aprimoramento, "Talento → Façanha → Lenda".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, {required bool ranks, double width = 600, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', resources: ['Vida'], treeRanks: ranks));
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', skillTree: [
    {'id': 'a', 'name': 'Nó a', 'parentId': '', 'level': 1, 'unlocked': true},
    {'id': 'b', 'name': 'Nó b', 'parentId': 'a', 'level': 2, 'unlocked': false},
  ]));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SkillTreeScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openLegend(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Legenda'));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('o topo não tem mais a legenda fixa; o "?" abre a "Legenda" com o conteúdo (com Aprimoramento)', (tester) async {
    await _pump(tester, ranks: true);
    expect(find.text('Progressão: cima → baixo'), findsNothing);
    expect(find.text('Desbloqueada'), findsNothing, reason: 'pontos da legenda não ficam no topo');
    expect(find.text('Talento → Façanha → Lenda'), findsNothing);
    expect(find.byKey(const ValueKey('skill-tree-tier-legend')), findsNothing);
    // Só um divisor entre o cabeçalho e a árvore (sem linha dupla).
    expect(find.byType(Divider), findsOneWidget);
    final help = find.byTooltip('Legenda');
    expect(help, findsOneWidget);
    expect(find.descendant(of: help, matching: find.byIcon(Icons.help_outline)), findsOneWidget);
    await _openLegend(tester);
    final dialog = find.byType(AlertDialog);
    expect(find.descendant(of: dialog, matching: find.text('Legenda')), findsOneWidget);
    for (final text in ['Progressão: cima → baixo', 'Desbloqueada', 'Disponível', 'Bloqueada', 'Talento → Façanha → Lenda', skillTreeRanksLegend]) {
      expect(find.descendant(of: dialog, matching: find.text(text)), findsOneWidget, reason: text);
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Fechar'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(dialog, findsNothing);
    await _finish(tester);
  });

  testWidgets('sem Aprimoramento: a legenda não mostra "Talento → Façanha → Lenda"', (tester) async {
    await _pump(tester, ranks: false);
    await _openLegend(tester);
    final dialog = find.byType(AlertDialog);
    expect(find.descendant(of: dialog, matching: find.text('Progressão: cima → baixo')), findsOneWidget);
    expect(find.descendant(of: dialog, matching: find.text('Talento → Façanha → Lenda')), findsNothing);
    expect(find.descendant(of: dialog, matching: find.text(skillTreeRanksLegend)), findsNothing);
    await _finish(tester);
  });

  testWidgets('sem estouro em 320 px com texto 2.0 (topo e diálogo com rolagem)', (tester) async {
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
    await _pump(tester, ranks: true, width: 320, textScale: 2.0);
    expect(tester.getRect(find.byTooltip('Legenda')).right, lessThanOrEqualTo(320));
    await _openLegend(tester);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.byType(SingleChildScrollView)), findsOneWidget);
    await _finish(tester);
    FlutterError.onError = previous;
    expect(overflows.where((o) => o.contains('skill_tree_screen.dart')), isEmpty);
  });
}
