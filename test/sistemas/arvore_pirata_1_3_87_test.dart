// 1.3.87 — árvore da classe Pirata: um ponto por ramo, até 3 níveis, com
// bônus no máximo do recurso.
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
import 'package:rpg_sheet_app/widgets/danger_button.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  return state;
}

Map<String, dynamic> _node(List<Map<String, dynamic>> nodes, String name) => nodes.firstWhere((n) => n['name'] == name);

void main() {
  group('detecção', () {
    test('Pirata vem primeiro; as 12 classes de antes continuam iguais', () {
      for (final name in ['Pirata', 'pirata', 'Capitã Pirata', 'Pirata Atirador', 'PIRATA', '  Pirata  ']) {
        expect(SkillTreeTemplates.templateKeyForClass(name), 'pirata', reason: name);
      }
      expect(SkillTreeTemplates.templateLabelForClass('Pirata Atirador'), 'Pirata');
      const before = {
        'Paladino': 'paladino', 'Guerreiro': 'guerreiro', 'Lutador': 'lutador', 'Mago': 'mago', 'Ladino': 'ladino',
        'Arqueiro': 'arqueiro', 'Clérigo': 'clerigo', 'Bárbaro': 'barbaro', 'Investigador': 'investigador',
        'Pistoleiro': 'pistoleiro', 'Atirador': 'pistoleiro', 'Ocultista': 'ocultista', 'Médico': 'medico', 'Cozinheiro': null,
      };
      for (final entry in before.entries) {
        expect(SkillTreeTemplates.templateKeyForClass(entry.key), entry.value, reason: entry.key);
      }
    });
  });

  group('ramos com os nomes exatos do sistema', () {
    test('Tormenta20 (PV/PM), Ordem Paranormal (PV/PE) e Sistema Padrão (Vida/Energia): 4 ramos', () async {
      final state = await _state();
      List<String> resources(String id) => state.systems.firstWhere((s) => s.id == id).resources;
      for (final (id, life, main) in [('tormenta20', 'PV', 'PM'), ('ordem_paranormal', 'PV', 'PE'), ('generic', 'Vida', 'Energia')]) {
        final generated = SkillTreeTemplates.generate('Pirata', resources: resources(id));
        expect(generated.nodes.map((n) => n['name']), [life, main, 'Vigor', 'Resistência'], reason: id);
        expect(generated.branches.map((b) => b['name']), [life, main, 'Vigor', 'Resistência'], reason: id);
        expect(generated.branches.map((b) => b['color']).toSet(), hasLength(4), reason: 'cor própria em cada ramo');
        for (final n in generated.nodes) {
          expect(n['parentId'], '');
          expect(n['level'], 1);
          expect(n['unlocked'], false);
          expect(n.containsKey('addToAbilities'), isFalse);
          expect(n.containsKey('ability'), isFalse);
          expect(nodeHasStatBonus(n), isTrue);
          expect(generated.branches.map((b) => b['id']), contains(n['branchId']));
        }
        expect(_node(generated.nodes, life)['statBonus'], {'resource': life, 'perRank': 5});
        expect(_node(generated.nodes, life)['rankTexts'], ['+5 $life', '+10 $life', '+15 $life']);
        expect(_node(generated.nodes, life)['description'], 'Couro curtido pelo sal e pelas brigas de porto.');
        expect(_node(generated.nodes, main)['statBonus'], {'resource': main, 'perRank': 3});
        expect(_node(generated.nodes, 'Vigor')['statBonus'], {'resource': '', 'movementPerRank': 1.5});
        expect(_node(generated.nodes, 'Vigor')['rankTexts'], ['+1,5 m de deslocamento', '+3 m de deslocamento', '+4,5 m de deslocamento']);
        expect(_node(generated.nodes, 'Resistência')['statBonus'], {'resource': ''});
        // 1.3.93: o texto diz o efeito (só nas árvores novas).
        expect(_node(generated.nodes, 'Resistência')['rankTexts'], ['Reduz 1 de dano recebido', 'Reduz 2 de dano recebido', 'Reduz 3 de dano recebido']);
      }
    });

    test('sem recurso principal: 3 ramos; "Pontos de Vida" com o nome exato', () {
      final g = SkillTreeTemplates.generate('Pirata', resources: ['Pontos de Vida', 'Sanidade', 'Defesa']);
      expect(g.nodes.map((n) => n['name']), ['Pontos de Vida', 'Vigor', 'Resistência']);
      expect(g.branches, hasLength(3));
      final shadowdark = SkillTreeTemplates.generate('Pirata', resources: ['PV']);
      expect(shadowdark.nodes.map((n) => n['name']), ['PV', 'Vigor', 'Resistência']);
    });

    test('Vigor e Resistência como recurso do sistema recebem o bônus; não viram recurso principal', () {
      final g = SkillTreeTemplates.generate('Pirata', resources: ['Vida', 'Vigor', 'Resistência', 'Mana']);
      expect(g.nodes.map((n) => n['name']), ['Vida', 'Mana', 'Vigor', 'Resistência']);
      expect(_node(g.nodes, 'Vigor')['statBonus'], {'resource': 'Vigor', 'perRank': 3});
      expect(_node(g.nodes, 'Resistência')['statBonus'], {'resource': 'Resistência', 'perRank': 3});
      expect(_node(g.nodes, 'Vigor')['rankTexts'], ['+3 Vigor', '+6 Vigor', '+9 Vigor']);
    });

    test('as outras 12 classes não ganham statBonus', () {
      for (final name in ['Paladino', 'Guerreiro', 'Lutador', 'Mago', 'Ladino', 'Arqueiro', 'Clérigo', 'Bárbaro', 'Investigador', 'Pistoleiro', 'Ocultista', 'Médico']) {
        final nodes = SkillTreeTemplates.forClass(name, resources: const ['Vida', 'Energia']);
        expect(nodes.any(nodeHasStatBonus), isFalse, reason: name);
      }
    });
  });

  group('bônus no máximo do recurso', () {
    Character sheet(List<Map<String, dynamic>> tree, {int current = 20, int max = 20}) => Character(
          id: 'p1',
          name: 'Ana',
          systemId: 'tormenta20',
          resourceValues: {'PV': current, 'PM': 4},
          resourceMaxValues: {'PV': max, 'PM': 6},
          skillTree: tree,
        );

    test('subir 1→2→3 soma no máximo e no atual; descer subtrai e limita; sem bônus duplicado', () {
      final g = SkillTreeTemplates.generate('Pirata', resources: ['PV', 'PM']);
      final c = sheet(g.nodes);
      final pv = _node(c.skillTree, 'PV');
      for (var rank = 1; rank <= 3; rank++) {
        setNodeRank(pv, rank);
        syncNodeStatBonus(c, pv);
        expect(c.resourceMaxValues['PV'], 20 + 5 * rank);
        expect(c.resourceValues['PV'], 20 + 5 * rank);
      }
      // Chamar de novo não soma outra vez.
      syncNodeStatBonus(c, pv);
      syncNodeStatBonus(c, pv);
      expect(c.resourceMaxValues['PV'], 35);
      // Gastou vida: descer tira do máximo e limita o atual.
      c.resourceValues['PV'] = 33;
      setNodeRank(pv, 2);
      syncNodeStatBonus(c, pv);
      expect(c.resourceMaxValues['PV'], 30);
      expect(c.resourceValues['PV'], 30);
      setNodeRank(pv, 1);
      syncNodeStatBonus(c, pv);
      expect(c.resourceMaxValues['PV'], 25);
      expect(c.resourceValues['PV'], 25);
      // PM não mudou.
      expect(c.resourceMaxValues['PM'], 6);
    });

    test('descer nunca deixa o máximo abaixo de 0', () {
      final g = SkillTreeTemplates.generate('Pirata', resources: ['PV', 'PM']);
      final c = sheet(g.nodes);
      final pm = _node(c.skillTree, 'PM');
      setNodeRank(pm, 3);
      syncNodeStatBonus(c, pm);
      expect(c.resourceMaxValues['PM'], 15);
      c.resourceMaxValues['PM'] = 4; // editado à mão
      setNodeRank(pm, 0);
      syncNodeStatBonus(c, pm);
      expect(c.resourceMaxValues['PM'], 0);
      expect(c.resourceValues['PM'], 0);
      expect(pm.containsKey('statBonusApplied'), isFalse);
    });

    test('Vida e Energia mantêm hp/energy sincronizados', () {
      final g = SkillTreeTemplates.generate('Pirata', resources: ['Vida', 'Energia']);
      final c = Character(id: 'p', name: 'A', resourceValues: {'Vida': 10, 'Energia': 2}, resourceMaxValues: {'Vida': 10, 'Energia': 2}, skillTree: g.nodes);
      for (final name in ['Vida', 'Energia']) {
        setNodeRank(_node(c.skillTree, name), 2);
        syncNodeStatBonus(c, _node(c.skillTree, name));
      }
      expect([c.maxHp, c.hp, c.maxEnergy, c.energy], [20, 20, 8, 8]);
    });

    test('Vigor e Resistência sem recurso no sistema não alteram nenhum recurso', () {
      final g = SkillTreeTemplates.generate('Pirata', resources: ['PV', 'PM']);
      final c = sheet(g.nodes);
      final before = {...c.resourceMaxValues};
      for (final name in ['Vigor', 'Resistência']) {
        setNodeRank(_node(c.skillTree, name), 3);
        syncNodeStatBonus(c, _node(c.skillTree, name));
      }
      expect(c.resourceMaxValues, before);
      expect(c.resourceValues, {'PV': 20, 'PM': 4});
      expect(skillTreeMovementBonus(c), 4.5);
    });

    test('Vigor e Resistência com recurso de mesmo nome alteram esse recurso', () {
      final g = SkillTreeTemplates.generate('Pirata', resources: ['PV', 'Vigor', 'Resistência']);
      final c = Character(id: 'p', name: 'A', resourceValues: {'PV': 10, 'Vigor': 1, 'Resistência': 2}, resourceMaxValues: {'PV': 10, 'Vigor': 1, 'Resistência': 2}, skillTree: g.nodes);
      for (final name in ['Vigor', 'Resistência']) {
        setNodeRank(_node(c.skillTree, name), 2);
        syncNodeStatBonus(c, _node(c.skillTree, name));
      }
      expect(c.resourceMaxValues, {'PV': 10, 'Vigor': 7, 'Resistência': 8});
      expect(skillTreeMovementBonus(c), 0);
    });

    test('sobe até 3 com o Aprimoramento desligado; outra classe continua no máximo 1', () {
      final system = RpgSystem(id: 'sys', name: 'S', resources: ['PV'], treeRanks: false);
      final pirate = SkillTreeTemplates.generate('Pirata', resources: ['PV']).nodes;
      final c = sheet(pirate);
      final pv = _node(c.skillTree, 'PV');
      for (var rank = 1; rank <= 3; rank++) {
        expect(nodeRaiseBlock(system, c, pv), isNull, reason: 'nível $rank');
        setNodeRank(pv, rank);
      }
      expect(nodeRaiseBlock(system, c, pv), 'Já está no nível máximo.');
      expect(nodeLoweredRank(pv, system), 2);
      final other = SkillTreeTemplates.forClass('Guerreiro').first;
      final c2 = sheet([other]);
      expect(nodeRaiseBlock(system, c2, other), isNull);
      setNodeRank(other, 1);
      expect(nodeRaiseBlock(system, c2, other), 'Já está no nível máximo.');
      expect(nodeLoweredRank(other, system), 0);
    });

    test('linha do cartão', () {
      final g = SkillTreeTemplates.generate('Pirata', resources: ['PV', 'PM']);
      final c = sheet(g.nodes);
      final pv = _node(c.skillTree, 'PV');
      expect(nodeStatBonusLine(c, pv), '+5 PV por nível');
      setNodeRank(pv, 2);
      expect(nodeStatBonusLine(c, pv), '+5 PV por nível • total +10 PV');
      final vigor = _node(c.skillTree, 'Vigor');
      setNodeRank(vigor, 2);
      expect(nodeStatBonusLine(c, vigor), '+3 m de deslocamento');
      c.movement = 9;
      expect(nodeStatBonusLine(c, vigor), 'Deslocamento: 9 m + 3 m = 12 m');
      expect(nodeStatBonusLine(c, _node(c.skillTree, 'Resistência')), isNull);
    });
  });

  group('na tela da árvore', () {
    Future<Character> pumpTree(WidgetTester tester, {bool ranks = false}) async {
      tester.view.physicalSize = const Size(800, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state();
      final system = RpgSystem(id: 'sys', name: 'S', resources: ['PV', 'PM'], treeRanks: ranks, treeBranches: true);
      state.systems.insert(0, system);
      final c = Character(
        id: 'p1',
        name: 'Ana',
        systemId: 'sys',
        className: 'Pirata',
        resourceValues: {'PV': 20, 'PM': 4},
        resourceMaxValues: {'PV': 20, 'PM': 6},
      );
      final g = SkillTreeTemplates.generate('Pirata', resources: system.resources);
      c.skillTree = g.nodes;
      c.skillTreeBranches = g.branches;
      state.characters.add(c);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: SkillTreeScreen(characterId: c.id)),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      return c;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> openNode(WidgetTester tester, String name) async {
      final card = find.text(name).last;
      await tester.ensureVisible(card);
      await tester.pump();
      await tester.tap(card);
      await settle(tester);
    }

    testWidgets('com o Aprimoramento desligado: desbloquear e aprimorar até Lenda soma no PV; excluir desfaz tudo', (tester) async {
      final c = await pumpTree(tester);
      await openNode(tester, 'PV');
      expect(find.text('+5 PV por nível'), findsWidgets);
      await tester.tap(find.text('Desbloquear'));
      await settle(tester);
      expect(c.resourceMaxValues['PV'], 25);
      await openNode(tester, 'PV');
      await tester.tap(find.text('Aprimorar para Façanha'));
      await settle(tester);
      await openNode(tester, 'PV');
      await tester.tap(find.text('Aprimorar para Lenda'));
      await settle(tester);
      expect(nodeRank(_node(c.skillTree, 'PV')), 3);
      expect([c.resourceMaxValues['PV'], c.resourceValues['PV']], [35, 35]);
      // O cartão mostra a linha do bônus.
      expect(find.textContaining('total +15 PV'), findsOneWidget);
      // Reduzir.
      await openNode(tester, 'PV');
      expect(find.text('Lenda • nível máximo'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Reduzir'));
      await settle(tester);
      expect([c.resourceMaxValues['PV'], c.resourceValues['PV']], [30, 30]);
      // Excluir desfaz o bônus aplicado.
      await openNode(tester, 'PV');
      await tester.tap(find.byTooltip('Excluir'));
      await settle(tester);
      await tester.tap(find.widgetWithText(DangerButton, 'Excluir'));
      await settle(tester);
      expect(c.skillTree.any((n) => n['name'] == 'PV'), isFalse);
      expect([c.resourceMaxValues['PV'], c.resourceValues['PV']], [20, 20]);
      expect(c.abilities, isEmpty, reason: 'os pontos do Pirata não criam habilidade');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('editar "Bônus por nível" com nível > 0 ajusta o máximo pela diferença', (tester) async {
      final c = await pumpTree(tester);
      final pm = _node(c.skillTree, 'PM');
      setNodeRank(pm, 2);
      syncNodeStatBonus(c, pm);
      expect(c.resourceMaxValues['PM'], 12);
      await openNode(tester, 'PM');
      await tester.tap(find.byTooltip('Editar'));
      await settle(tester);
      expect(find.byKey(const ValueKey('node-bonus-per-rank')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('node-bonus-per-rank')), '5');
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      await settle(tester);
      expect(pm['statBonus'], {'resource': 'PM', 'perRank': 5});
      expect(c.resourceMaxValues['PM'], 16, reason: '6 + 2 × 5');
      expect(c.resourceValues['PM'], 14, reason: '4 + 2 × 5');
      // Diminuir limita o atual ao máximo.
      await openNode(tester, 'PM');
      await tester.tap(find.byTooltip('Editar'));
      await settle(tester);
      await tester.enterText(find.byKey(const ValueKey('node-bonus-per-rank')), '0');
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      await settle(tester);
      expect(c.resourceMaxValues['PM'], 6);
      expect(c.resourceValues['PM'], 6, reason: 'o atual (14) fica limitado ao novo máximo');
      // Vigor sem recurso não tem o campo.
      await openNode(tester, 'Vigor');
      await tester.tap(find.byTooltip('Editar'));
      await settle(tester);
      expect(find.byKey(const ValueKey('node-bonus-per-rank')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('troca de classe', () {
    Future<(AppState, Character)> pumpSheet(WidgetTester tester, Character c) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state();
      state.characters.add(c);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: CharacterScreen(characterId: c.id)),
      ));
      await tester.pump(const Duration(milliseconds: 500));
      return (state, c);
    }

    Future<void> changeClass(WidgetTester tester, String className) async {
      await tester.tap(find.byTooltip('Editar dados'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(find.widgetWithText(TextField, 'Classe'), className);
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('ficha com árvore vazia que vira Pirata ganha a árvore do Pirata', (tester) async {
      final (_, c) = await pumpSheet(tester, Character(id: 'p1', name: 'Ana', systemId: 'tormenta20'));
      await changeClass(tester, 'Pirata');
      expect(c.skillTree.map((n) => n['name']), ['PV', 'PM', 'Vigor', 'Resistência']);
      expect(c.skillTreeBranches, hasLength(4));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('ficha existente com árvore não muda ao trocar a classe para Pirata', (tester) async {
      final tree = [
        {'id': 'a', 'name': 'Golpe', 'parentId': '', 'level': 1, 'unlocked': true},
      ];
      final (_, c) = await pumpSheet(tester, Character(id: 'p1', name: 'Ana', systemId: 'tormenta20', className: 'Guerreiro', skillTree: tree));
      await changeClass(tester, 'Pirata');
      expect(c.className, 'Pirata');
      expect(c.skillTree, hasLength(1));
      expect(c.skillTree.single['name'], 'Golpe');
      expect(c.skillTree.any(nodeHasStatBonus), isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
