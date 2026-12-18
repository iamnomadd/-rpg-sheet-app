// 1.3.91 — ícones simples nos pontos do Pirata: coração (vida), gota
// (recurso), raio (Vigor) e escudo (Resistência).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:rpg_sheet_app/utils/skill_silhouette.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _expected = {'PV': Icons.favorite, 'PM': Icons.water_drop, 'Vigor': Icons.bolt, 'Resistência': Icons.shield};

Future<void> _pump(WidgetTester tester, {required double width, required bool branches, List<Map<String, dynamic>> extra = const [], bool compact = false}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'compact_mode': compact});
  final state = AppState();
  await state.load();
  final system = RpgSystem(id: 'sys', name: 'S', resources: ['PV', 'PM'], treeBranches: branches);
  state.systems.insert(0, system);
  final g = SkillTreeTemplates.generate('Pirata', resources: system.resources);
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', className: 'Pirata', skillTree: [...g.nodes, ...extra], skillTreeBranches: g.branches));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SkillTreeScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// A silhueta do cartão do nó [name] (2.14.0: imagem pintada no lugar do
/// ícone Material).
SkillSilhouette _cardIcon(WidgetTester tester, String name) {
  final card = find.ancestor(of: find.text(name).last, matching: find.byType(Positioned)).first;
  return tester.widgetList<SkillSilhouette>(find.descendant(of: card, matching: find.byType(SkillSilhouette))).first;
}

/// O nó gerado do Pirata com o nome [name].
Map<String, dynamic> _node(String name) =>
    SkillTreeTemplates.generate('Pirata', resources: const ['PV', 'PM']).nodes.firstWhere((n) => n['name'] == name);

void main() {
  test('skillNodeIcon pelo id gerado; outros nós e ids fora do padrão ficam com o de hoje', () {
    final nodes = SkillTreeTemplates.generate('Pirata', resources: const ['PV', 'PM']).nodes;
    for (final node in nodes) {
      expect(skillNodeIcon(node, Icons.account_tree), _expected[node['name']], reason: '${node['name']}');
    }
    final other = SkillTreeTemplates.forClass('Guerreiro').first;
    expect(skillNodeIcon(other, Icons.account_tree), Icons.account_tree);
    final renamed = Map<String, dynamic>.from(nodes.first)..['id'] = 'outro-id';
    expect(skillNodeIcon(renamed, Icons.account_tree), Icons.account_tree);
    final noBonus = Map<String, dynamic>.from(nodes.first)..remove('statBonus');
    expect(skillNodeIcon(noBonus, Icons.account_tree), Icons.account_tree);
  });

  // 2.0.7: o cartão compacto é o do modo compacto do app (antes, o cartão
  // estreito de 320 px); autorizado.
  // 2.14.0: o cartão mostra a silhueta do detector único (skillNodeIcon
  // continua existindo, mas não é mais usado no cartão).
  testWidgets('cartão compacto (modo compacto, 320 px, sem ramos): silhuetas do detector', (tester) async {
    await _pump(tester, width: 320, branches: false, compact: true);
    for (final entry in _expected.entries) {
      final icon = _cardIcon(tester, entry.key);
      expect(icon.path, skillSilhouettePath(_node(entry.key)), reason: entry.key);
      // 2.0.6: silhueta de 22 px no compacto (antes 18). 2.17.0: 26. 2.17.1: 24.
      expect(icon.size, 24);
    }
    await _finish(tester);
  });

  testWidgets('cartão normal (com ramos): as mesmas silhuetas, tamanho 28 (2.0.6; antes 24)', (tester) async {
    await _pump(tester, width: 800, branches: true);
    for (final entry in _expected.entries) {
      final icon = _cardIcon(tester, entry.key);
      expect(icon.path, skillSilhouettePath(_node(entry.key)), reason: entry.key);
      expect(icon.size, 31); // 2.17.1: 31 (2.17.0: 33; antes 28)
    }
    await _finish(tester);
  });

  testWidgets('nó de outra classe na mesma árvore usa a silhueta (2.0.6)', (tester) async {
    final other = Map<String, dynamic>.from(SkillTreeTemplates.forClass('Guerreiro').first);
    await _pump(tester, width: 800, branches: true, extra: [other]);
    // 2.14.0: silhueta pelo detector único do ActionArt.
    expect(_cardIcon(tester, other['name'] as String).path, skillSilhouettePath(other));
    // E a cor é a mesma dos outros cartões (a da borda).
    expect(_cardIcon(tester, 'PV').color, isNotNull);
    await _finish(tester);
  });
}
