// 2.0.3 — achado da 2.0.2: quando as fontes terminam de carregar
// (PaintingBinding.instance.systemFonts), os caches de medição da Árvore
// (cartões e layouts) são limpos e a árvore mede de novo com a fonte certa.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('notificação de fontes limpa o cache e a árvore mede de novo', (tester) async {
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'auto_sync': false, 'theme_id': 'classic'});
    final state = AppState();
    await state.load();
    state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força'], resources: ['Vida', 'Energia']));
    final tree = SkillTreeTemplates.generate('Guardião', resources: ['Vida', 'Energia']);
    state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', className: 'Guardião', skillTree: tree.nodes, skillTreeBranches: tree.branches));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: buildAppTheme('classic', false), home: const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true))),
    ));
    await tester.pump();
    expect(skillTreeMeasureCacheSize, greaterThan(0));

    // Fontes carregadas: o motor avisa com "fontsChange".
    await PaintingBinding.instance.handleSystemMessage(<String, Object?>{'type': 'fontsChange'});
    expect(skillTreeMeasureCacheSize, 0, reason: 'medidas da fonte provisória descartadas');

    final layouts = skillTreeLayoutComputations;
    final measures = skillTreeTextGrowthComputations;
    await tester.pump();
    expect(skillTreeTextGrowthComputations, greaterThan(measures), reason: 'mede de novo');
    expect(skillTreeLayoutComputations, greaterThan(layouts), reason: 'layout de novo');
    expect(skillTreeMeasureCacheSize, greaterThan(0));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
