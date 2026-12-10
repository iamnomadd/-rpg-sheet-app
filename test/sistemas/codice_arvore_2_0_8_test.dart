// 2.0.8 — Códice da árvore: o botão "Códice" (no lugar do "?") abre o
// diálogo com RAMOS (cor, nome e resumo; padrões para Ataque/Defesa/
// Utilidade) e ESTADOS (mini-cartões). O ramo ganha o campo opcional
// 'description', salvo e lido; dados antigos sem ele continuam abrindo.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/branch_descriptions.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rpg_sheet_app/widgets/tarot_card.dart';

const _red = 0xFFE05A5A;
const _blue = 0xFF5A8FE0;

Future<AppState> _pump(
  WidgetTester tester, {
  List<Map<String, dynamic>>? branches,
  bool treeBranches = true,
  bool ranks = false,
  Size size = const Size(600, 1600),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', resources: ['Vida'], treeBranches: treeBranches, treeRanks: ranks));
  state.characters.add(Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'sys',
    skillTree: [
      {'id': 'a', 'name': 'Nó a', 'parentId': '', 'level': 1, 'unlocked': true, 'branchId': 'r1'},
      {'id': 'b', 'name': 'Nó b', 'parentId': 'a', 'level': 2, 'unlocked': false},
    ],
    skillTreeBranches: branches ??
        [
          {'id': 'r1', 'name': 'Ataque', 'color': _red},
          {'id': 'r2', 'name': 'Fogo', 'color': _blue, 'description': 'Chamas e calor.'},
        ],
  ));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SkillTreeScreen(characterId: 'p1')),
  ));
  await _settle(tester);
  return state;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openCodex(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('skill-tree-codex-button')));
  await _settle(tester);
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  test('resumos padrão: Ataque/Defesa/Utilidade sem acento nem maiúsculas; outro nome, nenhum', () {
    expect(branchDescription({'name': 'Ataque'}), 'Combate direto e força bruta. Causar dano, derrubar e pressionar o inimigo.');
    expect(branchDescription({'name': ' DEFESA '}), 'Resistir e proteger. Aguentar golpes, reduzir dano e cobrir os aliados.');
    expect(branchDescription({'name': 'utilidade'}), 'Apoio e controle. Ajudar o grupo, atrapalhar inimigos e resolver situações fora do combate.');
    expect(branchDescription({'name': 'Ãtáque'}), isNotNull, reason: 'acentos não contam');
    expect(branchDescription({'name': 'Fogo'}), isNull);
    expect(branchDescription({'name': 'Ataque', 'description': 'Meu texto'}), 'Meu texto', reason: 'o salvo vence o padrão');
    expect(branchDescription({'name': 'Fogo', 'description': '   '}), isNull, reason: 'vazio = sem resumo');
  });

  test("ramo com 'description' é salvo e lido; dados antigos sem ela continuam abrindo", () {
    final c = Character(id: 'p1', name: 'Ana', systemId: 's', skillTreeBranches: [
      {'id': 'r1', 'name': 'Fogo', 'color': _red, 'description': 'Chamas.'},
    ]);
    final back = Character.fromJson(c.toJson());
    expect(back.skillTreeBranches.single['description'], 'Chamas.');

    final old = Character.fromJson({
      'id': 'p2',
      'name': 'Velho',
      'systemId': 's',
      'skillTreeBranches': [
        {'id': 'r1', 'name': 'Ataque', 'color': _red},
      ],
    });
    expect(old.skillTreeBranches.single.containsKey('description'), isFalse);
    expect(branchDescription(old.skillTreeBranches.single), branchDefaultDescriptions['ataque']);
  });

  testWidgets('o "?" virou o botão "Códice" (ícone de livro) à direita do título', (tester) async {
    await _pump(tester);
    expect(find.byTooltip('Legenda'), findsNothing);
    expect(find.byIcon(Icons.help_outline), findsNothing);
    final button = _key('skill-tree-codex-button');
    expect(button, findsOneWidget);
    expect(find.descendant(of: button, matching: find.text('Codex')), findsOneWidget);
    expect(find.descendant(of: button, matching: find.byIcon(Icons.menu_book_outlined)), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('RAMOS: cor, nome e resumo (padrão para Ataque, salvo para Fogo)', (tester) async {
    await _pump(tester);
    await _openCodex(tester);
    final dialog = find.byType(TarotDialog);
    expect(find.descendant(of: dialog, matching: find.text('Codex')), findsOneWidget);
    expect(_key('codex-branches'), findsOneWidget);

    final attack = _key('codex-branch-r1');
    expect(tester.widget<Icon>(find.descendant(of: attack, matching: find.byIcon(Icons.circle))).color, const Color(_red));
    final attackName = tester.widget<Text>(find.descendant(of: attack, matching: find.text('Ataque')));
    expect(attackName.style?.color, const Color(_red));
    expect(attackName.style?.fontWeight, FontWeight.w500);
    expect(tester.widget<Text>(_key('codex-branch-description-r1')).data, branchDefaultDescriptions['ataque']);

    final fire = _key('codex-branch-r2');
    expect(tester.widget<Icon>(find.descendant(of: fire, matching: find.byIcon(Icons.circle))).color, const Color(_blue));
    expect(find.descendant(of: fire, matching: find.text('Fogo')), findsOneWidget);
    expect(tester.widget<Text>(_key('codex-branch-description-r2')).data, 'Chamas e calor.');
    await _finish(tester);
  });

  testWidgets('Defesa e Utilidade sem nada salvo usam o padrão; outro nome sem resumo não mostra texto', (tester) async {
    await _pump(tester, branches: [
      {'id': 'd', 'name': 'Defesa', 'color': _red},
      {'id': 'u', 'name': 'Utilidade', 'color': _blue},
      {'id': 'x', 'name': 'Sombras', 'color': _blue},
    ]);
    await _openCodex(tester);
    expect(tester.widget<Text>(_key('codex-branch-description-d')).data, branchDefaultDescriptions['defesa']);
    expect(tester.widget<Text>(_key('codex-branch-description-u')).data, branchDefaultDescriptions['utilidade']);
    expect(_key('codex-branch-x'), findsOneWidget);
    expect(_key('codex-branch-description-x'), findsNothing);
    await _finish(tester);
  });

  testWidgets('sem ramos: sem a seção RAMOS; ESTADOS sempre aparece', (tester) async {
    await _pump(tester, branches: const []);
    await _openCodex(tester);
    expect(_key('codex-branches'), findsNothing);
    expect(_key('codex-states'), findsOneWidget);
    await _finish(tester);

    await _pump(tester, treeBranches: false);
    await _openCodex(tester);
    expect(_key('codex-branches'), findsNothing, reason: 'sistema sem ramos');
    expect(_key('codex-states'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('ESTADOS: um mini-cartão por estado; sem "Progressão"; Aprimoramento só com tiers', (tester) async {
    await _pump(tester, ranks: true);
    await _openCodex(tester);
    final dialog = find.byType(TarotDialog);
    for (final id in ['unlocked', 'available', 'closed', 'level']) {
      expect(_key('codex-state-$id'), findsOneWidget, reason: id);
    }
    // 2.5.0: textos curtos novos dos estados e a caixa "Aprimoramento" com as
    // 3 linhas (no lugar da legenda "Talento → Façanha → Lenda").
    expect(find.descendant(of: _key('codex-state-level'), matching: find.textContaining('nível')), findsWidgets);
    expect(find.descendant(of: dialog, matching: find.text('Progressão: cima → baixo')), findsNothing);
    expect(find.descendant(of: dialog, matching: _key('codex-ranks')), findsOneWidget);
    for (final line in ['1º ponto: a habilidade como foi aprendida.', '2º ponto: a versão aprimorada.', '3º ponto: o máximo da habilidade.']) {
      expect(find.descendant(of: dialog, matching: find.text(line)), findsOneWidget, reason: line);
    }
    await tester.tap(find.byKey(const ValueKey('tarot-close')) /* 2.7.0: Fechar do TarotDialog */);
    await _settle(tester);
    expect(dialog, findsNothing);
    await _finish(tester);

    await _pump(tester, ranks: false);
    await _openCodex(tester);
    expect(_key('codex-ranks'), findsNothing);
    await _finish(tester);
  });

  testWidgets('sem estouro no topo e no Códice em 320 px com texto 2.0', (tester) async {
    final overflows = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.toString().contains('overflowed')) overflows.add(details.toString());
    };
    addTearDown(() => FlutterError.onError = previous);
    await _pump(tester, size: const Size(320, 900), textScale: 2.0);
    await _openCodex(tester);
    await tester.drag(_key('skill-tree-codex'), const Offset(0, -2000));
    await _settle(tester);
    FlutterError.onError = previous;
    expect(overflows, isEmpty, reason: overflows.join('\n'));
    await _finish(tester);
  });
}
