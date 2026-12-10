// 2.0.9 — imagem da ficha só com os recursos do sistema (na ordem dele, como a
// ficha; "Vida"/"Energia" guardados por compatibilidade não entram) e o botão
// Códice da árvore alinhado ao texto do título, como o dos atributos.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_share_image.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state(RpgSystem system) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, system);
  return state;
}

Future<void> _settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpCard(WidgetTester tester, RpgSystem system, Character c) async {
  _view(tester, const Size(800, 1400));
  final state = await _state(system);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: Scaffold(body: Center(child: CharacterShareCard(character: c, system: system)))),
  ));
  await tester.pump();
}

/// Centro vertical do ícone do Códice menos o centro do texto do título.
double _codexOffset(WidgetTester tester, Key button, String title) {
  final icon = tester.getCenter(find.descendant(of: find.byKey(button), matching: find.byIcon(Icons.menu_book_outlined))).dy;
  final text = tester.getCenter(find.descendant(of: find.byType(AbyssTabTitle), matching: find.text(title)).first).dy;
  return icon - text;
}

void main() {
  testWidgets('cartão: só os recursos do sistema (PV, Pacto, Êxtase), na ordem dele, sem "Vida"/"Energia" guardados', (tester) async {
    final system = RpgSystem(id: 'pir', name: 'Sistema Pirata', resources: ['PV', 'Pacto', 'Êxtase'], attributes: ['Têmpera']);
    final c = Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'pir',
      resourceValues: {'Vida': 10, 'Energia': 10, 'Êxtase': 1, 'PV': 12, 'Pacto': 3},
      resourceMaxValues: {'Vida': 10, 'Energia': 10, 'Êxtase': 3, 'PV': 20, 'Pacto': 5},
      attributes: {'Têmpera': 2},
    );
    await _pumpCard(tester, system, c);
    for (final r in ['PV', 'Pacto', 'Êxtase']) {
      expect(find.byKey(ValueKey('share-resource-$r')), findsOneWidget, reason: r);
    }
    expect(find.byKey(const ValueKey('share-resource-Vida')), findsNothing);
    expect(find.byKey(const ValueKey('share-resource-Energia')), findsNothing);
    // 2.7.0: a partir de 3 recursos, 2 colunas (ordem de leitura).
    final at = [for (final r in ['PV', 'Pacto', 'Êxtase']) tester.getTopLeft(find.byKey(ValueKey('share-resource-$r')))];
    expect(at[0].dy, at[1].dy);
    expect(at[0].dx, lessThan(at[1].dx));
    expect(at[1].dy, lessThan(at[2].dy));
    expect(find.text('12 / 20'), findsOneWidget);
    expect(find.text('3 / 5'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    // Os dados guardados continuam iguais.
    expect(c.resourceValues.keys, containsAll(['Vida', 'Energia']));
  });

  testWidgets('cartão: recurso do sistema sem valor salvo aparece com 0; sistema sem recursos, "Sem recursos"', (tester) async {
    final system = RpgSystem(id: 's', name: 'S', resources: ['PV', 'Pacto']);
    await _pumpCard(tester, system, Character(id: 'p1', name: 'Ana', systemId: 's', resourceValues: {'Vida': 10, 'PV': 4}, resourceMaxValues: {'Vida': 10, 'PV': 8}));
    expect(find.byKey(const ValueKey('share-resource-Pacto')), findsOneWidget);
    expect(find.text('0 / 0'), findsOneWidget);
    expect(find.byKey(const ValueKey('share-resource-Vida')), findsNothing);

    final empty = RpgSystem(id: 'e', name: 'E', resources: const []);
    await _pumpCard(tester, empty, Character(id: 'p2', name: 'Bia', systemId: 'e', resourceValues: {'Vida': 10, 'Energia': 5}));
    expect(find.text('Sem recursos'), findsOneWidget);
    expect(find.byKey(const ValueKey('share-resource-Vida')), findsNothing);
    expect(find.byKey(const ValueKey('share-resource-Energia')), findsNothing);
  });

  testWidgets('Códice da árvore com o mesmo alinhamento vertical ao título que o dos atributos (±1 px)', (tester) async {
    final system = RpgSystem(id: 'sys', name: 'S', resources: ['Vida'], attributes: ['Força', 'Mente'], treeBranches: true, treeRanks: true);

    // Atributos (aba Status da ficha).
    _view(tester, const Size(800, 2400));
    var state = await _state(system);
    state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: {'Força': 1, 'Mente': 2}));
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
    final attributes = _codexOffset(tester, const ValueKey('attribute-codex'), 'Atributos');
    await _finish(tester);

    // Árvore.
    state = await _state(system);
    state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', skillTree: [
      {'id': 'a', 'name': 'Nó a', 'parentId': '', 'level': 1, 'unlocked': true},
    ]));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SkillTreeScreen(characterId: 'p1')),
    ));
    await _settle(tester, 6);
    final tree = _codexOffset(tester, const ValueKey('skill-tree-codex-button'), 'Árvore de Habilidades');
    // 2.1.0: Ramos e "+" saíram da linha do Códice e ficam na linha do
    // contador, logo abaixo (pedido).
    final codexBottom = tester.getBottomLeft(find.byKey(const ValueKey('skill-tree-codex-button'))).dy;
    final counterY = tester.getCenter(find.textContaining('desbloqueada(s)')).dy;
    expect(tester.getCenter(find.byTooltip('Ramos')).dy, closeTo(counterY, 1));
    expect(tester.getCenter(find.byTooltip('Nova habilidade')).dy, closeTo(counterY, 1));
    expect(tester.getCenter(find.byTooltip('Ramos')).dy, greaterThan(codexBottom));
    // O contador fica abaixo da linha do título.
    expect(tester.getTopLeft(find.textContaining('desbloqueada(s)')).dy, greaterThan(codexBottom));
    await _finish(tester);

    expect(tree, closeTo(attributes, 1));
  });
}
