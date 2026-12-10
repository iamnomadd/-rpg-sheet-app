// 1.3.90 — a árvore de habilidades acompanha a troca de classe.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rpg_sheet_app/widgets/danger_button.dart';

/// Ficha do Tormenta20 (PV/PM) com a árvore gerada para [className].
Character _sheet(String className, {int pv = 20}) {
  final generated = SkillTreeTemplates.generate(className, resources: const ['PV', 'PM']);
  return Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'tormenta20',
    className: className,
    resourceValues: {'PV': pv, 'PM': 4},
    resourceMaxValues: {'PV': pv, 'PM': 6},
    skillTree: generated.nodes,
    skillTreeBranches: generated.branches,
  );
}

void main() {
  test('skillTreeIsUntouchedTemplate', () {
    expect(skillTreeIsUntouchedTemplate(Character(id: 'a', name: 'A')), isFalse, reason: 'árvore vazia não conta');
    final c = _sheet('Paladino');
    expect(skillTreeIsUntouchedTemplate(c), isTrue);
    setNodeRank(c.skillTree.first, 1);
    expect(skillTreeIsUntouchedTemplate(c), isFalse);
    final manual = _sheet('Paladino')..skillTree.add({'id': 'm', 'name': 'Minha', 'parentId': '', 'level': 1, 'unlocked': false});
    expect(skillTreeIsUntouchedTemplate(manual), isFalse, reason: 'nó criado à mão conta como árvore usada');
  });

  late AppState state;

  Future<Character> pump(WidgetTester tester, Character c) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
    state = AppState();
    await state.load();
    state.characters.add(c);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    return c;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Abre "Dados do personagem", muda a classe (e outros campos) e salva.
  Future<void> edit(WidgetTester tester, String className, {String name = 'Ana Nova', String level = '3', String movement = '9'}) async {
    await tester.tap(find.byTooltip('Editar dados'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.widgetWithText(TextField, 'Nome'), name);
    await tester.enterText(find.widgetWithText(TextField, 'Classe'), className);
    await tester.enterText(find.widgetWithText(TextField, 'Nível'), level);
    await tester.enterText(find.byKey(const ValueKey('character-movement')), movement);
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  void expectOtherFields(Character c, String className) {
    expect(c.name, 'Ana Nova');
    expect(c.className, className);
    expect(c.level, 3);
    expect(c.movement, 9);
  }

  testWidgets('Paladino → Pirata sem uso: troca sem diálogo', (tester) async {
    final c = await pump(tester, _sheet('Paladino'));
    await edit(tester, 'Pirata');
    expect(find.byType(AlertDialog), findsNothing);
    expect(c.skillTree.map((n) => n['name']), ['PV', 'PM', 'Vigor', 'Resistência']);
    expect(c.skillTreeBranches.map((b) => b['name']), ['PV', 'PM', 'Vigor', 'Resistência']);
    expectOtherFields(c, 'Pirata');
    await finish(tester);
  });

  testWidgets('Paladino → "Bardo" sem uso: árvore e ramos vazios, sem diálogo', (tester) async {
    final c = await pump(tester, _sheet('Paladino'));
    await edit(tester, 'Bardo');
    expect(find.byType(AlertDialog), findsNothing);
    expect(c.skillTree, isEmpty);
    expect(c.skillTreeBranches, isEmpty);
    expectOtherFields(c, 'Bardo');
    await finish(tester);
  });

  testWidgets('árvore usada + classe com modelo: "Manter a atual" mantém e salva a classe; "Trocar árvore" troca', (tester) async {
    final c = await pump(tester, _sheet('Paladino'));
    setNodeRank(c.skillTree.first, 1);
    final before = c.skillTree.map((n) => n['id']).toList();
    await edit(tester, 'Pirata');
    expect(find.text('Trocar a árvore de habilidades?'), findsOneWidget);
    expect(find.text('A árvore atual será substituída pela de Pirata. O progresso atual será perdido.'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Manter a atual'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Manter a atual'));
    await settle(tester);
    expect(c.skillTree.map((n) => n['id']), before);
    expectOtherFields(c, 'Pirata');
    // De novo, agora trocando.
    await edit(tester, 'Paladino Sagrado');
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.widgetWithText(DangerButton, 'Trocar árvore'));
    await settle(tester);
    expect(c.skillTree.every((n) => n['template'] == 'paladino' && nodeRank(n) == 0), isTrue);
    expectOtherFields(c, 'Paladino Sagrado');
    await finish(tester);
  });

  testWidgets('árvore usada + classe sem modelo: "Remover a árvore…"; fechar o diálogo mantém', (tester) async {
    final c = await pump(tester, _sheet('Paladino'));
    setNodeRank(c.skillTree.first, 1);
    await edit(tester, 'Bardo');
    expect(find.text('Remover a árvore de habilidades?'), findsOneWidget);
    expect(find.text('Bardo não tem árvore pronta. O progresso atual será perdido.'), findsOneWidget);
    // Fechar (tocar fora) = manter a atual.
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    expect(c.skillTree, isNotEmpty);
    expectOtherFields(c, 'Bardo');
    await edit(tester, 'Bardo 2');
    await tester.tap(find.widgetWithText(DangerButton, 'Remover árvore'));
    await settle(tester);
    expect(c.skillTree, isEmpty);
    expect(c.skillTreeBranches, isEmpty);
    expectOtherFields(c, 'Bardo 2');
    await finish(tester);
  });

  testWidgets('Pirata com PV no nível 2 (+10) → Paladino: o máximo volta e não sobra statBonusApplied', (tester) async {
    final c = await pump(tester, _sheet('Pirata'));
    final pv = c.skillTree.firstWhere((n) => n['name'] == 'PV');
    setNodeRank(pv, 2);
    syncNodeStatBonus(c, pv);
    expect([c.resourceMaxValues['PV'], c.resourceValues['PV']], [30, 30]);
    await edit(tester, 'Paladino');
    await tester.tap(find.widgetWithText(DangerButton, 'Trocar árvore'));
    await settle(tester);
    expect(c.resourceMaxValues['PV'], 20);
    expect(c.resourceValues['PV'], 20);
    expect(c.skillTree.any((n) => n.containsKey('statBonusApplied')), isFalse);
    expect(c.skillTree.every((n) => n['template'] == 'paladino'), isTrue);
    await finish(tester);
  });

  testWidgets('a habilidade vinda da árvore sai; a criada à mão fica', (tester) async {
    final c = _sheet('Paladino');
    final node = c.skillTree.first;
    setNodeRank(node, 1);
    syncNodeAbility(c, node);
    c.abilities.add('Golpe manual');
    c.abilityDescriptions['Golpe manual'] = 'feita à mão';
    await pump(tester, c);
    expect(c.abilities, contains(nodeName(node)));
    await edit(tester, 'Mago');
    await tester.tap(find.widgetWithText(DangerButton, 'Trocar árvore'));
    await settle(tester);
    expect(c.abilities, ['Golpe manual']);
    expect(c.abilityDescriptions['Golpe manual'], 'feita à mão');
    expect(c.skillTree.every((n) => n['template'] == 'mago'), isTrue);
    await finish(tester);
  });

  testWidgets('nó criado à mão conta como árvore usada (pergunta)', (tester) async {
    final c = _sheet('Paladino')..skillTree.add({'id': 'm', 'name': 'Minha', 'parentId': '', 'level': 1, 'unlocked': false});
    await pump(tester, c);
    await edit(tester, 'Pirata');
    expect(find.text('Trocar a árvore de habilidades?'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Manter a atual'));
    await settle(tester);
    expect(c.skillTree.any((n) => n['id'] == 'm'), isTrue);
    await finish(tester);
  });

  testWidgets('mudar só maiúsculas/espaços não faz nada', (tester) async {
    final c = await pump(tester, _sheet('Paladino'));
    setNodeRank(c.skillTree.first, 1);
    final before = c.skillTree.map((n) => n['id']).toList();
    await edit(tester, '  PALADINO ');
    expect(find.byType(AlertDialog), findsNothing);
    expect(c.skillTree.map((n) => n['id']), before);
    expect(nodeRank(c.skillTree.first), 1);
    await finish(tester);
  });

  testWidgets('árvore vazia: como antes (gera o modelo da classe nova)', (tester) async {
    final c = await pump(tester, Character(id: 'p1', name: 'Ana', systemId: 'tormenta20'));
    await edit(tester, 'Mago');
    expect(c.skillTree, isNotEmpty);
    expect(c.skillTree.every((n) => n['template'] == 'mago'), isTrue);
    expectOtherFields(c, 'Mago');
    await finish(tester);
  });
}
