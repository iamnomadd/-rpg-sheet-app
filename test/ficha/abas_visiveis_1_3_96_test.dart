// 1.3.96 — abas que não se aplicam ficam escondidas (Perícias sem perícias;
// Árvore sem árvore, sem modelo de classe e sem opções de árvore no sistema)
// e voltam sozinhas; a ordem salva é preservada.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState _state;

Future<Character> _pump(WidgetTester tester, Character c, {List<RpgSystem> systems = const [], bool reduceMotion = true}) async {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': reduceMotion});
  _state = AppState();
  await _state.load();
  for (final system in systems) {
    _state.systems.insert(0, system);
  }
  _state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: CharacterScreen(characterId: c.id)),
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

List<String> _tabs(WidgetTester tester) => tester.widgetList<AbyssTabCell>(find.byType(AbyssTabCell)).map((c) => c.label).toList();

List<String> _selected(WidgetTester tester) => tester.widgetList<AbyssTabCell>(find.byType(AbyssTabCell)).where((c) => c.selected).map((c) => c.label).toList();

PageController _pages(WidgetTester tester) => tester.widget<PageView>(find.byWidgetPredicate((w) => w is PageView && w.key is ValueKey<String>)).controller!;

Future<void> _tapTab(WidgetTester tester, String label) async {
  final cell = find.ancestor(of: find.descendant(of: find.byType(AbyssTabCell), matching: find.text(label)), matching: find.byType(AbyssTabCell)).first;
  await tester.ensureVisible(cell);
  await tester.tap(cell);
}

RpgSystem _plain({bool ranks = false, List<String> skills = const []}) => RpgSystem(id: 'sys', name: 'S', attributes: ['Força'], resources: ['Vida'], skills: skills, treeRanks: ranks);

void main() {
  testWidgets('Sistema Padrão (sem perícias): sem Perícias; sem árvore, classe sem modelo e sistema sem opções: sem Árvore', (tester) async {
    await _pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'generic', className: 'Bardo'));
    expect(_tabs(tester), ['Em Cena', 'Status', 'Habilidades', 'Inventário', 'Seções']);
    await _finish(tester);
  });

  testWidgets('sistema com perícias: com Perícias', (tester) async {
    await _pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'sys'), systems: [_plain(skills: ['Atletismo'])]);
    expect(_tabs(tester), contains('Perícias'));
    expect(_tabs(tester), isNot(contains('Árvore')));
    await _finish(tester);
  });

  test('regra: perícia própria da ficha também mostra Perícias; nós, modelo de classe ou opção de árvore mostram Árvore', () {
    final system = _plain();
    expect(characterTabApplies('skills', Character(id: 'a', name: 'A'), system), isFalse);
    expect(characterTabApplies('skills', Character(id: 'a', name: 'A', skills: ['Furtividade']), system), isTrue);
    expect(characterTabApplies('skillTree', Character(id: 'a', name: 'A'), system), isFalse);
    expect(characterTabApplies('skillTree', Character(id: 'a', name: 'A', skillTree: [{'id': 'n', 'name': 'N'}]), system), isTrue);
    expect(characterTabApplies('skillTree', Character(id: 'a', name: 'A', className: 'Pirata'), system), isTrue);
    for (final on in [
      RpgSystem(id: 's', name: 'S', treeBranches: true),
      RpgSystem(id: 's', name: 'S', treeRanks: true),
      RpgSystem(id: 's', name: 'S', treeExclusive: true),
      RpgSystem(id: 's', name: 'S', treeAttributeRequirement: true),
    ]) {
      expect(characterTabApplies('skillTree', Character(id: 'a', name: 'A'), on), isTrue);
    }
    // 1.3.101: a ligação com habilidades vale sempre; treeAbilityLink não
    // mostra mais a aba sozinho.
    expect(characterTabApplies('skillTree', Character(id: 'a', name: 'A'), RpgSystem(id: 's', name: 'S', treeAbilityLink: true)), isFalse);
    for (final id in ['general', 'attributesResources', 'abilities', 'inventory', 'sections']) {
      expect(characterTabApplies(id, Character(id: 'a', name: 'A'), system), isTrue, reason: id);
    }
  });

  testWidgets('trocar a classe para "Pirata" faz a Árvore aparecer, com a árvore gerada', (tester) async {
    final c = await _pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'generic'));
    expect(_tabs(tester), isNot(contains('Árvore')));
    await tester.tap(find.byTooltip('Editar dados'));
    await _settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Classe'), 'Pirata');
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await _settle(tester);
    expect(c.skillTree, isNotEmpty);
    expect(_tabs(tester), contains('Árvore'));
    await _finish(tester);
  });

  testWidgets('ligar uma opção de árvore no sistema faz a Árvore aparecer (sem reabrir)', (tester) async {
    await _pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'sys'), systems: [_plain()]);
    expect(_tabs(tester), isNot(contains('Árvore')));
    await _state.updateSystem(_plain(ranks: true));
    await _settle(tester);
    expect(_tabs(tester), contains('Árvore'));
    await _finish(tester);
  });

  testWidgets('ordem personalizada preservada: a escondida mantém a posição e volta no lugar', (tester) async {
    const custom = ['sections', 'skills', 'general', 'attributesResources', 'skillTree', 'abilities', 'inventory'];
    final c = await _pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'sys', sheetTabOrder: [...custom]), systems: [_plain()]);
    expect(_tabs(tester), ['Seções', 'Em Cena', 'Status', 'Habilidades', 'Inventário']);
    expect(c.sheetTabOrder, custom, reason: 'a ordem salva não perde as escondidas');
    c.className = 'Paladino';
    await _state.updateCharacter(c);
    await _settle(tester);
    expect(_tabs(tester), ['Seções', 'Em Cena', 'Status', 'Árvore', 'Habilidades', 'Inventário']);
    expect(c.sheetTabOrder, custom);
    await _finish(tester);
  });

  testWidgets('aba aberta que fica escondida: abre a primeira visível; a aberta visível continua a mesma', (tester) async {
    final c = await _pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'sys', className: 'Paladino'), systems: [_plain()]);
    await _tapTab(tester, 'Inventário');
    await _settle(tester);
    expect(_selected(tester), ['Inventário']);
    // Some a Árvore (antes do Inventário): o Inventário continua aberto.
    c.className = 'Bardo';
    await _state.updateCharacter(c);
    await _settle(tester);
    expect(_tabs(tester), isNot(contains('Árvore')));
    expect(_selected(tester), ['Inventário']);
    expect(_tabs(tester)[_pages(tester).page!.round()], 'Inventário');
    // Agora abre a Árvore e ela some: abre a primeira visível.
    c.className = 'Paladino';
    await _state.updateCharacter(c);
    await _settle(tester);
    await _tapTab(tester, 'Árvore');
    await _settle(tester);
    expect(_selected(tester), ['Árvore']);
    c.className = 'Bardo';
    await _state.updateCharacter(c);
    await _settle(tester);
    expect(_selected(tester), ['Em Cena']);
    expect(_pages(tester).page, 0);
    expect(tester.takeException(), isNull);
    await _finish(tester);
  });

  testWidgets('com abas escondidas, tocar numa aba distante anima uma vez só (só o destino marcado)', (tester) async {
    await _pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'generic'), reduceMotion: false);
    final tabs = _tabs(tester);
    expect(tabs.length, 5);
    await _tapTab(tester, tabs.last);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_selected(tester), [tabs.last], reason: 'quadro $i');
    }
    await _settle(tester);
    expect(_pages(tester).page, tabs.length - 1);
    await _finish(tester);
  });
}
