// 1.3.88 — cartões dos pontos do Pirata: o nível do ponto (0 a 3) e o visual
// de Façanha/Lenda mesmo com o Aprimoramento desligado no sistema.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_attribute_art.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sistema com o Aprimoramento DESLIGADO. Sem ramos, os 4 pontos ficam lado a
/// lado (cartões compactos em telas estreitas).
RpgSystem _system({bool branches = false}) => RpgSystem(id: 'sys', name: 'S', resources: ['PV', 'PM'], treeRanks: false, treeBranches: branches);

Map<String, dynamic> _pv(List<Map<String, dynamic>> nodes) => nodes.firstWhere((n) => n['name'] == 'PV');

void main() {
  group('rótulos', () {
    test('ponto do Pirata: "Nv N" e "Nível N" com o nível do ponto (0 a 3)', () {
      final pv = _pv(SkillTreeTemplates.generate('Pirata', resources: const ['PV', 'PM']).nodes);
      for (var rank = 0; rank <= 3; rank++) {
        setNodeRank(pv, rank);
        expect(skillNodeCompactLabel(pv), 'Nv $rank');
        expect(skillNodeCardLabel(pv, 'x').split('\n').first, startsWith('Nível $rank • '));
        expect(nodeShownLevel(pv), rank);
      }
      expect(nodeStatBonusShort(pv), 'total +15 PV');
      setNodeRank(pv, 0);
      expect(nodeStatBonusShort(pv), isNull);
    });

    test('ponto de outra classe continua com a profundidade', () {
      final nodes = SkillTreeTemplates.forClass('Guerreiro');
      final deep = nodes.firstWhere((n) => n['level'] == 3);
      setNodeRank(deep, 2);
      expect(skillNodeCompactLabel(deep), 'Nv 3');
      expect(skillNodeCardLabel(deep, 'x'), startsWith('Nível 3 • '));
      expect(nodeStatBonusShort(deep), isNull);
    });
  });

  Future<Character> pumpTree(WidgetTester tester, {required int rank, double width = 320, double textScale = 1.0, bool branches = false, List<Map<String, dynamic>> extra = const []}) async {
    tester.view.physicalSize = Size(width, 2400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
    final state = AppState();
    await state.load();
    final system = _system(branches: branches);
    state.systems.insert(0, system);
    final generated = SkillTreeTemplates.generate('Pirata', resources: system.resources);
    final c = Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'sys',
      className: 'Pirata',
      resourceValues: {'PV': 20, 'PM': 4},
      resourceMaxValues: {'PV': 20, 'PM': 6},
      skillTree: [...generated.nodes, ...extra],
      skillTreeBranches: generated.branches,
    );
    setNodeRank(_pv(c.skillTree), rank);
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

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(Semantics)).first;

  for (var rank = 0; rank <= 3; rank++) {
    // 2.0.7: o cartão em linha usa a largura toda também em 320 px (o
    // "compacto" agora é o modo compacto do app); a linha do bônus é a
    // completa (autorizado).
    testWidgets('320 px, Aprimoramento desligado, PV no nível $rank: marcadores e o visual do tipo', (tester) async {
      final c = await pumpTree(tester, rank: rank);
      final pv = _pv(c.skillTree);
      final id = nodeId(pv);
      // 2.0.5: "Nv N" virou marcadores do aprimoramento (N preenchidos).
      final on = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('skill-node-rank-dot-$id-') && (w.key! as ValueKey<String>).value.endsWith('-on'));
      expect(find.descendant(of: card('PV'), matching: on), findsNWidgets(rank));
      // Selo e borda: Façanha (2) e Lenda (3); Talento e bloqueado, sem selo.
      expect(find.byKey(ValueKey('skill-node-tier-$id')), rank >= 2 ? findsOneWidget : findsNothing);
      if (rank == 2) expect(find.descendant(of: find.byKey(ValueKey('skill-node-tier-$id')), matching: find.text('Façanha')), findsOneWidget);
      expect(find.byKey(ValueKey('skill-node-lenda-$id')), rank == 3 ? findsOneWidget : findsNothing);
      // Linha do bônus.
      final bonus = find.byKey(ValueKey('skill-node-bonus-$id'));
      expect(tester.widget<Text>(bonus).data, nodeStatBonusLine(c, pv));
      if (rank > 0) expect(tester.widget<Text>(bonus).data, endsWith('total +${5 * rank} PV'));
      // Rótulo de acessibilidade com o nível do ponto.
      expect(find.bySemanticsLabel(RegExp('^PV, nível $rank, ')), findsOneWidget);
      await finish(tester);
    });
  }

  testWidgets('cartão normal: "Nível 3 • Desbloqueada", selo de Lenda e a linha do bônus', (tester) async {
    final c = await pumpTree(tester, rank: 3, width: 800, branches: true);
    final id = nodeId(_pv(c.skillTree));
    // 2.0.5: o texto "Nível N • Estado" saiu do cartão; lido no anúncio (Semantics).
    expect(find.bySemanticsLabel(RegExp('nível 3, Desbloqueada')), findsOneWidget);
    expect(find.textContaining('total +15 PV'), findsOneWidget);
    expect(find.byKey(ValueKey('skill-node-tier-$id')), findsOneWidget);
    expect(find.byKey(ValueKey('skill-node-lenda-$id')), findsOneWidget);
    // Os outros pontos (nível 0) mostram "Nível 0".
    expect(find.bySemanticsLabel(RegExp(', nível 0, ')), findsNWidgets(3));
    await finish(tester);
  });

  testWidgets('ponto de outra classe na mesma árvore: profundidade e sem selo (Aprimoramento desligado)', (tester) async {
    final guerreiro = SkillTreeTemplates.forClass('Guerreiro').take(2).map((n) => Map<String, dynamic>.from(n)).toList();
    setNodeRank(guerreiro[0], 2);
    final c = await pumpTree(tester, rank: 2, width: 800, branches: true, extra: guerreiro);
    final first = c.skillTree.firstWhere((n) => n['name'] == guerreiro[0]['name']);
    expect(nodeRank(first), 2);
    expect(find.byKey(ValueKey('skill-node-tier-${nodeId(first)}')), findsNothing);
    // 2.0.5: nível lido no anúncio do cartão (Semantics).
    expect(find.bySemanticsLabel(RegExp('^${RegExp.escape(nodeName(first))}, nível 1, ')), findsOneWidget);
    final second = c.skillTree.firstWhere((n) => n['name'] == guerreiro[1]['name']);
    expect(find.bySemanticsLabel(RegExp('^${RegExp.escape(nodeName(second))}, nível 2, ')), findsOneWidget);
    await finish(tester);
  });

  for (final scale in [1.15, 2.0]) {
    for (final rank in [0, 2, 3]) {
      testWidgets('sem estouro em 320 px, texto $scale, PV no nível $rank (compacto e com ramos)', (tester) async {
        final overflows = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          final text = details.toString();
          if (text.contains('overflowed')) {
            overflows.add(text);
          } else {
            previous?.call(details);
          }
        };
        addTearDown(() => FlutterError.onError = previous);
        await pumpTree(tester, rank: rank, textScale: scale);
        await finish(tester);
        await pumpTree(tester, rank: rank, textScale: scale, branches: true);
        await finish(tester);
        FlutterError.onError = previous;
        expect(overflows, isEmpty);
      });
    }
  }

  group('atributos Têmpera e Engenho (1.3.88)', () {
    test("'Têmpera' → touro; 'Engenho' e 'Engenharia' → polvo; sem pedaço de palavra", () {
      expect(abyssAttributeKind('Têmpera'), 'attr_strength');
      expect(abyssAttributeKind('TÊMPERA'), 'attr_strength');
      expect(abyssAttributeKind('Engenho'), 'attr_intelligence');
      expect(abyssAttributeKind('Engenharia'), 'attr_intelligence');
      expect(abyssAttributeKind('Temperatura'), abyssAttributeGeneric);
      expect(abyssAttributeKind('Engenhoca'), abyssAttributeGeneric);
      expect(abyssAttributeKind('Malícia'), 'attr_malice', reason: '1.3.89: Malícia ganhou o camaleão');
      expect(abyssAttributeArt('Têmpera'), 'assets/icons/attributes/attr_strength.webp');
      expect(abyssAttributeArt('Engenho'), 'assets/icons/attributes/attr_intelligence.webp');
    });
  });
}
