// 2.0.1 — troca de abas sem travadinha:
// 1) trocar de aba (toque ou arrasto) só reconstrói a barra; as páginas que
//    não mudam não rodam o build de novo;
// 2) fora da tela, as páginas da ficha continuam com as animações pausadas;
// 3) tela inicial: as páginas das abas principais ficam vivas (voltar a uma
//    aba já visitada não chama initState de novo). Na ficha não: o
//    NestedScrollView rola junto todas as páginas montadas.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/error_reporter.dart';
import 'package:rpg_sheet_app/widgets/page_ticker_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pageTypes = {'_GeneralTab', '_AttributesResourcesTab', '_CharacterItemsTab', '_SectionsTab'};

/// Builds por tipo de página.
final _builds = <String, int>{};

void _countBuilds() {
  final previous = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    final name = element.widget.runtimeType.toString();
    if (_pageTypes.contains(name)) {
      _builds[name] = (_builds[name] ?? 0) + 1;
    }
    previous?.call(element, builtOnce);
  };
  addTearDown(() => debugOnRebuildDirtyWidget = previous);
}

void _resetCounts() => _builds.clear();

Future<void> _pump(WidgetTester tester, {Widget? home}) async {
  tester.view.physicalSize = const Size(420, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'theme_id': 'classic', 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força', 'Agilidade', 'Vigor', 'Mente'], resources: ['Vida', 'Energia']));
  state.characters.add(Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'sys',
    resourceValues: {'Vida': 10, 'Energia': 5},
    resourceMaxValues: {'Vida': 10, 'Energia': 5},
    inventory: [for (var i = 0; i < 40; i++) 'Item $i'],
  ));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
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

/// TickerMode da página de índice [i] do PageView (montada, mesmo fora da tela).
bool _enabledInPage(WidgetTester tester, int i) {
  final page = find.byType(PageTickerMode, skipOffstage: false).evaluate().firstWhere((e) => (e.widget as PageTickerMode).index == i);
  TickerMode? found;
  void visit(Element element) {
    if (found != null) return;
    if (element.widget is TickerMode) {
      found = element.widget as TickerMode;
      return;
    }
    element.visitChildren(visit);
  }
  page.visitChildren(visit);
  return found!.enabled;
}

/// Toca na aba [label] da barra (rolando a barra até ela antes, se preciso).
Future<void> _tapTab(WidgetTester tester, String label) async {
  final cell = find.text(label).first;
  await tester.ensureVisible(cell);
  await tester.pump();
  await tester.tap(cell);
}

bool _selected(WidgetTester tester, String label) => tester
    .widgetList<StatelessWidget>(find.byWidgetPredicate((w) => w.runtimeType.toString() == 'AbyssTabCell'))
    .any((w) => (w as dynamic).label == label && (w as dynamic).selected == true);

void main() {
  tearDown(() => ErrorReporter.currentScreen = null);

  group('ficha', () {
    testWidgets('toque: as páginas que não mudam não rodam o build de novo; a barra marca a aba', (tester) async {
      _countBuilds();
      await _pump(tester);
      _resetCounts();
      await _tapTab(tester, 'Status');
      await _settle(tester);
      expect(_selected(tester, 'Status'), isTrue);
      expect(ErrorReporter.currentScreen, 'ficha/attributesResources');
      expect(_builds['_GeneralTab'] ?? 0, 0, reason: 'Em Cena (origem) não reconstrói');
      expect(_builds['_AttributesResourcesTab'] ?? 0, 0, reason: 'Status já estava montada ao lado');

      _resetCounts();
      await _tapTab(tester, 'Em Cena');
      await _settle(tester);
      expect(_selected(tester, 'Em Cena'), isTrue);
      expect(_builds['_GeneralTab'] ?? 0, 0);
      expect(_builds['_AttributesResourcesTab'] ?? 0, 0);
      await _finish(tester);
    });

    testWidgets('arrasto: as páginas que não mudam não rodam o build de novo', (tester) async {
      _countBuilds();
      await _pump(tester);
      _resetCounts();
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
      await _settle(tester);
      expect(_selected(tester, 'Status'), isTrue);
      expect(_builds['_GeneralTab'] ?? 0, 0);
      expect(_builds['_AttributesResourcesTab'] ?? 0, 0);
      await _finish(tester);
    });

    testWidgets('fora da tela: TickerMode desligado; ao voltar, ligado', (tester) async {
      await _pump(tester);
      expect(_enabledInPage(tester, 0), isTrue);
      await _tapTab(tester, 'Inventário');
      await _settle(tester);
      expect(_enabledInPage(tester, 3), isTrue, reason: 'Inventário (atual)');
      expect(_enabledInPage(tester, 2), isFalse, reason: 'vizinha montada, fora da tela');
      await _tapTab(tester, 'Em Cena');
      await _settle(tester);
      expect(_enabledInPage(tester, 0), isTrue);
      expect(_enabledInPage(tester, 1), isFalse, reason: 'vizinha montada, fora da tela');
      await _finish(tester);
    });
  });

  testWidgets('tela inicial: as páginas das abas principais continuam vivas ao trocar', (tester) async {
    final inits = <String, int>{};
    final controller = PageController();
    final index = ValueNotifier<int>(0);
    addTearDown(controller.dispose);
    addTearDown(index.dispose);
    await _pump(
      tester,
      home: MainTabsShell(controller: controller, index: index, pageBuilder: (role) => _CountedPage(role: role, inits: inits)),
    );
    await tester.pumpAndSettle();
    for (final label in ['Sistemas', 'Config.', 'Fichas', 'Sistemas', 'Fichas', 'Config.']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(inits, {'characters': 1, 'systems': 1, 'settings': 1}, reason: 'cada página montada uma vez só');
    expect(_enabledInPage(tester, 2), isTrue);
    expect(_enabledInPage(tester, 0), isFalse);
    await _finish(tester);
  });
}

class _CountedPage extends StatefulWidget {
  final String role;
  final Map<String, int> inits;

  const _CountedPage({required this.role, required this.inits});

  @override
  State<_CountedPage> createState() => _CountedPageState();
}

class _CountedPageState extends State<_CountedPage> {
  @override
  void initState() {
    super.initState();
    widget.inits[widget.role] = (widget.inits[widget.role] ?? 0) + 1;
  }

  @override
  Widget build(BuildContext context) => Center(child: Text('Página ${widget.role}'));
}
