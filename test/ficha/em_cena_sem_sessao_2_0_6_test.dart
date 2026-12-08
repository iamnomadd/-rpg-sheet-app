// 2.0.6 — o Em Cena não tem mais o card "Sessão" (ampulheta, "Nível N" e os
// atalhos "1 arma/2 magias/1 consumível"). Os outros cards continuam, e uma
// ordem salva antiga com 'sessionOverview' é aceita (o id é ignorado).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, Character c, {Size size = const Size(390, 6000)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', resources: ['Vida', 'Energia'], attributes: ['Força']));
  state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Character _sheet({List<String> order = const []}) => Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'sys',
      level: 4,
      resourceValues: {'Vida': 10, 'Energia': 5},
      resourceMaxValues: {'Vida': 10, 'Energia': 5},
      inventory: ['Espada'],
      inventoryDetails: {'Espada': {'category': 'Arma', 'damage': '1d8'}},
      abilities: ['Bola de Fogo'],
      abilityDetails: {'Bola de Fogo': {'category': 'Magia', 'cost': 1, 'resource': 'Energia'}},
      generalOrder: order,
    );

void main() {
  testWidgets('sem o card Sessão nem os atalhos; os outros cards continuam', (tester) async {
    await _pump(tester, _sheet());
    expect(find.byKey(const ValueKey('general-session-overview')), findsNothing);
    expect(find.byKey(const ValueKey('general-item-sessionOverview')), findsNothing);
    expect(find.text('Sessão'), findsNothing);
    expect(find.textContaining('1 arma'), findsNothing);
    expect(find.textContaining('1 magia'), findsNothing);
    expect(find.textContaining('consumíve'), findsNothing);
    for (final id in ['combatCharacter', 'health', 'conditions', 'quickActions', 'attributes']) {
      expect(find.byKey(ValueKey('general-item-$id')), findsOneWidget, reason: id);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('ordem salva antiga com "sessionOverview": ignorado, o resto na ordem salva', (tester) async {
    await _pump(tester, _sheet(order: ['sessionOverview', 'attributes', 'health']));
    expect(find.byKey(const ValueKey('general-item-sessionOverview')), findsNothing);
    final attributes = tester.getRect(find.byKey(const ValueKey('general-item-attributes')));
    final health = tester.getRect(find.byKey(const ValueKey('general-item-health')));
    expect(attributes.top, lessThan(health.top));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Personalizar não lista mais "Sessão"', (tester) async {
    await _pump(tester, _sheet(), size: const Size(390, 1200));
    await tester.tap(find.byTooltip('Personalizar').first);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.widgetWithText(SwitchListTile, 'Sessão'), findsNothing);
    expect(find.widgetWithText(SwitchListTile, 'Atributos'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
