// 1.3.102 — tiers das 8 classes liberados pelo nível do personagem: acima do
// nível, o cartão fica borrado com "Libera no nível N", não abre e não
// desbloqueia. Descer de nível não tira o que já foi desbloqueado.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _resources = ['Vida', 'Êxtase', 'Pacto'];

Character _sheet(String cls, {int level = 1, List<String> resources = _resources}) {
  final g = SkillTreeTemplates.generate(cls, resources: resources);
  final c = Character(id: 'p1', name: 'Ana', systemId: 'sys', className: cls, level: level, skillTree: g.nodes, skillTreeBranches: g.branches);
  syncUnlockedTreeAbilities(c);
  return c;
}

Map<String, dynamic> _node(Character c, String name) => c.skillTree.firstWhere((n) => n['name'] == name);

late AppState _state;

Future<void> _pump(WidgetTester tester, Character c, {Widget? home, List<String> resources = _resources, double width = 800, double height = 2400, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, RpgSystem(id: 'sys', name: 'Mar', resources: resources));
  _state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: home ?? const SkillTreeScreen(characterId: 'p1')),
  ));
  await _settle(tester);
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

Finder get _anyBlur => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('skill-node-blur-'));

/// Ids dos nós borrados agora.
Set<String> _blurred(WidgetTester tester) => {
      for (final w in tester.widgetList(_anyBlur)) (w.key! as ValueKey<String>).value.substring('skill-node-blur-'.length),
    };

const _t2 = ['template_guardiao_t2_ataque', 'template_guardiao_t2_defesa', 'template_guardiao_t2_utilidade'];
const _t3 = ['template_guardiao_t3_ataque', 'template_guardiao_t3_defesa', 'template_guardiao_t3_utilidade'];

void main() {
  test('regras: nodeClassTier e nodeLockedByLevel', () {
    final c = _sheet('Guardião');
    expect(nodeClassTier(_node(c, 'Investida')), 1);
    expect(nodeClassTier(_node(c, 'Muralha')), 2);
    expect(nodeClassTier(_node(c, 'Retaliação')), 3);
    expect(nodeLockedByLevel(c, _node(c, 'Investida')), isFalse);
    expect(nodeLockedByLevel(c, _node(c, 'Muralha')), isTrue);
    expect(nodeRaiseBlock(RpgSystem(id: 'sys', name: 'S'), c, _node(c, 'Muralha')), 'Libera no nível 2.');
    c.level = 2;
    expect(nodeLockedByLevel(c, _node(c, 'Muralha')), isFalse);
    expect(nodeLockedByLevel(c, _node(c, 'Retaliação')), isTrue);
    final paladino = SkillTreeTemplates.generate('Paladino').nodes.first;
    expect(nodeClassTier(paladino), isNull);
    expect(nodeLockedByLevel(c, paladino), isFalse);
  });

  testWidgets('nível 1: Início nítido; tier 2 e 3 borrados com "Libera no nível N", sem nome na Semantics; aumentar desabilitado; tocar só avisa', (tester) async {
    final c = _sheet('Guardião');
    await _pump(tester, c);
    expect(_blurred(tester), {..._t2, ..._t3});
    expect(find.text('Libera no nível 2'), findsNWidgets(3));
    expect(find.text('Libera no nível 3'), findsNWidgets(3));
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Habilidade bloqueada. Libera no nível 2'), findsNWidgets(3));
    expect(find.bySemanticsLabel('Habilidade bloqueada. Libera no nível 3'), findsNWidgets(3));
    for (final hidden in ['Muralha', 'Contra-golpe', 'Escolta', 'Retaliação', 'Último bastião', 'Segurar a linha']) {
      expect(find.bySemanticsLabel(RegExp(hidden)), findsNothing, reason: hidden);
    }
    expect(find.bySemanticsLabel(RegExp('Investida')), findsWidgets, reason: 'o Início continua legível');
    handle.dispose();
    for (final id in [..._t2, ..._t3]) {
      final buttons = find.descendant(of: find.byKey(ValueKey('skill-node-level-lock-$id')), matching: find.byType(IconButton));
      for (final b in tester.widgetList<IconButton>(buttons)) {
        expect(b.onPressed, isNull, reason: id);
      }
    }
    await tester.tap(find.byKey(const ValueKey('skill-node-level-lock-template_guardiao_t2_defesa')));
    await _settle(tester);
    expect(find.text('Libera no nível 2.'), findsOneWidget);
    expect(find.byKey(const ValueKey('node-primary-action')), findsNothing, reason: 'o detalhe não abre');
    expect(nodeRank(_node(c, 'Muralha')), 0);
    await _finish(tester);
  });

  testWidgets('nível 2: tier 2 liberado e desbloqueável; tier 3 borrado. Nível 3: tudo liberado', (tester) async {
    final c = _sheet('Guardião', level: 2);
    await _pump(tester, c);
    expect(_blurred(tester), {..._t3});
    await tester.tap(find.text('Muralha').first);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('node-primary-action')));
    await _settle(tester);
    expect(nodeRank(_node(c, 'Muralha')), 1);
    c.level = 3;
    await _state.updateCharacter(c);
    await _settle(tester);
    expect(_blurred(tester), isEmpty);
    await _finish(tester);
  });

  testWidgets('subir o nível pelo brasão libera o tier na hora', (tester) async {
    final c = _sheet('Guardião');
    await _pump(tester, c, home: const CharacterScreen(characterId: 'p1'), height: 3000);
    // A aba já está visível em 800 px (sem rolar o cabeçalho com o brasão).
    await tester.tap(find.text('Árvore').first);
    await _settle(tester);
    expect(_blurred(tester), {..._t2, ..._t3});
    await tester.tap(find.byKey(const ValueKey('level-crest')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('level-plus')));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await _settle(tester);
    expect(c.level, 2);
    expect(_blurred(tester), {..._t3});
    await _finish(tester);
  });

  testWidgets('descer de 3 para 1 com um tier 3 desbloqueado: ele continua desbloqueado, nítido e com a habilidade', (tester) async {
    final c = _sheet('Guardião', level: 3);
    final retaliacao = _node(c, 'Retaliação');
    setNodeRank(retaliacao, 1);
    syncNodeAbility(c, retaliacao);
    await _pump(tester, c);
    c.level = 1;
    await _state.updateCharacter(c);
    await _settle(tester);
    expect(nodeRank(retaliacao), 1);
    expect(c.abilities, contains('Retaliação'));
    final blurred = _blurred(tester);
    expect(blurred.contains('template_guardiao_t3_ataque'), isFalse, reason: 'o desbloqueado fica nítido');
    expect(blurred, containsAll(['template_guardiao_t3_defesa', 'template_guardiao_t3_utilidade', ..._t2]));
    expect(nodeLowerBlock(c, retaliacao), isNull, reason: 'pode ser bloqueado pelo jogador');
    await _finish(tester);
  });

  for (final (cls, resources) in [('Paladino', ['Vida', 'Energia']), ('Pirata', ['Vida', 'Energia'])]) {
    testWidgets('$cls no nível 1: nenhum cartão borrado', (tester) async {
      await _pump(tester, _sheet(cls, resources: resources), resources: resources);
      expect(find.byType(Card).evaluate().isNotEmpty || find.text('Árvore de Habilidades').evaluate().isNotEmpty, isTrue);
      expect(_anyBlur, findsNothing);
      expect(find.textContaining('Libera no nível'), findsNothing);
      await _finish(tester);
    });
  }

  testWidgets('320 px com texto 2.0 e cartões borrados: sem estouro', (tester) async {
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
    await _pump(tester, _sheet('Caçador'), width: 320, height: 4000, textScale: 2.0);
    expect(_anyBlur, findsNWidgets(6));
    await _finish(tester);
    FlutterError.onError = previous;
    expect(overflows, isEmpty);
  });
}
