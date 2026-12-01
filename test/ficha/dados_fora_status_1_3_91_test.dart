// 1.3.91 — no modo dados, o selo "2d12" também no Em Cena, na imagem de
// compartilhar e no resumo em texto; e o seletor de pontos na ficha do NPC.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/campaigns/npc_sheet_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_share_image.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/rpg_file_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

RpgSystem _system({bool dice = true, int total = 0}) => RpgSystem(
      id: 'sys',
      name: 'Pirata',
      attributes: ['Têmpera', 'Engenho', 'Malícia'],
      attributeMode: dice ? 'dice' : 'value',
      attributePointsTotal: total,
    );

Character _sheet() => Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: {'Têmpera': 2, 'Engenho': 0, 'Malícia': 9});

Future<AppState> _state(RpgSystem system) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, system);
  return state;
}

Future<void> _settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  test('resumo em texto: "• Têmpera: 2d12" no modo dados; o número no modo valor', () {
    final dice = RpgFileService.characterSummaryText(_sheet(), _system());
    expect(dice, contains('• Têmpera: 2d12'));
    expect(dice, contains('• Engenho: 2d12 ▼'), reason: '1.3.92: regra do 0 no selo');
    expect(dice, contains('• Malícia: 4d12'), reason: 'limitado ao máximo (4)');
    final value = RpgFileService.characterSummaryText(_sheet(), _system(dice: false));
    expect(value, contains('• Têmpera: 2'));
    expect(value, contains('• Malícia: 9'));
    expect(value, isNot(contains('d12')));
  });

  for (final dice in [true, false]) {
    testWidgets('Em Cena: medalhões ${dice ? '"2d12"' : 'com o número'}', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state(_system(dice: dice));
      state.characters.add(_sheet());
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
      ));
      await _settle(tester);
      // 1.3.92: medalhões compactos no lugar dos chips; o selo mostra o valor.
      final tempera = find.byKey(const ValueKey('em-cena-attribute-Têmpera'));
      await tester.ensureVisible(tempera);
      expect(find.descendant(of: tempera, matching: find.text(dice ? '2d12' : '2')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('em-cena-attribute-Malícia')), matching: find.text(dice ? '4d12' : '9')), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('imagem de compartilhar: ${dice ? '"2d12"' : 'o número'}', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state(_system(dice: dice));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: Scaffold(body: SingleChildScrollView(child: CharacterShareCard(character: _sheet(), system: _system(dice: dice))))),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(dice ? '2d12' : '2'), findsWidgets);
      expect(find.text(dice ? '4d12' : '9'), findsWidgets);
      await _finish(tester);
    });
  }

  group('ficha do NPC: seletor de pontos no modo dados', () {
    Future<Character Function()> pumpNpc(WidgetTester tester, RpgSystem system) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state(system);
      final sheet = Character(id: 'n1', name: 'Orc', systemId: 'sys', attributes: {'Têmpera': 2, 'Engenho': 1, 'Malícia': 0});
      state.campaigns.add(Campaign(id: 'c1', name: 'Mesa', npcSheets: [
        {'id': 'n1', 'name': 'Orc', 'kind': 'Monstro', 'sheet': sheet.toJson()},
      ]));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const NpcSheetScreen(campaignId: 'c1', npcId: 'n1')),
      ));
      await _settle(tester);
      return () => Character.fromJson(Map<String, dynamic>.from(state.campaigns.single.npcSheets.single['sheet'] as Map));
    }

    testWidgets('0 ao máximo; salvar grava os pontos', (tester) async {
      final saved = await pumpNpc(tester, _system());
      final chip = find.widgetWithText(ActionChip, 'Têmpera: 2d12');
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await _settle(tester, 4);
      expect(find.text('Rola 2d12 e fica com o maior'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.byKey(const ValueKey('attribute-points-plus')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('attribute-points-plus')));
      await tester.pump();
      expect(tester.widget<IconButton>(find.byKey(const ValueKey('attribute-points-plus'))).onPressed, isNull, reason: 'máximo 4');
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      await _settle(tester);
      expect(saved().attributes['Têmpera'], 4);
      expect(find.widgetWithText(ActionChip, 'Têmpera: 4d12'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('respeita o total de pontos', (tester) async {
      await pumpNpc(tester, _system(total: 4));
      final chip = find.widgetWithText(ActionChip, 'Têmpera: 2d12');
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await _settle(tester, 4);
      final plus = find.byKey(const ValueKey('attribute-points-plus'));
      await tester.tap(plus);
      await tester.pump();
      expect(tester.widget<IconButton>(plus).onPressed, isNull, reason: '3 + 1 (Engenho) = 4, o total');
      expect(find.text('Pontos: 4 de 4'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('modo valor continua com o campo de texto', (tester) async {
      await pumpNpc(tester, _system(dice: false));
      final chip = find.widgetWithText(ActionChip, 'Têmpera: 2');
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await _settle(tester, 4);
      expect(find.text('Atributo Têmpera'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byKey(const ValueKey('attribute-points-plus')), findsNothing);
      await _finish(tester);
    });
  });
}
