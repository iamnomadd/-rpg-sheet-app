// 1.3.103 — app responsivo: a ficha divide a tela em duas colunas a partir de
// 1100 px (painel esquerdo + barra de abas e páginas à direita), com
// divisória arrastável e preferência do aparelho; telas largas centralizam o
// conteúdo em 820 px; nada muda no celular.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/wide_layout.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/screens/settings/settings_screen.dart';
import 'package:rpg_sheet_app/screens/systems/systems_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState _state;

Character _sheet() => Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'sys',
      resourceValues: {'Vida': 10, 'Energia': 5},
      resourceMaxValues: {'Vida': 10, 'Energia': 5},
    );

Future<Character> _pump(WidgetTester tester, {double width = 1920, double height = 1080, Map<String, Object> prefs = const {}, Widget? home, double textScale = 1.0, Character? sheet}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, ...prefs});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força'], resources: ['Vida', 'Energia']));
  final c = sheet ?? _sheet();
  _state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: home ?? const CharacterScreen(characterId: 'p1')),
  ));
  await _settle(tester);
  return c;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

List<String> _barTabs(WidgetTester tester) => tester.widgetList<AbyssTabCell>(find.byType(AbyssTabCell)).map((c) => c.label).toList();

final _left = find.byKey(const ValueKey('sheet-split-left'));
final _right = find.byKey(const ValueKey('sheet-split-right'));
final _divider = find.byKey(const ValueKey('sheet-split-divider'));

double _ratio(WidgetTester tester) {
  final total = tester.getSize(find.byKey(const ValueKey('sheet-split'))).width - 12;
  return tester.getSize(_left).width / total;
}

Future<void> _chooseLeft(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(const ValueKey('split-left-selector')));
  await _settle(tester);
  await tester.tap(find.byKey(ValueKey('split-left-option-$id')));
  await _settle(tester);
}

/// Junta os estouros de layout (o resto segue para o tratador normal).
List<String> _collectOverflows() {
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
  return overflows;
}

void main() {
  testWidgets('1920x1080: duas colunas, Em Cena no painel e fora da barra; trocar a aba do painel devolve a antiga', (tester) async {
    await _pump(tester);
    expect(_left, findsOneWidget);
    expect(_right, findsOneWidget);
    expect(_divider, findsOneWidget);
    expect(find.byKey(const ValueKey('sheet-split-toggle')), findsOneWidget);
    expect(find.descendant(of: _left, matching: find.byKey(const ValueKey('em-cena-scroll'))), findsOneWidget);
    expect(find.byKey(const ValueKey('em-cena-scroll')), findsOneWidget, reason: 'uma instância só do Em Cena');
    expect(_barTabs(tester), isNot(contains('Em Cena')));
    expect(_barTabs(tester).first, 'Status');
    expect(find.descendant(of: _left, matching: find.text('Em Cena')), findsOneWidget, reason: 'o seletor mostra a aba do painel');
    expect(_ratio(tester), closeTo(kSheetSplitDefaultRatio, .01));

    await _chooseLeft(tester, 'inventory');
    expect(_barTabs(tester), contains('Em Cena'));
    expect(_barTabs(tester), isNot(contains('Inventário')));
    expect(find.descendant(of: _right, matching: find.text('Status')), findsWidgets, reason: 'a aba aberta à direita continua');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(kSheetSplitLeftTabKey), 'inventory');
    await _finish(tester);
  });

  testWidgets('mudar a vida no Em Cena (esquerda) atualiza o Status (direita) na hora', (tester) async {
    final c = await _pump(tester);
    expect(find.descendant(of: _right, matching: find.byKey(const ValueKey('resource-value-Vida'))), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('resource-value-Vida'))).data, '10 / 10');
    final minus = find.descendant(of: _left, matching: find.byTooltip('Diminuir')).first;
    await tester.ensureVisible(minus);
    await tester.tap(minus);
    await _settle(tester);
    expect(c.resourceValues['Vida'], 9);
    expect(tester.widget<Text>(find.byKey(const ValueKey('resource-value-Vida'))).data, '9 / 10');
    await _finish(tester);
  });

  testWidgets('divisória: arrastar fica entre 0.30 e 0.60; toque duplo volta a 0.42 e salva', (tester) async {
    await _pump(tester);
    await tester.drag(_divider, const Offset(-1500, 0));
    await _settle(tester);
    expect(_ratio(tester), closeTo(kSheetSplitMinRatio, .01));
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble(kSheetSplitRatioKey), closeTo(.30, .001));
    await tester.drag(_divider, const Offset(1500, 0));
    await _settle(tester);
    expect(_ratio(tester), closeTo(kSheetSplitMaxRatio, .01));
    final center = tester.getCenter(_divider);
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(center);
    await _settle(tester);
    expect(_ratio(tester), closeTo(.42, .01));
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble(kSheetSplitRatioKey), closeTo(.42, .001));
    expect(clampSheetSplitRatio(double.nan), kSheetSplitDefaultRatio);
    await _finish(tester);
  });

  testWidgets('"Tela única" desliga o modo dividido e a preferência fica salva', (tester) async {
    await _pump(tester);
    expect(find.byTooltip('Tela única'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sheet-split-toggle')));
    await _settle(tester);
    expect(_left, findsNothing);
    expect(_barTabs(tester), contains('Em Cena'));
    expect(find.byTooltip('Dividir tela'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(kSheetSplitModeKey), isFalse);
    await _finish(tester);

    // Reabrindo a ficha com a preferência salva: continua em tela única, com
    // cabeçalho, barra e conteúdo centralizados em 820.
    await _pump(tester, prefs: {kSheetSplitModeKey: false});
    expect(_left, findsNothing);
    expect(find.byKey(const ValueKey('sheet-split-toggle')), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('em-cena-scroll'))).width, lessThanOrEqualTo(kContentMaxWidth));
    await _finish(tester);
  });

  testWidgets('aba salva inválida no painel volta ao padrão (Em Cena)', (tester) async {
    await _pump(tester, prefs: {kSheetSplitLeftTabKey: 'naoExiste', kSheetSplitRatioKey: 5.0});
    expect(find.descendant(of: _left, matching: find.byKey(const ValueKey('em-cena-scroll'))), findsOneWidget);
    expect(_ratio(tester), closeTo(kSheetSplitMaxRatio, .01));
    await _finish(tester);
  });

  testWidgets('390x844: sem colunas, sem botão de dividir, barra de abas como hoje', (tester) async {
    await _pump(tester, width: 390, height: 844);
    expect(_left, findsNothing);
    expect(find.byKey(const ValueKey('sheet-split-toggle')), findsNothing);
    expect(find.byType(CenteredContent), findsNothing, reason: 'no celular a árvore de widgets não muda');
    expect(_barTabs(tester), ['Em Cena', 'Status', 'Habilidades', 'Inventário', 'Seções']);
    await _finish(tester);
  });

  for (final size in const [Size(320, 568), Size(844, 390), Size(820, 1180), Size(1280, 800), Size(1920, 1080), Size(2560, 1440)]) {
    testWidgets('ficha sem estouro em ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      final overflows = _collectOverflows();
      await _pump(tester, width: size.width, height: size.height);
      await _finish(tester);
      expect(overflows, isEmpty);
    });

    testWidgets('tela inicial sem estouro em ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      final overflows = _collectOverflows();
      final controller = PageController();
      final index = ValueNotifier<int>(0);
      addTearDown(controller.dispose);
      addTearDown(index.dispose);
      await _pump(tester, width: size.width, height: size.height, home: MainTabsShell(controller: controller, index: index, pageBuilder: _page));
      await _finish(tester);
      expect(overflows, isEmpty);
    });
  }

  testWidgets('320x568 com texto 1.3: ficha e tela inicial sem estouro', (tester) async {
    final overflows = _collectOverflows();
    await _pump(tester, width: 320, height: 568, textScale: 1.3);
    await _finish(tester);
    final controller = PageController();
    final index = ValueNotifier<int>(0);
    addTearDown(controller.dispose);
    addTearDown(index.dispose);
    await _pump(tester, width: 320, height: 568, textScale: 1.3, home: MainTabsShell(controller: controller, index: index, pageBuilder: _page));
    await _finish(tester);
    expect(overflows, isEmpty);
  });

  for (final (width, ratio) in const [(1100.0, .30), (1400.0, .42), (2560.0, .60)]) {
    testWidgets('Árvore no painel em ${width.toInt()} px (proporção $ratio): usa a largura da coluna, sem estouro', (tester) async {
      final overflows = _collectOverflows();
      final g = SkillTreeTemplates.generate('Guardião', resources: ['Vida', 'Energia']);
      final c = _sheet()
        ..className = 'Guardião'
        ..skillTree = g.nodes
        ..skillTreeBranches = g.branches;
      await _pump(tester, width: width, height: 900, sheet: c, prefs: {kSheetSplitLeftTabKey: 'skillTree', kSheetSplitRatioKey: ratio});
      expect(find.descendant(of: _left, matching: find.byType(SkillTreeScreen)), findsOneWidget);
      expect(_barTabs(tester), isNot(contains('Árvore')));
      final column = tester.getSize(_left).width;
      final tree = tester.getSize(find.byType(SkillTreeScreen)).width;
      expect(tree, closeTo(column > kTreeMaxWidth ? kTreeMaxWidth : column, 1));
      await _finish(tester);
      expect(overflows, isEmpty);
    });
  }

  // 2.17.0: no desktop, a tela inicial vai até 1200 px (kHomeDesktopMaxWidth).
  testWidgets('tela inicial em 1920: conteúdo com no máximo 1200 px; menu lateral no lugar da barra inferior (2.16.0)', (tester) async {
    final controller = PageController();
    final index = ValueNotifier<int>(0);
    addTearDown(controller.dispose);
    addTearDown(index.dispose);
    await _pump(tester, home: MainTabsShell(controller: controller, index: index, pageBuilder: _page));
    final body = find.descendant(of: find.byType(HomeScreen), matching: find.byType(CenteredContent));
    expect(body, findsWidgets);
    expect(tester.getSize(find.descendant(of: body.first, matching: find.byType(Column)).first).width, lessThanOrEqualTo(kHomeDesktopMaxWidth));
    // 2.16.0: no desktop (1100 px ou mais) os destinos ficam no menu lateral.
    final side = find.byKey(const ValueKey('main-side-menu'));
    expect(side, findsOneWidget);
    expect(tester.widget<Scaffold>(find.byType(Scaffold).first).bottomNavigationBar, isNull);
    final cells = find.descendant(of: side, matching: find.byType(AbyssTabCell));
    expect(cells, findsWidgets);
    expect(tester.widgetList(find.byType(AbyssTabCell)).length, tester.widgetList(cells).length);
    await _finish(tester);
  });
}

Widget _page(String role) => switch (role) {
      'characters' => const HomeScreen(),
      'systems' => const SystemsScreen(),
      _ => const SettingsScreen(),
    };
