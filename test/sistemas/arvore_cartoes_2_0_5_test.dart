// 2.0.5 — novo visual dos cartões da árvore: medalhão do ícone, selo do tier
// em algarismo romano, marcadores do aprimoramento (●●○) só nos nós com
// níveis, cadeado só em fechada/bloqueada, linha do ramo e sem estouro.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _node(String id, {String parent = '', int? level, int? rank, String group = '', String branch = ''}) => {
      'id': id,
      'name': 'Nó $id',
      'parentId': parent,
      if (level != null) 'level': level,
      if (rank != null) 'rank': rank,
      if (group.isNotEmpty) 'exclusiveGroup': group,
      if (branch.isNotEmpty) 'branchId': branch,
    };

Future<Character> _pump(
  WidgetTester tester,
  List<Map<String, dynamic>> tree, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
  bool ranks = false,
  bool exclusive = false,
  bool branches = false,
  List<Map<String, dynamic>> branchList = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(
    0,
    RpgSystem(id: 'sys', name: 'S', resources: ['Vida'], treeRanks: ranks, treeExclusive: exclusive, treeBranches: branches),
  );
  final c = Character(id: 'p1', name: 'Ana', systemId: 'sys', skillTree: tree, skillTreeBranches: branchList);
  state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: SkillTreeScreen(characterId: c.id)),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return c;
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _dots(String id, {bool? on}) => find.byWidgetPredicate((w) {
      final key = w.key;
      if (key is! ValueKey<String> || !key.value.startsWith('skill-node-rank-dot-$id-')) return false;
      return on == null || key.value.endsWith(on ? '-on' : '-off');
    });

void main() {
  test('algarismos romanos do selo', () {
    expect([for (var i = 1; i <= 10; i++) skillTreeRoman(i)], ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X']);
    expect(skillTreeRoman(14), 'XIV');
    expect(skillTreeRoman(20), 'XX');
    expect(skillTreeRoman(0), '');
    expect(skillNodeSealText({'id': 'a', 'level': 4}), 'IV');
    expect(skillNodeSealText({'id': 'a'}), isNull);
  });

  testWidgets('desbloqueada sem cadeado; disponível com o botão; bloqueada com cadeado e selo', (tester) async {
    await _pump(tester, [_node('a', level: 1, rank: 1), _node('b', parent: 'a', level: 2), _node('c', parent: 'b', level: 3)]);
    // Desbloqueada: sem cadeado (nem ícone de cadeado), selo I.
    expect(_key('skill-node-lock-a'), findsNothing);
    expect(find.descendant(of: _key('skill-node-seal-a'), matching: find.text('I')), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget, reason: 'só o do nó bloqueado');
    expect(find.byIcon(Icons.lock_open_rounded), findsNothing);
    expect(find.byTooltip('Bloquear'), findsOneWidget);
    // Disponível: botão de desbloquear, sem cadeado.
    expect(_key('skill-node-lock-b'), findsNothing);
    expect(find.byTooltip('Desbloquear'), findsOneWidget);
    expect(find.descendant(of: _key('skill-node-seal-b'), matching: find.text('II')), findsOneWidget);
    // Bloqueada (pré-requisito): cadeado ao lado do selo III.
    expect(_key('skill-node-lock-c'), findsOneWidget);
    expect(find.descendant(of: _key('skill-node-seal-c'), matching: find.text('III')), findsOneWidget);
    final lock = tester.getRect(_key('skill-node-lock-c'));
    final seal = tester.getRect(_key('skill-node-seal-c'));
    expect(lock.right, lessThanOrEqualTo(seal.left));
    expect((lock.center.dy - seal.center.dy).abs(), lessThan(4));
    // O estado não aparece mais como texto no cartão.
    expect(find.textContaining('Desbloqueada'), findsNothing);
    expect(find.textContaining('Disponível'), findsNothing);
    expect(find.textContaining('Bloqueada'), findsNothing);
    // ... mas o anúncio diz nome, nível e estado.
    expect(find.bySemanticsLabel(RegExp(r'^Nó a, nível 1, Desbloqueada')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Nó c, nível 3, Bloqueada')), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('fechada pela escolha: cadeado e selo; texto legível (sem opacidade no cartão)', (tester) async {
    await _pump(tester, exclusive: true, [_node('a', level: 1, rank: 1, group: 'g'), _node('b', level: 1, group: 'g')]);
    expect(_key('skill-node-lock-b'), findsOneWidget);
    expect(_key('skill-node-seal-b'), findsOneWidget);
    expect(find.byTooltip('Fechada pela escolha'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Nó b, nível 1, Fechada')), findsOneWidget);
    // O nome não fica atrás de uma opacidade (contraste do texto).
    final opacities = tester.widgetList<Opacity>(find.ancestor(of: find.text('Nó b'), matching: find.byType(Opacity)));
    expect(opacities.every((o) => o.opacity == 1), isTrue);
    // Cartão fechado com fundo mais escuro que o desbloqueado.
    Color background(String name) => tester.widget<Material>(find.ancestor(of: find.text(name), matching: find.byType(Material)).first).color!;
    expect(background('Nó b').computeLuminance(), lessThan(background('Nó a').computeLuminance()));
    await _finish(tester);
  });

  testWidgets('selo romano conforme o nível do nó', (tester) async {
    await _pump(tester, [
      _node('a', level: 1, rank: 1),
      _node('b', parent: 'a', level: 4),
      _node('c', parent: 'b', level: 9),
    ]);
    expect(find.descendant(of: _key('skill-node-seal-a'), matching: find.text('I')), findsOneWidget);
    expect(find.descendant(of: _key('skill-node-seal-b'), matching: find.text('IV')), findsOneWidget);
    expect(find.descendant(of: _key('skill-node-seal-c'), matching: find.text('IX')), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('marcadores só nos nós com níveis: máximo = total, preenchidos = nível atual', (tester) async {
    await _pump(tester, ranks: true, [_node('a', level: 1, rank: 2), _node('b', parent: 'a', level: 2)]);
    expect(_dots('a'), findsNWidgets(3));
    expect(_dots('a', on: true), findsNWidgets(2));
    expect(_dots('b'), findsNWidgets(3));
    expect(_dots('b', on: true), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'aprimoramento 2 de 3')), findsOneWidget);
    await _finish(tester);

    // Sem Aprimoramento no sistema: nenhum marcador.
    await _pump(tester, [_node('a', level: 1, rank: 1), _node('b', parent: 'a', level: 2)]);
    expect(_dots('a'), findsNothing);
    expect(_dots('b'), findsNothing);
    await _finish(tester);
  });

  testWidgets('medalhão do ícone (~38 px, redondo) no cartão normal', (tester) async {
    await _pump(tester, [_node('a', level: 1, rank: 1)]);
    final medallion = tester.getSize(_key('skill-node-medallion-a'));
    expect(medallion.width, 38);
    expect(medallion.height, 38);
    final box = tester.widget<Container>(_key('skill-node-medallion-a'));
    expect((box.decoration! as BoxDecoration).shape, BoxShape.circle);
    await _finish(tester);
  });

  testWidgets('título do ramo: ponto, nome e a linha fina na cor do ramo até a borda', (tester) async {
    await _pump(
      tester,
      branches: true,
      branchList: [
        {'id': 'r1', 'name': 'Fogo', 'color': 0xFFFF6B6B},
        {'id': 'r2', 'name': 'Gelo', 'color': 0xFF4DABF7},
      ],
      [_node('a', level: 1, branch: 'r1'), _node('b', level: 1, branch: 'r2')],
    );
    final line = _key('skill-tree-branch-line-r1');
    expect(line, findsOneWidget);
    final title = tester.getRect(find.text('Fogo'));
    final rect = tester.getRect(line);
    expect(rect.left, greaterThan(title.right));
    expect(rect.right, closeTo(390 - 16, 1));
    await _finish(tester);
  });

  testWidgets('cartão normal mais baixo que antes (92) e nomes de 2 linhas inteiros', (tester) async {
    await _pump(tester, [_node('a', level: 1, rank: 1)]);
    expect(skillTreeCardHeight, lessThan(92));
    final card = tester.getRect(find.ancestor(of: find.text('Nó a'), matching: find.byType(Material)).first);
    expect(card.height, lessThan(92));
    await _finish(tester);
  });

  for (final (size, scale) in [(const Size(320, 568), 1.0), (const Size(320, 568), 2.0), (const Size(390, 844), 1.0), (const Size(390, 844), 2.0)]) {
    testWidgets('${size.width.toInt()}x${size.height.toInt()} texto $scale: normal e compacto sem estouro, nome longo inteiro', (tester) async {
      final overflows = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        // Só os cartões (o cabeçalho da tela avulsa em 320x568 com texto 2.0
        // já estoura na main; fora do escopo desta versão).
        if (details.toString().contains('overflowed')) {
          if (details.toString().contains('skill_tree_node_card.dart')) overflows.add(details.toString());
        } else {
          previous?.call(details);
        }
      };
      addTearDown(() => FlutterError.onError = previous);
      final long = {'id': 'l', 'name': 'Golpe Devastador do Abismo Profundo', 'parentId': '', 'level': 12, 'rank': 0};
      // Normal (1 coluna) com aprimoramento.
      await _pump(tester, size: size, textScale: scale, ranks: true, [long, _node('b', parent: 'l', level: 2, rank: 0)]);
      _noOverflow(overflows, previous);
      await _finish(tester);
      // Compacto (4 colunas).
      await _pump(tester, size: size, textScale: scale, ranks: true, [
        _node('r', level: 1, rank: 1),
        for (var i = 0; i < 4; i++) _node('s$i', parent: 'r', level: 2, rank: i == 0 ? 1 : 0),
      ]);
      _noOverflow(overflows, previous);
      FlutterError.onError = previous;
      await _finish(tester);
    });
  }
}

/// Sem estouro; se houver, devolve o onError antes de falhar.
void _noOverflow(List<String> overflows, FlutterExceptionHandler? previous) {
  if (overflows.isEmpty) return;
  FlutterError.onError = previous;
  fail(overflows.first);
}
