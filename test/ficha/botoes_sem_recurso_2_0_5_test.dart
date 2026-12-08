// 2.0.5 — botões de ação sem recurso (Atacar/Lançar/Usar): continuam
// apagados, mas o toque neles não abre a descrição nem faz a ação; mostra um
// aviso com o motivo. Com recurso, a ação funciona como antes. E o card de
// status do painel vira tabela (ícone | rótulo | valor alinhados).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/widgets/detail_panel.dart';
import 'package:rpg_sheet_app/widgets/grimorio_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

Character _sheet({int ammo = 0, int pm = 1, int potions = 0}) => Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'sys',
      resourceValues: {'Vida': 10, 'PM': pm},
      resourceMaxValues: {'Vida': 10, 'PM': 12},
      inventory: ['Pistola de pederneira', 'Poção de cura'],
      inventoryDescriptions: {'Pistola de pederneira': 'Arma de fogo.', 'Poção de cura': ''},
      inventoryDetails: {
        'Pistola de pederneira': {'category': 'Arma', 'damage': '2d6', 'usesAmmo': true, 'ammo': ammo, 'ammoMax': 3},
        'Poção de cura': {'category': 'Consumível', 'quantity': potions, 'effectResource': 'Vida', 'effectValue': 2},
      },
      abilities: ['Bola de Fogo'],
      abilityDescriptions: {'Bola de Fogo': 'Explode.'},
      abilityDetails: {
        'Bola de Fogo': {'category': 'Magia', 'damage': '8d6', 'cost': 2, 'resource': 'PM', 'durationType': 'instant', 'showInScene': true},
      },
    );

Future<Character> _pump(WidgetTester tester, Character c, {Size size = const Size(800, 5000), double textScale = 1.0}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', resources: ['Vida', 'PM']));
  state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await _settle(tester);
  return c;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  GrimorioNotices.dismiss();
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

Finder get _quickActions => find.byKey(const ValueKey('general-item-quickActions'));
Finder get _panel => find.byKey(const ValueKey('item-details'));

Finder _card(String name) => find.ancestor(of: find.descendant(of: _quickActions, matching: find.text(name)), matching: find.byType(Card)).first;

void main() {
  for (final (name, label, title, detail) in [
    ('Pistola de pederneira', 'Atacar', 'Sem munição', 'Recarregue a Pistola de pederneira.'),
    ('Bola de Fogo', 'Lançar', 'PM insuficiente', 'Precisa de 2, você tem 1.'),
    ('Poção de cura', 'Usar', 'Sem unidades', 'Não há mais Poção de cura no inventário.'),
  ]) {
    testWidgets('sem recurso, "$label" em $name: aviso com o motivo, sem descrição e sem ação', (tester) async {
      final c = await _pump(tester, _sheet());
      final before = jsonEncode(c.toJson());
      final button = find.descendant(of: _card(name), matching: find.text(label));
      // Continua apagado.
      final filled = tester.widget<ButtonStyleButton>(find.ancestor(of: button, matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)).first);
      expect(filled.onPressed, isNull);
      await tester.tap(button);
      await _settle(tester);
      expect(_panel, findsNothing, reason: 'não abre a descrição');
      final notice = find.byKey(const ValueKey('grimorio-notice-warning'));
      expect(notice, findsOneWidget);
      expect(find.descendant(of: notice, matching: find.text(title)), findsOneWidget);
      expect(find.descendant(of: notice, matching: find.text(detail)), findsOneWidget);
      expect(jsonEncode(c.toJson()), before, reason: 'nada muda');
      // O resto do cartão continua abrindo a descrição.
      GrimorioNotices.dismiss();
      await tester.tap(find.descendant(of: _card(name), matching: find.text(name)));
      await _settle(tester);
      expect(_panel, findsOneWidget);
      await _finish(tester);
    });
  }

  testWidgets('com recurso: Atacar, Lançar e Usar fazem a ação, sem aviso e sem descrição', (tester) async {
    final c = await _pump(tester, _sheet(ammo: 2, pm: 5, potions: 2));
    await tester.tap(find.descendant(of: _card('Bola de Fogo'), matching: find.text('Lançar')));
    await _settle(tester);
    expect(c.resourceValues['PM'], 3);
    await tester.tap(find.descendant(of: _card('Pistola de pederneira'), matching: find.text('Atacar')));
    await _settle(tester);
    expect(c.inventoryDetails['Pistola de pederneira']!['ammo'], 1);
    await tester.tap(find.descendant(of: _card('Poção de cura'), matching: find.text('Usar')));
    await _settle(tester);
    expect(c.inventoryDetails['Poção de cura']!['quantity'], 1);
    expect(_panel, findsNothing);
    expect(find.byType(GrimorioNoticeCard), findsNothing);
    await _finish(tester);
  });

  testWidgets('Recarregar sem munição no inventário: mesmo texto, no aviso do Grimório', (tester) async {
    final c = _sheet();
    c.inventory.add('Balas');
    c.inventoryDetails['Balas'] = {'category': 'Munição', 'quantity': 0};
    c.inventoryDetails['Pistola de pederneira']!['ammoItem'] = 'Balas';
    await _pump(tester, c);
    await tester.tap(find.descendant(of: _card('Pistola de pederneira'), matching: find.byTooltip('Recarregar')));
    await _settle(tester);
    expect(find.descendant(of: find.byKey(const ValueKey('grimorio-notice-warning')), matching: find.text('Sem Balas no inventário.')), findsOneWidget);
    expect(_panel, findsNothing);
    await _finish(tester);
  });

  for (final (size, scale) in [(const Size(320, 568), 1.0), (const Size(320, 568), 2.0), (const Size(390, 844), 1.0)]) {
    testWidgets('card de status (${size.width.toInt()} px, texto $scale): ícones e rótulos alinhados, sem estouro', (tester) async {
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
      await _pump(tester, _sheet(ammo: 2, pm: 5, potions: 2), size: const Size(800, 12000), textScale: scale);
      await tester.tap(find.descendant(of: _quickActions, matching: find.text('Bola de Fogo')));
      await _settle(tester);
      tester.view.physicalSize = size;
      await _settle(tester);
      FlutterError.onError = previous;
      expect(overflows, isEmpty);
      final card = find.descendant(of: _panel, matching: find.byType(DetailStatusCard));
      expect(card, findsOneWidget);
      final rows = find.descendant(of: card, matching: find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('item-details-row-')));
      expect(rows.evaluate().length, greaterThanOrEqualTo(3));
      final iconXs = <double>{}, labelXs = <double>{}, valueXs = <double>{}, rights = <double>{};
      Rect part(Element row, String key) => tester.getRect(find.descendant(of: find.byWidget(row.widget), matching: find.byKey(ValueKey(key))));
      for (final row in rows.evaluate()) {
        iconXs.add(part(row, 'detail-status-icon').left.roundToDouble());
        labelXs.add(part(row, 'detail-status-label').left.roundToDouble());
        valueXs.add(part(row, 'detail-status-value').left.roundToDouble());
        rights.add(part(row, 'detail-status-value').right.roundToDouble());
        // Rótulo antes do valor (ordem dos textos mantida).
        final texts = tester.widgetList<Text>(find.descendant(of: find.byWidget(row.widget), matching: find.byType(Text))).toList();
        expect(texts.length, greaterThanOrEqualTo(2));
      }
      expect(iconXs.length, 1, reason: 'todos os ícones no mesmo x');
      expect(labelXs.length, 1, reason: 'todos os rótulos no mesmo x');
      expect(valueXs.length, 1, reason: 'todos os valores no mesmo x');
      // Bloco centralizado no card.
      final cardRect = tester.getRect(card);
      expect((iconXs.first - cardRect.left) - (cardRect.right - rights.first), closeTo(0, 2));
      expect(overflows, isEmpty);
      await _finish(tester);
    });
  }
}
