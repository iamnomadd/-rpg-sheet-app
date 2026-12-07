// 2.0.2 — abas pesadas e salto entre abas:
// 1) Árvore: o layout fica guardado; trocar de aba (mesmo com a página
//    montada de novo), desbloquear um nó ou mudar o nível não o recalcula;
//    mudar a largura ou o texto de um nó recalcula;
// 2) Inventário: a lista monta os cartões sob demanda (só os visíveis);
// 3) toque numa aba distante (2.0.3: sem o salto da 2.0.2): anima passando
//    pelas páginas do meio e termina na aba certa, na ficha e na tela inicial.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/error_reporter.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState _state;

Character _sheet({int items = 0}) {
  final tree = SkillTreeTemplates.generate('Guardião', resources: ['Vida', 'Energia']);
  return Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'sys',
    className: 'Guardião',
    resourceValues: {'Vida': 10, 'Energia': 5},
    resourceMaxValues: {'Vida': 10, 'Energia': 5},
    hiddenGeneralCards: ['skillTree', 'combatCharacter'],
    inventory: [for (var i = 0; i < items; i++) 'Item $i'],
    skillTree: tree.nodes,
    skillTreeBranches: tree.branches,
  );
}

Future<void> _pump(WidgetTester tester, {double width = 420, Widget? home, Character? sheet, bool reduce = true}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'theme_id': 'classic', 'reduce_animations': reduce});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força'], resources: ['Vida', 'Energia']));
  _state.characters.add(sheet ?? _sheet());
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('classic', false), home: home ?? const CharacterScreen(characterId: 'p1')),
  ));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  final cell = find.widgetWithText(AbyssTabCell, label).first;
  await tester.ensureVisible(cell);
  await tester.pump();
  await tester.tap(cell);
}

List<String> _tabLabels(WidgetTester tester) => tester.widgetList<AbyssTabCell>(find.byType(AbyssTabCell)).map((c) => c.label).toList();

String _selected(WidgetTester tester) => tester.widgetList<AbyssTabCell>(find.byType(AbyssTabCell)).firstWhere((c) => c.selected).label;

void main() {
  tearDown(() => ErrorReporter.currentScreen = null);

  group('Árvore — layout guardado', () {
    testWidgets('trocar de aba (ida e volta por uma aba distante) não recalcula o layout nem mede de novo', (tester) async {
      await _pump(tester);
      await _tapTab(tester, 'Árvore');
      await _settle(tester);
      expect(find.byType(SkillTreeScreen), findsOneWidget);
      final layouts = skillTreeLayoutComputations;
      final measures = skillTreeTextGrowthComputations;
      await _tapTab(tester, 'Em Cena');
      await _settle(tester);
      expect(find.byType(SkillTreeScreen, skipOffstage: false), findsNothing, reason: 'a Árvore saiu (página desmontada)');
      await _tapTab(tester, 'Árvore');
      await _settle(tester);
      expect(find.byType(SkillTreeScreen), findsOneWidget);
      expect(skillTreeLayoutComputations, layouts, reason: 'página montada de novo usa o layout guardado');
      expect(skillTreeTextGrowthComputations, measures, reason: 'nem mede os textos de novo');
      await _finish(tester);
    });

    testWidgets('desbloquear um nó ou mudar o nível não recalcula o layout', (tester) async {
      await _pump(tester, width: 1400, home: const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)));
      final layouts = skillTreeLayoutComputations;
      final c = _state.characters.single;
      final node = c.skillTree.firstWhere((n) => nodeRank(n) == 0 && nodeParentReady(c, n));
      setNodeRank(node, 1);
      await _state.updateCharacter(c);
      await _settle(tester);
      expect(nodeRank(node), 1);
      expect(skillTreeLayoutComputations, layouts, reason: 'desbloquear');
      c.level = c.level + 1;
      await _state.updateCharacter(c);
      await _settle(tester);
      expect(skillTreeLayoutComputations, layouts, reason: 'nível');
      await _finish(tester);
    });

    testWidgets('mudar a largura ou o texto de um nó recalcula', (tester) async {
      await _pump(tester, width: 1400, home: const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)));
      var layouts = skillTreeLayoutComputations;
      tester.view.physicalSize = const Size(1000, 800);
      await _settle(tester);
      expect(skillTreeLayoutComputations, greaterThan(layouts), reason: 'largura');

      layouts = skillTreeLayoutComputations;
      final measures = skillTreeTextGrowthComputations;
      final c = _state.characters.single;
      c.skillTree.first['name'] = List.filled(12, 'Palavra muito comprida').join(' ');
      await _state.updateCharacter(c);
      await _settle(tester);
      expect(skillTreeTextGrowthComputations, greaterThan(measures), reason: 'texto medido de novo');
      expect(skillTreeLayoutComputations, greaterThan(layouts), reason: 'texto maior: o cartão cresce');
      await _finish(tester);
    });
  });

  testWidgets('Inventário com muitos itens: lista sob demanda, só os visíveis montados', (tester) async {
    await _pump(tester, sheet: _sheet(items: 300));
    await _tapTab(tester, 'Inventário');
    await _settle(tester);
    final list = tester.widget<ListView>(find.ancestor(of: find.byKey(const ValueKey('items-counter')), matching: find.byType(ListView)).first);
    expect(list.childrenDelegate, isA<SliverChildBuilderDelegate>());
    expect(find.text('Item 0'), findsOneWidget);
    expect(find.text('Item 299', skipOffstage: false), findsNothing);
    final built = find.textContaining(RegExp(r'^Item \d+$'), skipOffstage: false).evaluate().length;
    expect(built, lessThan(40), reason: 'montados: $built de 300');
    expect(find.text('300/300'), findsOneWidget, reason: 'contador igual');
    await _finish(tester);
  });

  group('toque numa aba distante', () {
    testWidgets('ficha: a 3 de distância, anima passando pelas páginas do meio e termina na aba certa', (tester) async {
      await _pump(tester, reduce: false);
      final labels = _tabLabels(tester);
      final target = labels[3];
      final controller = tester.widget<PageView>(find.byType(PageView)).controller!;
      final pages = <double>[];
      void listen() => pages.add(controller.page!);
      controller.addListener(listen);
      await _tapTab(tester, target);
      await tester.pump();
      expect(_selected(tester), target, reason: 'marcada na hora');
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      controller.removeListener(listen);
      await _settle(tester);
      expect(pages, isNotEmpty);
      expect(pages.first, lessThan(1), reason: 'sem salto: começa perto da origem');
      for (final (from, to) in [(0.0, 1.0), (1.0, 2.0), (2.0, 3.0)]) {
        expect(pages.where((p) => p > from && p < to), isNotEmpty, reason: 'passa entre as páginas $from e $to: $pages');
      }
      expect(controller.page, 3);
      expect(_selected(tester), target);
      await _finish(tester);
    });

    testWidgets('ficha: aba vizinha continua animando da origem', (tester) async {
      await _pump(tester, reduce: false);
      final controller = tester.widget<PageView>(find.byType(PageView)).controller!;
      final pages = <double>[];
      void listen() => pages.add(controller.page!);
      controller.addListener(listen);
      await _tapTab(tester, _tabLabels(tester)[1]);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      controller.removeListener(listen);
      expect(pages.where((p) => p > 0 && p < 0.5), isNotEmpty, reason: 'sem pulo');
      expect(controller.page, 1);
      await _finish(tester);
    });

    testWidgets('ficha com "reduzir movimento": pula direto ao destino', (tester) async {
      await _pump(tester);
      final target = _tabLabels(tester)[3];
      await _tapTab(tester, target);
      await tester.pump();
      final controller = tester.widget<PageView>(find.byType(PageView)).controller!;
      expect(controller.page, 3);
      expect(_selected(tester), target);
      await _finish(tester);
    });

    testWidgets('tela inicial: a 2 de distância, anima passando pela página do meio e termina na aba certa', (tester) async {
      final controller = PageController();
      final index = ValueNotifier<int>(0);
      addTearDown(controller.dispose);
      addTearDown(index.dispose);
      await _pump(tester, reduce: false, home: MainTabsShell(controller: controller, index: index, pageBuilder: (role) => Center(child: Text('Página $role'))));
      final pages = <double>[];
      void listen() => pages.add(controller.page!);
      controller.addListener(listen);
      await tester.tap(find.text('Config.'));
      await tester.pump();
      expect(index.value, 2, reason: 'marcada na hora');
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      controller.removeListener(listen);
      expect(pages.first, lessThan(1), reason: 'sem salto: $pages');
      expect(pages.where((p) => p > 0 && p < 1), isNotEmpty, reason: '$pages');
      expect(pages.where((p) => p > 1 && p < 2), isNotEmpty, reason: '$pages');
      expect(controller.page, 2);
      expect(index.value, 2);
      await _finish(tester);
    });
  });
}
