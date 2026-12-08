import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> node(String id, {String parent = '', int? level, bool unlocked = false}) => {
      'id': id,
      'name': 'Nó $id',
      'parentId': parent,
      if (level != null) 'level': level,
      'unlocked': unlocked,
    };

List<Map<String, dynamic>> chain(int n) => [for (var i = 0; i < n; i++) node('$i', parent: i == 0 ? '' : '${i - 1}', level: i + 1)];

// Para os testes de widget: sem nível (a fonte de teste é bem mais larga que a real).
List<Map<String, dynamic>> plainChain(int n) => [for (var i = 0; i < n; i++) node('$i', parent: i == 0 ? '' : '${i - 1}')];

List<Map<String, dynamic>> siblings(int n) => [node('root'), for (var i = 0; i < n; i++) node('s$i', parent: 'root')];

void expectInside(SkillTreeLayout layout, double width) {
  expect(layout.width, width);
  for (final entry in layout.positions.entries) {
    final p = entry.value;
    expect(p.dx, greaterThanOrEqualTo(0));
    expect(p.dx + layout.nodeWidth, lessThanOrEqualTo(width + 1e-9));
    expect(p.dy + layout.nodeHeights[entry.key]!, lessThanOrEqualTo(layout.height));
  }
}

void main() {
  // 2.0.7: a árvore virou uma lista por tier (um cartão por linha, na largura
  // toda); os testes das colunas e linhas do layout antigo foram trocados por
  // estes (autorizado).
  group('computeSkillTreeLayout', () {
    test('cadeia (um por tier) = 1 coluna, cartão na largura toda, um tier embaixo do outro', () {
      final layout = computeSkillTreeLayout(chain(5), 360);
      expect(layout.columns, 1);
      expect(layout.nodeWidth, 360 - 32);
      expect(layout.compact, isFalse);
      final xs = layout.positions.values.map((p) => p.dx).toSet();
      expect(xs, {16});
      final ys = [for (var i = 0; i < 5; i++) layout.positions['$i']!.dy];
      for (var i = 1; i < 5; i++) {
        expect(ys[i], greaterThan(ys[i - 1]));
      }
      expect([for (final h in layout.headers) h.tier], [1, 2, 3, 4, 5]);
      expectInside(layout, 360);
    });

    test('irmãos sem tier: um por linha, na ordem da lista, sem cabeçalho', () {
      final layout = computeSkillTreeLayout(siblings(5), 411);
      expect(layout.headers, isEmpty);
      final ids = ['root', for (var i = 0; i < 5; i++) 's$i'];
      for (var i = 1; i < ids.length; i++) {
        expect(layout.positions[ids[i]]!.dy, greaterThan(layout.positions[ids[i - 1]]!.dy + layout.nodeHeight - 1e-9));
        expect(layout.positions[ids[i]]!.dx, 16);
      }
      expectInside(layout, 411);
    });

    test('ordem dentro do tier = a ordem da lista (a tela passa os ramos na ordem da árvore)', () {
      final nodes = [node('b', level: 2), node('a', level: 1), node('c', level: 2), node('d', level: 1)];
      final layout = computeSkillTreeLayout(nodes, 360);
      final order = [...layout.positions.keys]..sort((x, y) => layout.positions[x]!.dy.compareTo(layout.positions[y]!.dy));
      expect(order, ['a', 'd', 'b', 'c']);
    });

    test('a altura a mais de cada cartão (texto) empurra só os de baixo', () {
      final nodes = [node('a', level: 1), node('b', level: 1)];
      final plain = computeSkillTreeLayout(nodes, 360);
      final grown = computeSkillTreeLayout(nodes, 360, extraHeightById: {'a': 20});
      expect(grown.nodeHeights['a'], plain.nodeHeights['a']! + 20);
      expect(grown.nodeHeights['b'], plain.nodeHeights['b']);
      expect(grown.positions['b']!.dy, plain.positions['b']!.dy + 20);
    });

    for (final width in [320.0, 360.0, 411.0, 1024.0]) {
      test('largura $width: nada sai da tela e o cartão ocupa a largura toda', () {
        for (final nodes in [chain(6), siblings(3), siblings(9), [for (var i = 0; i < 12; i++) node('x$i', level: i % 3 + 1)]]) {
          final layout = computeSkillTreeLayout(nodes, width);
          expectInside(layout, width);
          expect(layout.nodeWidth, width - 32);
        }
      });
    }

    test('árvore vazia, ciclo, pai inexistente e nó sem id não dão erro', () {
      final empty = computeSkillTreeLayout(const [], 360);
      expect(empty.positions, isEmpty);
      expect(empty.width, 360);
      final cycle = computeSkillTreeLayout([node('a', parent: 'b'), node('b', parent: 'a'), node('c', parent: 'nao-existe'), {'name': 'sem id'}], 360);
      expect(cycle.positions.keys, containsAll(['a', 'b', 'c']));
      expectInside(cycle, 360);
    });
  });

  group('tela da árvore', () {
    late AppState state;

    Character withTree(List<Map<String, dynamic>> tree) => Character(id: 'p1', name: 'Ana', systemId: 'sys', skillTree: tree);

    Future<void> pumpTree(WidgetTester tester, List<Map<String, dynamic>> tree, {double width = 360, Widget Function(Widget tree)? wrap}) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      state = AppState();
      state.characters.add(withTree(tree));
      const screen = SkillTreeScreen(characterId: 'p1', embedded: true);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(home: Scaffold(body: wrap == null ? screen : wrap(screen))),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('sem InteractiveViewer, rola na vertical até o último nó', (tester) async {
      await pumpTree(tester, plainChain(12));
      expect(find.byType(InteractiveViewer), findsNothing);
      // 2.1.0: o contador ficou só "N de M desbloqueada(s)" (pedido).
      expect(find.text('0 de 12 desbloqueada(s)'), findsOneWidget);
      expect(find.textContaining('role para ver toda a árvore'), findsNothing);
      final scroll = find.descendant(of: find.byKey(const ValueKey('skill-tree-scroll')), matching: find.byType(Scrollable)).first;
      expect(tester.widget<Scrollable>(scroll).axisDirection, AxisDirection.down);
      expect(find.text('Nó 11').hitTestable(), findsNothing);
      await tester.scrollUntilVisible(find.text('Nó 11').hitTestable(), 200, scrollable: scroll);
      expect(find.text('Nó 11').hitTestable(), findsOneWidget);
      // Nada passa da largura da tela.
      final card = tester.getRect(find.ancestor(of: find.text('Nó 11'), matching: find.byType(Material)).first);
      expect(card.left, greaterThanOrEqualTo(0));
      expect(card.right, lessThanOrEqualTo(360));
    });

    testWidgets('cartão compacto (4 colunas) sem cadeado; largo (1 coluna) com cadeado', (tester) async {
      await pumpTree(tester, [node('a'), node('b'), node('c'), node('d')]);
      expect(find.text('Nó a'), findsOneWidget);
      // 2.0.6: o cartão compacto também tem o "+ Disponível" (desbloqueia).
      expect(find.byTooltip('Desbloquear'), findsNWidgets(4));
      expect(find.bySemanticsLabel(RegExp('Nó a, Disponível')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await pumpTree(tester, plainChain(2));
      expect(find.byTooltip('Desbloquear'), findsOneWidget);
      expect(find.byTooltip('Requer pré-requisito'), findsOneWidget);
    });

    testWidgets('tocar num nó compacto abre a folha com Desbloquear', (tester) async {
      await pumpTree(tester, [node('a'), node('b'), node('c'), node('d')]);
      await tester.tap(find.text('Nó c'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Desbloquear'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Desbloquear'));
      await tester.pumpAndSettle();
      expect(state.characters.single.skillTree[2]['unlocked'], isTrue);
    });

    testWidgets('dentro de um PageView, o deslize horizontal sobre a árvore troca de página', (tester) async {
      final controller = PageController();
      addTearDown(controller.dispose);
      // Árvore larga (6 irmãos): antes, o arrastar da árvore ficava com o gesto.
      await pumpTree(tester, siblings(6), wrap: (tree) => PageView(controller: controller, children: [tree, const Center(child: Text('Outra aba'))]));
      await tester.timedDrag(find.text('Nó root'), const Offset(-250, 0), const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(controller.page, 1);
      expect(find.text('Outra aba'), findsOneWidget);
    });
  });

  testWidgets('na ficha: deslize horizontal sobre a árvore troca de aba', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    final state = AppState();
    state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', resources: ['Vida', 'Energia']));
    state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', skillTree: siblings(6)));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: const MaterialApp(home: CharacterScreen(characterId: 'p1')),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Árvore').first);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final before = tester.getTopLeft(find.text('Nó root')).dx;
    expect(before, greaterThanOrEqualTo(0));
    await tester.timedDrag(find.text('Nó root'), const Offset(-500, 0), const Duration(milliseconds: 800));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // A árvore saiu de cena para a esquerda: o PageView das abas trocou de aba.
    final after = find.text('Nó root', skipOffstage: false);
    expect(after.evaluate().isEmpty || tester.getTopLeft(after).dx < 0, isTrue);
    expect(find.byType(InteractiveViewer), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
