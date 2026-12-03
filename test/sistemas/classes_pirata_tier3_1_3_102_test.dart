// 1.3.102 — tier 3 das 8 classes do RPG pirata, ajustes de texto do tier
// 1/2, passiva do Líder e o botão "Atualizar árvore".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _resources = ['Vida', 'Êxtase', 'Pacto'];

const _tier3 = <String, List<String>>{
  'guardiao': ['Retaliação', 'Último bastião', 'Segurar a linha'],
  'engenheiro': ['Sobrecarga', 'Blindagem', 'Mecanismo'],
  'trapaceiro': ['Facas no ar', 'Isca', 'Disfarce'],
  'arauto': ['Tiro de sorte', 'Por um fio', 'Sinal dos céus'],
  'colosso': ['Terremoto', 'Tempestade viva', 'Carregar'],
  'brigao': ['Fúria de taverna', 'Queixo de ferro', 'Desafio'],
  'cacador': ['Na mira', 'Antecipar', 'Leitura completa'],
  'lider': ['Fogo concentrado', 'Cerrar fileiras', 'Plano de ação'],
};

Character _sheet(String cls, {int level = 3}) {
  final g = SkillTreeTemplates.generate(cls, resources: _resources);
  final c = Character(id: 'p1', name: 'Ana', systemId: 'sys', className: cls, level: level, skillTree: g.nodes, skillTreeBranches: g.branches);
  syncUnlockedTreeAbilities(c);
  return c;
}

Map<String, dynamic> _node(Character c, String name) => c.skillTree.firstWhere((n) => n['name'] == name);

Map<String, dynamic> _ability(String cls, String name) =>
    Map<String, dynamic>.from(SkillTreeTemplates.generate(cls, resources: _resources).nodes.firstWhere((n) => n['name'] == name)['ability'] as Map);

String _description(String cls, String name) => SkillTreeTemplates.generate(cls, resources: _resources).nodes.firstWhere((n) => n['name'] == name)['description'] as String;

late AppState _state;

Future<void> _pump(WidgetTester tester, Character c, {double width = 800, double height = 2400, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, RpgSystem(id: 'sys', name: 'Mar', resources: _resources));
  _state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SkillTreeScreen(characterId: 'p1')),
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

Future<void> _primary(WidgetTester tester, String name) async {
  await tester.tap(find.text(name).first);
  await _settle(tester);
  await tester.tap(find.byKey(const ValueKey('node-primary-action')));
  await _settle(tester);
}

void main() {
  group('estrutura com o tier 3', () {
    for (final entry in _tier3.entries) {
      test('${entry.key}: 4 ramos e 8 nós; tier 3 no grupo tier3, profundidade 3', () {
        final g = SkillTreeTemplates.generate(entry.key, resources: _resources);
        expect(g.branches.map((b) => b['name']), ['Início', 'Ataque', 'Defesa', 'Utilidade']);
        expect(g.nodes, hasLength(8));
        final t3 = g.nodes.skip(5).toList();
        expect(t3.map((n) => n['name']), entry.value);
        expect(t3.map((n) => n['id']), [for (final s in ['ataque', 'defesa', 'utilidade']) 'template_${entry.key}_t3_$s']);
        expect(t3.map((n) => n['branchId']), [for (final s in ['ataque', 'defesa', 'utilidade']) 'template_${entry.key}_ramo_$s']);
        for (final n in t3) {
          expect(nodeGroup(n), 'tier3');
          expect(n['level'], 3);
          expect(n['parentId'], '');
          expect(nodeRank(n), 0);
          expect(n['classTree'], isTrue);
          expect(n['addToAbilities'], isTrue);
          final a = n['ability'] as Map;
          expect([a['category'], a['cost'], a['resource'], a['damage']], ['Habilidade', 1, 'Êxtase', '']);
          expect(nodeClassTier(n), 3);
        }
      });
    }

    test('Guardião, tier 3 completo (textos e durações)', () {
      final g = SkillTreeTemplates.generate('Guardião', resources: _resources).nodes.skip(5).toList();
      expect([for (final n in g) n['description']], [
        'Até o fim da rodada, você ataca (sem gastar ação) quem atacar um aliado ao seu lado.',
        '1x por luta, quando você ou um aliado ao lado cairia a 0 PV, ele fica com 1 PV.',
        'Segura uma porta, ponte ou passagem; enquanto você não se mover, ninguém passa sem vencer você num teste de Têmpera.',
      ]);
      expect([for (final n in g) [n['ability']['durationType'], n['ability']['turns']]], [
        ['turns', '1'],
        ['instant', ''],
        ['', ''],
      ]);
    });

    test('Arauto, tier 3 completo, sem "Vale em combate e em testes, sem rolar."', () {
      final g = SkillTreeTemplates.generate('Arauto', resources: _resources).nodes.skip(5).toList();
      expect([for (final n in g) n['description']], [
        'Se o próximo ataque acertar, a arma desperta sem gastar Pacto. Se errar, perde o Êxtase.',
        '1x por luta, um golpe que acertaria você ou um aliado vira falha.',
        'Faz uma pergunta de sim ou não ao mestre sobre o que vai acontecer (resposta verdadeira, talvez enigmática), ou o grupo rola a sorte de novo.',
      ]);
      expect([for (final n in g) n['ability']['durationType']], ['', 'instant', 'instant']);
      for (final n in g) {
        expect(n['description'], isNot(contains('Vale em combate')));
      }
    });

    test('textos e durações citados (Isca, Retaliação, Cerrar fileiras, Sobrecarga, Mecanismo)', () {
      expect(_description('Trapaceiro', 'Isca'), '1x por luta, o próximo ataque contra você acerta uma isca.');
      expect(_ability('Trapaceiro', 'Isca')['durationType'], '');
      expect(_description('Guardião', 'Retaliação'), 'Até o fim da rodada, você ataca (sem gastar ação) quem atacar um aliado ao seu lado.');
      expect([_ability('Guardião', 'Retaliação')['durationType'], _ability('Guardião', 'Retaliação')['turns']], ['turns', '1']);
      expect([_ability('Líder', 'Cerrar fileiras')['durationType'], _ability('Líder', 'Cerrar fileiras')['turns']], ['turns', '2']);
      expect(_ability('Engenheiro', 'Sobrecarga')['durationType'], '');
      expect(_ability('Engenheiro', 'Mecanismo')['durationType'], 'instant');
    });

    test('textos novos: Muralha, Filho da tormenta e passiva do Líder', () {
      expect(_description('Guardião', 'Muralha'), 'Até seu próximo turno, você não se move e os aliados ao seu lado recebem −2 de dano.');
      expect(_description('Colosso', 'Filho da tormenta'), 'Especialidade de Têmpera + Engenho. Ignora as penalidades de clima, não pode ser derrubado nem empurrado e recebe −1 de dano do ambiente.');
      expect(_description('Líder', 'Pau para toda obra'), 'Especialidade versátil. 1x por cena, rola qualquer teste com o seu melhor atributo.');
      expect(_description('Guardião', 'Escudo do irmão'), startsWith('Especialidade de Têmpera. '));
    });
  });

  testWidgets('tier 2 não fecha o tier 3 e vice-versa; desbloquear no tier 3 fecha os outros dois e cria a habilidade', (tester) async {
    final c = _sheet('Guardião');
    await _pump(tester, c);
    final system = _state.systems.firstWhere((s) => s.id == 'sys');
    await _primary(tester, 'Muralha');
    for (final name in ['Retaliação', 'Último bastião', 'Segurar a linha']) {
      expect(nodeRaiseBlock(system, c, _node(c, name)), isNull, reason: name);
    }
    await _primary(tester, 'Retaliação');
    expect(nodeRank(_node(c, 'Retaliação')), 1);
    final d = c.abilityDetails['Retaliação']!;
    expect([d['cost'], d['resource'], d['durationType'], d['turns'], d['fromTree']], [1, 'Êxtase', 'turns', '1', 'template_guardiao_t3_ataque']);
    for (final name in ['Último bastião', 'Segurar a linha']) {
      expect(nodeRaiseBlock(system, c, _node(c, name)), 'Fechado pela escolha: Retaliação', reason: name);
    }
    // O tier 2 continua como estava (só Muralha escolhida).
    expect(nodeRank(_node(c, 'Muralha')), 1);
    expect(nodeRaiseBlock(system, c, _node(c, 'Contra-golpe')), 'Fechado pela escolha: Muralha');
    await _finish(tester);
  });

  group('"Atualizar árvore"', () {
    Character oldTree() {
      final c = _sheet('Guardião');
      c.skillTree.removeWhere((n) => nodeGroup(n) == 'tier3');
      setNodeRank(_node(c, 'Muralha'), 1);
      syncNodeAbility(c, _node(c, 'Muralha'));
      return c;
    }

    testWidgets('só acrescenta o tier que falta; nada do que existe muda; não duplica', (tester) async {
      final c = oldTree();
      final before = [for (final n in c.skillTree) Map<String, dynamic>.from(n)];
      final abilitiesBefore = [...c.abilities];
      await _pump(tester, c);
      expect(find.byKey(const ValueKey('skill-tree-update')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('skill-tree-update')));
      await _settle(tester);
      expect(c.skillTree, hasLength(8));
      expect(c.skillTree.take(5).toList(), before, reason: 'os existentes não mudam');
      expect(c.skillTree.skip(5).map((n) => n['name']), ['Retaliação', 'Último bastião', 'Segurar a linha']);
      expect(c.skillTree.skip(5).every((n) => nodeRank(n) == 0), isTrue);
      expect(c.abilities, abilitiesBefore, reason: 'habilidades não mudam');
      expect(find.byKey(const ValueKey('skill-tree-update')), findsNothing);
      expect(SkillTreeTemplates.missingClassTiers(c.skillTree, c.skillTreeBranches, resources: _resources).nodes, isEmpty);
      await _finish(tester);
    });

    test('nó apagado de um tier que existe não volta; árvore de outra classe não tem atualização', () {
      final c = _sheet('Guardião');
      c.skillTree.removeWhere((n) => n['name'] == 'Escolta');
      expect(SkillTreeTemplates.missingClassTiers(c.skillTree, c.skillTreeBranches, resources: _resources).nodes, isEmpty);
      final paladino = SkillTreeTemplates.generate('Paladino', resources: const ['Vida', 'Energia']);
      expect(SkillTreeTemplates.missingClassTiers(paladino.nodes, paladino.branches).nodes, isEmpty);
      expect(SkillTreeTemplates.missingClassTiers(const [], const []).nodes, isEmpty);
    });
  });

  testWidgets('árvore em 320 px com texto 2.0: sem estouro', (tester) async {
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
    final c = _sheet('Engenheiro');
    c.skillTree.removeWhere((n) => nodeGroup(n) == 'tier3');
    await _pump(tester, c, width: 320, height: 4000, textScale: 2.0);
    expect(find.byKey(const ValueKey('skill-tree-update')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('skill-tree-update')));
    await _settle(tester);
    await tester.tap(find.text('Mecanismo').first);
    await _settle(tester);
    await _finish(tester);
    FlutterError.onError = previous;
    expect(overflows, isEmpty);
  });
}
