// 1.3.94 — valor inicial dos atributos ao criar ficha/NPC: modo valor 10; modo
// dados sem total 1; modo dados com pontos para distribuir 0. Fichas
// existentes não mudam.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/campaigns/campaigns_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

RpgSystem _system(String id, {bool dice = false, int total = 0}) => RpgSystem(
      id: id,
      name: 'Sistema $id',
      attributes: ['Força', 'Agilidade'],
      resources: ['Vida'],
      attributeMode: dice ? 'dice' : 'value',
      attributeDie: 12,
      attributePointsTotal: total,
    );

Future<AppState> _state({Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, ...prefs});
  final state = AppState();
  await state.load();
  return state;
}

Future<void> _pumpSheet(WidgetTester tester, AppState state, String id) async {
  tester.view.physicalSize = const Size(600, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: CharacterScreen(characterId: id)),
  ));
  await tester.pump(const Duration(milliseconds: 500));
  final tab = find.text('Status').first;
  await tester.ensureVisible(tab);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(tab);
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  test('regra do valor inicial no sistema', () {
    expect(_system('v').initialAttributeValue, 10);
    expect(_system('d', dice: true).initialAttributeValue, 1);
    expect(_system('p', dice: true, total: 5).initialAttributeValue, 0);
  });

  test('modo valor: ficha nova com 10 (como antes)', () async {
    final state = await _state();
    state.systems.insert(0, _system('v'));
    final c = await state.addCharacter(name: 'A', systemId: 'v');
    expect(c.attributes, {'Força': 10, 'Agilidade': 10});
  });

  testWidgets('modo dados sem total: ficha nova com 1 (selo "1d12")', (tester) async {
    final state = await _state();
    state.systems.insert(0, _system('d', dice: true));
    final c = await state.addCharacter(name: 'A', systemId: 'd');
    expect(c.attributes, {'Força': 1, 'Agilidade': 1});
    await _pumpSheet(tester, state, c.id);
    expect(find.text('1d12'), findsNWidgets(2));
    expect(find.text('12d12'), findsNothing);
    await _finish(tester);
  });

  testWidgets('modo dados com total 5: ficha nova com 0 (selo "2d12 ▼", "Pontos: 0 de 5" sem vermelho)', (tester) async {
    final state = await _state();
    state.systems.insert(0, _system('p', dice: true, total: 5));
    final c = await state.addCharacter(name: 'A', systemId: 'p');
    expect(c.attributes, {'Força': 0, 'Agilidade': 0});
    await _pumpSheet(tester, state, c.id);
    expect(find.text('2d12 ▼'), findsNWidgets(2));
    final points = tester.widget<Text>(find.byKey(const ValueKey('attribute-points-total')));
    expect(points.data, 'Pontos: 0 de 5');
    final context = tester.element(find.byKey(const ValueKey('attribute-points-total')));
    expect(points.style?.color, isNot(Theme.of(context).colorScheme.error));
    await _finish(tester);
  });

  test('atributo novo no sistema (modo dados com total) entra com 0 nas fichas; os outros não mudam', () async {
    final state = await _state();
    state.systems.insert(0, _system('p', dice: true, total: 5));
    final c = await state.addCharacter(name: 'A', systemId: 'p');
    c.attributes['Força'] = 3;
    final updated = _system('p', dice: true, total: 5)..attributes.add('Vontade');
    await state.updateSystem(updated);
    expect(state.characters.firstWhere((x) => x.id == c.id).attributes, {'Força': 3, 'Agilidade': 0, 'Vontade': 0});
  });

  test('fichas existentes não mudam ao carregar (sem migração)', () async {
    final first = await _state();
    first.systems.insert(0, _system('d', dice: true));
    first.characters.add(Character(id: 'old', name: 'Antiga', systemId: 'd', attributes: {'Força': 10, 'Agilidade': 4}));
    await first.save();
    final prefs = await SharedPreferences.getInstance();
    final saved = <String, Object>{for (final k in prefs.getKeys()) k: prefs.get(k)!};
    final second = await _state(prefs: saved);
    final old = second.characters.firstWhere((c) => c.id == 'old');
    expect(old.attributes, {'Força': 10, 'Agilidade': 4});
  });

  for (final (label, total, expected) in [('sem total', 0, 1), ('com total 5', 5, 0)]) {
    testWidgets('NPC novo no Mestre (modo dados $label) segue a mesma regra: $expected', (tester) async {
      tester.view.physicalSize = const Size(600, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state(prefs: {'master_tools_enabled': true});
      state.systems.insert(0, _system('d', dice: true, total: total));
      state.campaigns.add(Campaign(id: 'c1', name: 'Mesa'));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const MasterScreen()),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('NPCs')));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.text('Adicionar').hitTestable().first);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.text('Criar NPC / Monstro'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'Goblin');
      await tester.tap(find.text('Criar ficha'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final npc = state.campaigns.single.npcSheets.single;
      expect((npc['sheet'] as Map)['attributes'], {'Força': expected, 'Agilidade': expected});
      await _finish(tester);
    });
  }
}
