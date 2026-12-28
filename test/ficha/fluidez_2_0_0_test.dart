// 2.0.0 — fluidez das animações e transições (sem mudar o visual):
// D1) o movimento do personagem 2D só roda quando ele aparece;
// D2) páginas fora da tela com as animações pausadas (TickerMode), na ficha
//     (inclusive no modo dividido) e nas abas principais;
// D3) as linhas da Árvore só repintam quando algo desenhado muda.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:rpg_sheet_app/widgets/page_ticker_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState _state;

Character _sheet({bool show2d = true}) => Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'sys',
      resourceValues: {'Vida': 10, 'Energia': 5},
      resourceMaxValues: {'Vida': 10, 'Energia': 5},
      hiddenGeneralCards: ['skillTree', if (!show2d) 'combatCharacter'],
    );

Future<void> _pump(WidgetTester tester, {double width = 420, double height = 900, Widget? home, Character? sheet, Map<String, Object> prefs = const {}}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'theme_id': 'classic', ...prefs});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força'], resources: ['Vida', 'Energia']));
  _state.characters.add(sheet ?? _sheet());
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('classic', false), home: home ?? const CharacterScreen(characterId: 'p1')),
  ));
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

/// TickerMode da página [i] do PageView (montada, mesmo fora da tela).
bool _enabledInPage(WidgetTester tester, int i) {
  final page = find.byType(PageTickerMode, skipOffstage: false).evaluate().elementAt(i);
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

/// 2.18.0: o movimento do personagem 2D roda a ~30 quadros por segundo
/// (LowRateTicker): entre um quadro e outro não há quadro agendado, então
/// "continua animando" é o valor do movimento mudar com o tempo.
Future<bool> _characterMoving(WidgetTester tester, {Finder? within}) async {
  final boundary = find.byKey(const ValueKey('character-2d-boundary'), skipOffstage: false);
  final scope = within == null ? boundary : find.descendant(of: within, matching: boundary);
  final builder = find.descendant(of: scope.first, matching: find.byType(AnimatedBuilder), skipOffstage: false).first;
  final animation = tester.widget<AnimatedBuilder>(builder).listenable as Animation<double>;
  final before = animation.value;
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  return animation.value != before;
}

void main() {
  group('D1 — Em Cena (Ações) parada', () {
    testWidgets('sem o personagem 2D: nenhum frame agendado depois de assentar', (tester) async {
      await _pump(tester, sheet: _sheet(show2d: false));
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await _finish(tester);
    });

    testWidgets('com o personagem 2D na tela: continua animando', (tester) async {
      await _pump(tester);
      await _settle(tester);
      expect(await _characterMoving(tester), isTrue, reason: 'respiração do personagem');
      await _finish(tester);
    });
  });

  group('2.18.0 — "reduzir movimento" para o controlador do personagem', () {
    testWidgets('com "reduzir movimento", nenhum frame agendado (o personagem continua na tela)', (tester) async {
      await _pump(tester, prefs: {'reduce_animations': true});
      await _settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('character-2d-boundary')), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await _finish(tester);
    });
  });

  group('D2 — páginas fora da tela pausadas', () {
    testWidgets('ficha: a aba fora da tela fica com TickerMode desligado e sem frames; ao voltar, liga de novo', (tester) async {
      await _pump(tester);
      await _settle(tester);
      expect(_enabledInPage(tester, 0), isTrue, reason: 'Em Cena (atual)');
      expect(_enabledInPage(tester, 1), isFalse, reason: 'Status, montada ao lado, fora da tela');

      await tester.tap(find.text('Status'));
      await _settle(tester);
      expect(_enabledInPage(tester, 1), isTrue);
      expect(_enabledInPage(tester, 0), isFalse, reason: 'Em Cena fora da tela');
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse, reason: 'o personagem 2D fora da tela não pede frames');

      await tester.tap(find.text('Em Cena'));
      await _settle(tester);
      expect(_enabledInPage(tester, 0), isTrue);
      expect(await _characterMoving(tester), isTrue, reason: 'o personagem 2D volta a animar');
      await _finish(tester);
    });

    testWidgets('ficha: durante o arrasto entre abas, origem e destino ficam ligados', (tester) async {
      await _pump(tester);
      await _settle(tester);
      final gesture = await tester.startGesture(tester.getCenter(find.byType(PageView)));
      await gesture.moveBy(const Offset(-60, 0));
      await gesture.moveBy(const Offset(-100, 0));
      await tester.pump();
      expect(_enabledInPage(tester, 0), isTrue, reason: 'origem');
      expect(_enabledInPage(tester, 1), isTrue, reason: 'destino');
      await gesture.up();
      await _settle(tester);
      expect(_enabledInPage(tester, 0) != _enabledInPage(tester, 1), isTrue, reason: 'parado: só a página atual ligada');
      await _finish(tester);
    });

    testWidgets('modo dividido: o painel esquerdo fica sempre ligado', (tester) async {
      await _pump(tester, width: 1920, height: 1080);
      await _settle(tester);
      final left = find.byKey(const ValueKey('sheet-split-left'));
      expect(left, findsOneWidget);
      bool leftEnabled() => TickerMode.valuesOf(tester.element(find.descendant(of: left, matching: find.byKey(const ValueKey('em-cena-scroll'))))).enabled;
      expect(leftEnabled(), isTrue);
      await tester.tap(find.text('Inventário'));
      await _settle(tester);
      expect(leftEnabled(), isTrue);
      expect(await _characterMoving(tester, within: left), isTrue, reason: 'o personagem 2D do painel continua animando');
      await _finish(tester);
    });

    testWidgets('abas principais: só a atual ligada; trocar de aba troca', (tester) async {
      final controller = PageController();
      final index = ValueNotifier<int>(0);
      addTearDown(controller.dispose);
      addTearDown(index.dispose);
      await _pump(tester, home: MainTabsShell(controller: controller, index: index, pageBuilder: (role) => Center(child: Text('Página $role'))));
      await tester.pumpAndSettle();
      expect(_enabledInPage(tester, 0), isTrue);
      expect(_enabledInPage(tester, 1), isFalse);
      await tester.tap(find.text('Sistemas'));
      await tester.pumpAndSettle();
      expect(_enabledInPage(tester, 0), isFalse);
      expect(_enabledInPage(tester, 1), isTrue);
      await tester.tap(find.text('Fichas'));
      await tester.pumpAndSettle();
      expect(_enabledInPage(tester, 0), isTrue);
      expect(_enabledInPage(tester, 1), isFalse);
      await _finish(tester);
    });
  });

  // 2.0.7: a árvore por tier não desenha as linhas entre os nós; o teste do
  // shouldRepaint do pintor das linhas foi removido (autorizado).
  group('D3 — Árvore', () {
    testWidgets('cartões e o borrado dos bloqueados em camadas próprias (RepaintBoundary)', (tester) async {
      final g = SkillTreeTemplates.generate('Guardião', resources: ['Vida', 'Energia']);
      final c = _sheet()
        ..className = 'Guardião'
        ..skillTree = g.nodes
        ..skillTreeBranches = g.branches;
      await _pump(tester, width: 1400, home: const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), sheet: c);
      await _settle(tester);
      // 2.0.7: sem o pintor das linhas.
      expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_SkillTreePainter'), findsNothing);
      final cards = find.byWidgetPredicate((w) => w is RepaintBoundary && w.child.runtimeType.toString() == '_SkillNodeCard');
      expect(cards.evaluate().length, c.skillTree.length, reason: 'um RepaintBoundary por cartão');
      final blur = find.byType(ImageFiltered);
      expect(blur, findsWidgets, reason: 'nível 1: tiers acima ficam borrados');
      for (final element in blur.evaluate()) {
        final boundary = tester.widget<RepaintBoundary>(find.ancestor(of: find.byWidget(element.widget), matching: find.byType(RepaintBoundary)).first);
        expect(boundary.child, same(element.widget), reason: 'o borrado logo dentro do RepaintBoundary');
      }
      await _finish(tester);
    });
  });
}
