// 1.3.101 — árvores das 8 classes do RPG pirata (Início + tier 2 com escolha
// 1 entre 3) e ligação árvore → aba Habilidades sempre ligada.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/screens/systems/system_editor_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rpg_sheet_app/widgets/danger_button.dart';

const _pirateResources = ['Vida', 'Êxtase', 'Pacto'];

RpgSystem _system({List<String> resources = _pirateResources, bool exclusive = false}) =>
    RpgSystem(id: 'sys', name: 'Mar', resources: resources, treeExclusive: exclusive);

/// Ficha com a árvore da classe gerada como no app (gerar + criar as
/// habilidades do Início).
Character _withClassTree(String className, {List<String> resources = _pirateResources}) {
  final generated = SkillTreeTemplates.generate(className, resources: resources);
  final c = Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'sys',
    className: className,
    resourceValues: {for (final r in resources) r: 5},
    resourceMaxValues: {for (final r in resources) r: 5},
    skillTree: generated.nodes,
    skillTreeBranches: generated.branches,
  );
  syncUnlockedTreeAbilities(c);
  return c;
}

Map<String, dynamic> _node(Character c, String name) => c.skillTree.firstWhere((n) => n['name'] == name);

late AppState _state;

Future<void> _pump(WidgetTester tester, Character c, Widget home, {RpgSystem? system, double width = 800, double height = 2400, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, system ?? _system());
  _state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: home),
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

/// Abre o detalhe do nó [name] e toca no botão principal (Desbloquear/Bloquear).
Future<void> _primary(WidgetTester tester, String name) async {
  await tester.tap(find.text(name).first);
  await _settle(tester);
  await tester.tap(find.byKey(const ValueKey('node-primary-action')));
  await _settle(tester);
}

const _allNames = <String, List<String>>{
  'guardiao': ['Escudo do irmão', 'Investida', 'Contra-golpe', 'Muralha', 'Escolta'],
  'engenheiro': ['Terceiro olho', 'Gambiarra', 'Granada improvisada', 'Barricada', 'Reparo de campanha'],
  'trapaceiro': ['Na sombra', 'Artimanha', 'Punhalada nas costas', 'Sumiço', 'Lábia'],
  'arauto': ['Estrela-guia', 'Virar a maré', 'Golpe do destino', 'Mau presságio', 'Bons ventos'],
  'colosso': ['Filho da tormenta', 'Trovoada', 'Avalanche', 'Olho do furacão', 'Força bruta'],
  'brigao': ['Revide', 'Agarrão', 'Cabeçada', 'Casca grossa', 'Intimidar'],
  'cacador': ['Ler a presa', 'Arapuca', 'Marcar a presa', 'Instinto', 'Rastrear'],
  'lider': ['Pau para toda obra', 'Fôlego', 'Ordem', 'Recuar em ordem', 'Moral alta'],
};

void main() {
  group('detecção das classes', () {
    for (final (name, key) in [
      ('Guardião', 'guardiao'), ('guardiao', 'guardiao'), ('GUARDIÃO do convés', 'guardiao'),
      ('Engenheiro', 'engenheiro'), ('Trapaceiro', 'trapaceiro'), ('Arauto', 'arauto'), ('Colosso', 'colosso'),
      ('Brigão', 'brigao'), ('brigao', 'brigao'), ('Caçador', 'cacador'), ('cacador de recompensas', 'cacador'),
      ('Líder', 'lider'), ('Líder da tripulação', 'lider'), ('Pirata líder', 'lider'),
      ('Ladino', 'ladino'), ('Arqueiro', 'arqueiro'), ('Ranger', 'arqueiro'), ('Pirata', 'pirata'), ('Pirata Atirador', 'pirata'),
    ]) {
      test('"$name" → $key', () => expect(SkillTreeTemplates.templateKeyForClass(name), key));
    }
    test('"Liderança" não casa com Líder; os rótulos das 8 classes', () {
      expect(SkillTreeTemplates.templateKeyForClass('Liderança'), isNull);
      expect(SkillTreeTemplates.templateKeyForClass('Trapaceiro'), isNot('ladino'));
      expect(SkillTreeTemplates.templateKeyForClass('Caçador'), isNot('arqueiro'));
      expect(
        [for (final c in ['Guardião', 'Engenheiro', 'Trapaceiro', 'Arauto', 'Colosso', 'Brigão', 'Caçador', 'Líder']) SkillTreeTemplates.templateLabelForClass(c)],
        ['Guardião', 'Engenheiro', 'Trapaceiro', 'Arauto', 'Colosso', 'Brigão', 'Caçador', 'Líder'],
      );
    });
  });

  group('estrutura das árvores', () {
    for (final entry in _allNames.entries) {
      // 1.3.102: a árvore ganhou o tier 3 (8 nós); aqui, os 5 primeiros
      // (Início + tier 2) continuam iguais.
      test('${entry.key}: 4 ramos; Início desbloqueado + tier 2 no grupo tier2', () {
        final g = SkillTreeTemplates.generate(entry.key, resources: _pirateResources);
        expect(g.branches.map((b) => b['name']), ['Início', 'Ataque', 'Defesa', 'Utilidade']);
        expect(g.branches.map((b) => b['id']), [for (final s in ['inicio', 'ataque', 'defesa', 'utilidade']) 'template_${entry.key}_ramo_$s']);
        expect(g.nodes, hasLength(8));
        expect(g.nodes.take(5).map((n) => n['name']), entry.value);
        expect(g.nodes.take(5).map((n) => n['id']), [for (final s in ['passiva', 'inicial', 't2_ataque', 't2_defesa', 't2_utilidade']) 'template_${entry.key}_$s']);
        for (final n in g.nodes) {
          expect(n['template'], entry.key);
          expect(n['classTree'], isTrue);
          expect(n['addToAbilities'], isTrue);
          expect(n['parentId'], '');
          expect(n.containsKey('rankTexts'), isFalse, reason: 'um nível só');
        }
        final start = g.nodes.take(2).toList();
        final tier2 = g.nodes.skip(2).take(3).toList();
        for (final n in start) {
          expect(nodeRank(n), 1);
          expect(n['startUnlocked'], isTrue);
          expect(n['level'], 1);
          expect(n['branchId'], 'template_${entry.key}_ramo_inicio');
          expect(nodeGroup(n), '');
        }
        expect(tier2.map((n) => n['branchId']), [for (final s in ['ataque', 'defesa', 'utilidade']) 'template_${entry.key}_ramo_$s']);
        for (final n in tier2) {
          expect(nodeRank(n), 0);
          expect(n['level'], 2);
          expect(nodeGroup(n), 'tier2');
          expect(n.containsKey('startUnlocked'), isFalse);
        }
        expect(start.first['ability']['category'], 'Passiva');
      });
    }

    test('Guardião inteiro: nomes, descrições e dados exatos', () {
      // 1.3.102: Início + tier 2 (o tier 3 tem teste próprio).
      final g = SkillTreeTemplates.generate('Guardião', resources: _pirateResources).nodes.take(5).toList();
      expect([for (final n in g) n['description']], [
        'Especialidade de Têmpera. 1x por rodada, recebe no lugar um golpe dado num aliado ao lado e rola o bloqueio.',
        'Com sucesso, derruba ou empurra o alvo; com crítico, também atordoa. Depois, defende com −1 dado.',
        'Ao bloquear com sucesso, contra-ataca na hora; com parcial, +2 no próximo ataque contra ele.',
        // 1.3.102: texto novo da Muralha.
        'Até seu próximo turno, você não se move e os aliados ao seu lado recebem −2 de dano.',
        'Você e um aliado se movem juntos; ninguém pode atirar nele durante o movimento.',
      ]);
      expect([for (final n in g) n['ability']], [
        {'category': 'Passiva', 'damage': '', 'cost': 0, 'resource': '', 'durationType': '', 'turns': ''},
        {'category': 'Habilidade', 'damage': '', 'cost': 1, 'resource': 'Êxtase', 'durationType': 'instant', 'turns': ''},
        {'category': 'Habilidade', 'damage': '', 'cost': 1, 'resource': 'Êxtase', 'durationType': 'instant', 'turns': ''},
        {'category': 'Habilidade', 'damage': '', 'cost': 1, 'resource': 'Êxtase', 'durationType': 'turns', 'turns': '1'},
        {'category': 'Habilidade', 'damage': '', 'cost': 1, 'resource': 'Êxtase', 'durationType': 'instant', 'turns': ''},
      ]);
    });

    test('Arauto inteiro: o tier 2 termina com "Vale em combate e em testes, sem rolar."', () {
      // 1.3.102: Início + tier 2 (o tier 3 do Arauto não leva a frase).
      final g = SkillTreeTemplates.generate('Arauto', resources: _pirateResources).nodes.take(5).toList();
      expect([for (final n in g) n['description']], [
        'Especialidade de Sorte. Na rolagem de sorte, rola 2d20 e fica com o maior.',
        'Rola de novo uma rolagem sua ou de um aliado. Se der falha, o mestre ganha uma complicação.',
        'Na sua rolagem, falha vira parcial e parcial vira sucesso. Vale em combate e em testes, sem rolar.',
        'Na rolagem de um inimigo, crítico vira sucesso, sucesso vira parcial e parcial vira falha. Vale em combate e em testes, sem rolar.',
        'Você ou um aliado soma o bônus de sorte a uma rolagem, mesmo em combate. Vale em combate e em testes, sem rolar.',
      ]);
      for (final n in g.skip(1)) {
        expect(n['ability']['durationType'], 'instant');
      }
    });

    test('passivas começam com "Especialidade de <atributo>."', () {
      for (final (cls, attribute) in [('Guardião', 'Têmpera'), ('Engenheiro', 'Engenho'), ('Trapaceiro', 'Malícia'), ('Arauto', 'Sorte'), ('Colosso', 'Têmpera + Engenho'), ('Brigão', 'Têmpera + Malícia'), ('Caçador', 'Engenho + Malícia')]) {
        final passive = SkillTreeTemplates.generate(cls, resources: _pirateResources).nodes.first;
        expect(passive['description'], startsWith('Especialidade de $attribute. '), reason: cls);
      }
      // 1.3.102: o Líder é "Especialidade versátil.".
      expect(SkillTreeTemplates.generate('Líder', resources: _pirateResources).nodes.first['description'], startsWith('Especialidade versátil. '));
    });

    test('custo no recurso principal sem Êxtase; custo 0 sem recursos', () {
      final energia = SkillTreeTemplates.generate('Guardião', resources: const ['Vida', 'Energia']).nodes[1]['ability'];
      expect(energia['cost'], 1);
      expect(energia['resource'], 'Energia');
      final none = SkillTreeTemplates.generate('Guardião').nodes[1]['ability'];
      expect(none['cost'], 0);
      expect(none['resource'], '');
    });
  });

  group('habilidades criadas pela árvore', () {
    test('passiva e inicial já estão na aba Habilidades (fromTree) com os dados certos', () {
      final c = _withClassTree('Guardião');
      expect(c.abilities, ['Escudo do irmão', 'Investida']);
      final passive = c.abilityDetails['Escudo do irmão']!;
      expect(passive['category'], 'Passiva');
      expect(passive['cost'], isNull);
      expect(passive['fromTree'], 'template_guardiao_passiva');
      final investida = c.abilityDetails['Investida']!;
      expect(investida['cost'], 1);
      expect(investida['resource'], 'Êxtase');
      expect(investida['durationType'], 'instant');
      expect(investida['fromTree'], 'template_guardiao_inicial');
      expect(c.abilityDescriptions['Investida'], 'Com sucesso, derruba ou empurra o alvo; com crítico, também atordoa. Depois, defende com −1 dado.');
      final folego = _withClassTree('Líder').abilityDetails['Fôlego']!;
      expect(folego['durationType'], 'turns');
      expect(folego['turns'], '1');
    });

    test('desbloquear cria a habilidade com os dados do nó (Granada, Barricada, Olho do furacão)', () {
      for (final (cls, name, check) in [
        ('Engenheiro', 'Granada improvisada', (Map<String, dynamic> d) => expect(d['damage'], '5')),
        ('Engenheiro', 'Barricada', (Map<String, dynamic> d) => expect(d['durationType'], '')),
        ('Colosso', 'Olho do furacão', (Map<String, dynamic> d) => expect([d['durationType'], d['turns']], ['turns', '2'])),
      ]) {
        final c = _withClassTree(cls);
        final node = _node(c, name);
        setNodeRank(node, 1);
        expect(syncNodeAbility(c, node), isTrue);
        final d = c.abilityDetails[name]!;
        expect(d['cost'], 1);
        expect(d['resource'], 'Êxtase');
        check(d);
      }
    });

    testWidgets('treeExclusive DESLIGADO: Muralha fecha os outros dois e cria a habilidade; voltar a 0 remove e reabre', (tester) async {
      // 1.3.102: o tier 2 libera no nível 2.
      final c = _withClassTree('Guardião')..level = 2;
      await _pump(tester, c, const SkillTreeScreen(characterId: 'p1'));
      await _primary(tester, 'Muralha');
      expect(nodeRank(_node(c, 'Muralha')), 1);
      final d = c.abilityDetails['Muralha']!;
      expect([d['cost'], d['resource'], d['durationType'], d['turns'], d['fromTree']], [1, 'Êxtase', 'turns', '1', 'template_guardiao_t2_defesa']);
      final system = _state.systems.firstWhere((s) => s.id == 'sys');
      expect(system.treeExclusive, isFalse);
      for (final other in ['Contra-golpe', 'Escolta']) {
        expect(nodeRaiseBlock(system, c, _node(c, other)), 'Fechado pela escolha: Muralha', reason: other);
      }
      // Bloquear: sem pergunta, a habilidade sai e o grupo reabre.
      await _primary(tester, 'Muralha');
      expect(find.byType(AlertDialog), findsNothing);
      expect(nodeRank(_node(c, 'Muralha')), 0);
      expect(c.abilities.contains('Muralha'), isFalse);
      for (final other in ['Contra-golpe', 'Escolta']) {
        expect(nodeRaiseBlock(system, c, _node(c, other)), isNull, reason: other);
      }
      await _finish(tester);
    });

    testWidgets('nós do Início não podem ser bloqueados ("Faz parte da especialidade")', (tester) async {
      final c = _withClassTree('Guardião');
      await _pump(tester, c, const SkillTreeScreen(characterId: 'p1'));
      expect(nodeLowerBlock(c, _node(c, 'Investida')), 'Faz parte da especialidade');
      // 2.0.6: o cartão não tem mais botão de bloquear (nem "+ Disponível" no
      // desbloqueado); o bloqueio fica no painel, desabilitado.
      expect(find.byTooltip('Bloquear'), findsNothing);
      expect(find.byKey(ValueKey('skill-node-available-${nodeId(_node(c, 'Investida'))}')), findsNothing);
      await tester.tap(find.text('Investida').first);
      await _settle(tester);
      expect(tester.widget<FilledButton>(find.byKey(const ValueKey('node-primary-action'))).onPressed, isNull);
      expect(nodeRank(_node(c, 'Investida')), 1);
      await _finish(tester);
    });
  });

  group('troca de classe (Brigão → Guardião)', () {
    Future<void> changeClass(WidgetTester tester, String className) async {
      await tester.tap(find.byTooltip('Editar dados'));
      await _settle(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Classe'), className);
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      await _settle(tester);
    }

    testWidgets('só com o Início: troca sem perguntar; tira as habilidades da árvore antiga e mantém as manuais', (tester) async {
      final c = _withClassTree('Brigão');
      c.abilities.add('Minha');
      c.abilityDetails['Minha'] = {'category': 'Habilidade'};
      await _pump(tester, c, const CharacterScreen(characterId: 'p1'));
      await changeClass(tester, 'Guardião');
      expect(find.byType(AlertDialog), findsNothing);
      expect(c.skillTree.map((n) => n['template']).toSet(), {'guardiao'});
      expect(c.abilities, containsAll(['Minha', 'Escudo do irmão', 'Investida']));
      expect(c.abilities.contains('Revide'), isFalse);
      expect(c.abilities.contains('Agarrão'), isFalse);
      await _finish(tester);
    });

    testWidgets('com um tier 2 desbloqueado: pergunta', (tester) async {
      final c = _withClassTree('Brigão');
      setNodeRank(_node(c, 'Cabeçada'), 1);
      syncNodeAbility(c, _node(c, 'Cabeçada'));
      await _pump(tester, c, const CharacterScreen(characterId: 'p1'));
      await changeClass(tester, 'Guardião');
      expect(find.text('Trocar a árvore de habilidades?'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Manter a atual'));
      await _settle(tester);
      await _finish(tester);
    });
  });

  testWidgets('a habilidade criada aparece no Em Cena ("1 Êxtase • 1 turno") e no painel de descrição', (tester) async {
    final c = _withClassTree('Guardião');
    final muralha = _node(c, 'Muralha');
    setNodeRank(muralha, 1);
    syncNodeAbility(c, muralha);
    await _pump(tester, c, const CharacterScreen(characterId: 'p1'), height: 5000);
    final quick = find.byKey(const ValueKey('general-item-quickActions'));
    final card = find.ancestor(of: find.descendant(of: quick, matching: find.text('Muralha')), matching: find.byType(Card)).first;
    expect(find.descendant(of: card, matching: find.text('1 Êxtase • 1 turno')), findsOneWidget);
    await tester.tap(find.descendant(of: quick, matching: find.text('Muralha')));
    await _settle(tester);
    // 1.3.102: texto novo da Muralha.
    expect(tester.widget<Text>(find.byKey(const ValueKey('item-details-description'))).data, 'Até seu próximo turno, você não se move e os aliados ao seu lado recebem −2 de dano.');
    await _finish(tester);
  });

  test('nós de outra classe (Paladino) com treeExclusive desligado continuam sem exclusividade', () {
    final g = SkillTreeTemplates.generate('Paladino', resources: const ['Vida', 'Energia']);
    final c = Character(id: 'p', name: 'P', systemId: 'sys', skillTree: g.nodes, skillTreeBranches: g.branches);
    final radiante = _node(c, 'Golpe Radiante');
    setNodeRank(radiante, 1);
    setNodeRank(_node(c, 'Desafio Sagrado'), 1);
    final system = RpgSystem(id: 'sys', name: 'S', resources: const ['Vida', 'Energia']);
    expect(nodeGroup(_node(c, 'Julgamento')), isNotEmpty);
    expect(nodeRaiseBlock(system, c, _node(c, 'Julgamento')), isNull);
    expect(nodeUsesExclusive(_node(c, 'Julgamento'), SkillTreeFeatures.of(system)), isFalse);
  });

  testWidgets('ligação sempre ligada: Paladino num sistema com treeAbilityLink false cria e remove a habilidade', (tester) async {
    final g = SkillTreeTemplates.generate('Paladino', resources: const ['Vida', 'Energia']);
    final c = Character(id: 'p1', name: 'Ana', systemId: 'sys', className: 'Paladino', skillTree: g.nodes, skillTreeBranches: g.branches);
    final system = RpgSystem(id: 'sys', name: 'S', resources: const ['Vida', 'Energia']);
    expect(system.treeAbilityLink, isFalse);
    await _pump(tester, c, const SkillTreeScreen(characterId: 'p1'), system: system);
    await _primary(tester, 'Golpe Radiante');
    final d = c.abilityDetails['Golpe Radiante']!;
    expect([d['category'], d['damage'], d['cost'], d['resource'], d['fromTree']], ['Habilidade', '1d6', 1, 'Energia', 'template_paladino_7']);
    await _primary(tester, 'Golpe Radiante');
    expect(find.text('Remover a habilidade?'), findsOneWidget);
    await tester.tap(find.widgetWithText(DangerButton, 'Remover'));
    await _settle(tester);
    expect(c.abilities.contains('Golpe Radiante'), isFalse);
    await _finish(tester);
  });

  testWidgets('correção ao abrir: 3 nós do Paladino desbloqueados ganham as habilidades uma vez; a manual com o mesmo nome fica', (tester) async {
    final g = SkillTreeTemplates.generate('Paladino', resources: const ['Vida', 'Energia']);
    final c = Character(id: 'p1', name: 'Ana', systemId: 'sys', className: 'Paladino', skillTree: g.nodes, skillTreeBranches: g.branches);
    for (final name in ['Juramento', 'Mãos Restauradoras', 'Golpe Radiante']) {
      setNodeRank(_node(c, name), 1);
    }
    c.abilities.add('Golpe Radiante');
    c.abilityDetails['Golpe Radiante'] = {'category': 'Técnica', 'cost': 9};
    final system = RpgSystem(id: 'sys', name: 'S', resources: const ['Vida', 'Energia']);
    await _pump(tester, c, const CharacterScreen(characterId: 'p1'), system: system);
    expect(c.abilities, ['Golpe Radiante', 'Juramento', 'Mãos Restauradoras']);
    expect(c.abilityDetails['Juramento']!['fromTree'], 'template_paladino_1');
    expect(c.abilityDetails['Golpe Radiante'], {'category': 'Técnica', 'cost': 9}, reason: 'a manual não muda');
    expect(find.byType(SnackBar), findsNothing);
    // Abrir de novo não duplica.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(value: _state, child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1'))));
    await _settle(tester);
    expect(c.abilities, ['Golpe Radiante', 'Juramento', 'Mãos Restauradoras']);
    await _finish(tester);
  });

  testWidgets('editor de nó mostra "Adicionar às Habilidades" sem depender do sistema; editor de sistema sem "Ligação com habilidades"', (tester) async {
    final c = _withClassTree('Guardião');
    final system = RpgSystem(id: 'sys', name: 'S', resources: _pirateResources);
    await _pump(tester, c, const SkillTreeScreen(characterId: 'p1'), system: system);
    await tester.tap(find.byTooltip('Nova habilidade'));
    await _settle(tester);
    expect(find.byKey(const ValueKey('node-add-ability')), findsOneWidget);
    expect(find.text('Mais opções'), findsNothing);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancelar'));
    await _settle(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(value: _state, child: MaterialApp(home: SystemEditorScreen(system: system))));
    await _settle(tester);
    expect(find.text('Árvore de Habilidades'), findsOneWidget);
    expect(find.byKey(const ValueKey('tree-ability-link')), findsNothing);
    expect(find.text('Adicionar às Habilidades'), findsNothing);
    expect(find.text('Ligação com habilidades'), findsNothing);
    await _finish(tester);
  });

  testWidgets('tela da árvore em 320 px com texto 2.0: sem estouro', (tester) async {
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
    final c = _withClassTree('Caçador');
    await _pump(tester, c, const SkillTreeScreen(characterId: 'p1'), system: RpgSystem(id: 'sys', name: 'S', resources: _pirateResources, treeBranches: true), width: 320, height: 3000, textScale: 2.0);
    await tester.tap(find.text('Marcar a presa').first);
    await _settle(tester);
    await _finish(tester);
    FlutterError.onError = previous;
    expect(overflows, isEmpty);
  });
}
