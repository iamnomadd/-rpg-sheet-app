// 1.3.92 — medalhão maior na aba Status e a regra do 0 dentro do selo.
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
import 'package:rpg_sheet_app/widgets/attribute_dice.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _names = ['Força', 'Destreza', 'Constituição', 'Inteligência', 'Sabedoria'];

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

Future<void> _pumpStatus(WidgetTester tester, RpgSystem system, Map<String, int> values, {double width = 360, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final state = await _state(system);
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: values));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await tester.pump(const Duration(milliseconds: 500));
  final tab = find.text('Status').first;
  await tester.ensureVisible(tab);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(tab);
  await _settle(tester);
}

Finder _card(String name) => find.byKey(ValueKey('attribute-card-$name'));
Finder _in(String name, Finder f) => find.descendant(of: _card(name), matching: f);

void main() {
  group('medalhão maior', () {
    testWidgets('360 px, texto 1.0: diâmetro ≥ 88 (≤ 100), arte a 85% e acima do centro, selo mais da metade para fora', (tester) async {
      await _pumpStatus(tester, RpgSystem(id: 'sys', name: 'S', attributes: _names.take(4).toList()), {for (final n in _names) n: 14});
      final medallion = _in('Força', find.byKey(const ValueKey('attribute-medallion')));
      final circle = tester.getRect(medallion);
      expect(circle.width, greaterThanOrEqualTo(88));
      expect(circle.width, lessThanOrEqualTo(100));
      final art = _in('Força', find.byKey(const ValueKey('attribute-art-Força')));
      expect(tester.getSize(art).width, closeTo(circle.width * .85, .01));
      expect(tester.getCenter(art).dy, lessThan(circle.center.dy), reason: 'arte acima do centro');
      expect((tester.getCenter(art).dy - circle.top) / circle.height, closeTo(.44, .02));
      final badge = tester.getRect(_in('Força', find.byKey(const ValueKey('attribute-value-badge'))));
      final outside = badge.bottom - circle.bottom;
      expect(outside, greaterThan(badge.height / 2), reason: 'mais da metade do selo fora do círculo');
      expect(badge.top, lessThan(circle.bottom), reason: 'o selo sobrepõe a borda de baixo');
      await _finish(tester);
    });

    for (final count in [3, 4, 5]) {
      testWidgets('$count atributos: todos os cartões e medalhões iguais', (tester) async {
        final names = _names.take(count).toList();
        await _pumpStatus(tester, RpgSystem(id: 'sys', name: 'S', attributes: names, attributeMode: 'dice'), {for (final n in names) n: n == 'Força' ? 0 : 3});
        expect({for (final n in names) tester.getSize(_card(n))}, hasLength(1));
        expect({for (final n in names) tester.getSize(_in(n, find.byKey(const ValueKey('attribute-medallion'))))}, hasLength(1));
        await _finish(tester);
      });
    }

    for (final scale in [1.15, 2.0]) {
      testWidgets('sem estouro em 320 px com texto $scale', (tester) async {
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
        await _pumpStatus(tester, RpgSystem(id: 'sys', name: 'S', attributes: _names, attributeMode: 'dice', attributeDie: 20), {for (final n in _names) n: n == 'Força' ? 0 : 4}, width: 320, textScale: scale);
        await _finish(tester);
        FlutterError.onError = previous;
        expect(overflows.where((o) => o.contains('attribute_dice.dart') || o.contains('character_status_tab.dart')), isEmpty);
      });
    }
  });

  group('regra do 0 no selo', () {
    RpgSystem dice([int die = 12]) => RpgSystem(id: 'sys', name: 'S', attributes: ['Força', 'Destreza'], attributeMode: 'dice', attributeDie: die);

    test('attributeBadgeText e a leitura', () {
      expect(attributeBadgeText(dice(), 0), '2d12 ▼');
      expect(attributeBadgeText(dice(6), 0), '2d6 ▼');
      expect(attributeBadgeText(dice(), 3), '3d12');
      expect(attributeBadgeText(RpgSystem(id: 'v', name: 'V'), 0), '0', reason: 'modo valor: o número');
      expect(attributeSemanticsLabel(dice(), 'Força', 0), 'Força, 0 pontos, rola 2d12 e fica com o menor');
      expect(attributeSemanticsLabel(dice(), 'Força', 2), 'Força, 2d12');
    });

    for (final die in [12, 6]) {
      testWidgets('aba Status: selo "2d$die ▼" (o ▼ menor e apagado), sem a linha da dica, leitura certa', (tester) async {
        final handle = tester.ensureSemantics();
        await _pumpStatus(tester, dice(die), {'Força': 0, 'Destreza': 2});
        final badge = _in('Força', find.byKey(const ValueKey('attribute-badge-text')));
        final text = tester.widget<Text>(badge);
        expect(text.textSpan!.toPlainText(), '2d$die ▼');
        final arrow = (text.textSpan! as TextSpan).children!.single as TextSpan;
        expect(arrow.text, ' ▼');
        expect(arrow.style!.fontSize, lessThan(text.style!.fontSize!));
        expect(find.text('2d$die • menor'), findsNothing);
        expect(find.byKey(const ValueKey('attribute-zero-hint')), findsNothing);
        expect(find.byKey(const ValueKey('attribute-hint-space')), findsNothing);
        expect(find.bySemanticsLabel('Força, 0 pontos, rola 2d$die e fica com o menor'), findsOneWidget);
        // Mesmo layout nos dois cartões.
        expect(tester.getSize(_in('Força', find.byKey(const ValueKey('attribute-medallion')))), tester.getSize(_in('Destreza', find.byKey(const ValueKey('attribute-medallion')))));
        handle.dispose();
        await _finish(tester);
      });
    }

    test('resumo em texto com "2d12 ▼"', () {
      final text = RpgFileService.characterSummaryText(Character(id: 'p', name: 'A', attributes: {'Força': 0, 'Destreza': 1}), dice());
      expect(text, contains('• Força: 2d12 ▼'));
    });

    testWidgets('Em Cena e imagem de compartilhar com "2d12 ▼"', (tester) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state(dice());
      final c = Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: {'Força': 0, 'Destreza': 2});
      state.characters.add(c);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
      ));
      await _settle(tester);
      expect(find.descendant(of: find.byKey(const ValueKey('em-cena-attribute-Força')), matching: find.text('2d12 ▼')), findsOneWidget);
      await _finish(tester);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: Scaffold(body: SingleChildScrollView(child: CharacterShareCard(character: c, system: dice())))),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('2d12 ▼'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('NPC com "2d12 ▼"', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state(dice());
      state.campaigns.add(Campaign(id: 'c1', name: 'Mesa', npcSheets: [
        {'id': 'n1', 'name': 'Orc', 'kind': 'Monstro', 'sheet': Character(id: 'n1', name: 'Orc', systemId: 'sys', attributes: {'Força': 0}).toJson()},
      ]));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const NpcSheetScreen(campaignId: 'c1', npcId: 'n1')),
      ));
      await _settle(tester);
      expect(find.widgetWithText(ActionChip, 'Força: 2d12 ▼'), findsOneWidget);
      await _finish(tester);
    });
  });
}
