// 1.3.99 — arma branca não pede munição: detector pelo nome, interruptor
// "Usa munição" no editor (o toque manual prevalece) e Em Cena sem
// "Recarregar" para arma que não usa munição.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/utils/weapon_ammo.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, Character c) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: CharacterScreen(characterId: c.id)),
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

Future<void> _openInventory(WidgetTester tester) async {
  final tab = find.text('Inventário').first;
  await tester.ensureVisible(tab);
  await tester.tap(tab);
  await _settle(tester);
}

bool _switchOn(WidgetTester tester) => tester.widget<SwitchListTile>(find.byKey(const ValueKey('item-uses-ammo'))).value;

Finder get _nameField => find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)).first;

void main() {
  group('detector weaponUsesAmmo', () {
    for (final name in ['Pistola de pederneira', 'Mosquete', 'Arco curto', 'Besta pesada', 'PISTOLAS gêmeas', 'Canhão de mão', 'Revólver', 'Arma de fogo antiga', 'Zarabatana', 'Funda']) {
      test('"$name" → usa munição', () => expect(weaponUsesAmmo(name), isTrue));
    }
    for (final name in ['Machado curto + adaga', 'Sabre', 'Arcoíris', 'Espada longa', 'Bestial', 'Arcos-íris quebrado', 'Fundação', '']) {
      test('"$name" → não usa', () => expect(weaponUsesAmmo(name), isFalse));
    }
  });

  group('compatibilidade (armas antigas sem usesAmmo)', () {
    test('ammoMax > 0 ou estoque vinculado → usa; senão, pelo nome', () {
      expect(itemUsesAmmo('Machado', {'category': 'Arma', 'ammoMax': 5}), isTrue);
      expect(itemUsesAmmo('Machado', {'category': 'Arma', 'ammoItem': 'Flechas'}), isTrue);
      expect(itemUsesAmmo('Machado', {'category': 'Arma'}), isFalse);
      expect(itemUsesAmmo('Pistola', {'category': 'Arma'}), isTrue);
      expect(itemUsesAmmo('Pistola', {'category': 'Arma', 'usesAmmo': false}), isFalse, reason: 'o salvo prevalece');
      expect(itemUsesAmmo('Machado', {'category': 'Arma', 'usesAmmo': true}), isTrue);
    });
  });

  testWidgets('editor: nome de arma branca desliga e esconde; arma de fogo liga e mostra; o toque manual prevalece; salvar desligado grava zeros', (tester) async {
    final c = Character(id: 'p1', name: 'Ana', inventory: ['Machado curto + adaga'], inventoryDetails: {'Machado curto + adaga': {'category': 'Arma', 'damage': '1d6'}});
    await _pump(tester, c);
    await _openInventory(tester);
    await tester.tap(find.text('Machado curto + adaga'));
    await _settle(tester);
    expect(_switchOn(tester), isFalse);
    expect(find.text('Munição atual'), findsNothing);
    expect(find.text('Munição máxima'), findsNothing);
    expect(find.text('Estoque de munição vinculado'), findsNothing);
    // Nome de arma de fogo: liga e mostra os campos.
    await tester.enterText(_nameField, 'Pistola de pederneira');
    await tester.pump();
    expect(_switchOn(tester), isTrue);
    expect(find.text('Munição atual'), findsOneWidget);
    expect(find.text('Munição máxima'), findsOneWidget);
    expect(find.text('Estoque de munição vinculado'), findsOneWidget);
    // Desliga à mão: um nome de arma de fogo não liga de novo.
    await tester.tap(find.byKey(const ValueKey('item-uses-ammo')));
    await tester.pump();
    expect(_switchOn(tester), isFalse);
    await tester.enterText(_nameField, 'Mosquete');
    await tester.pump();
    expect(_switchOn(tester), isFalse, reason: 'o toque manual prevalece');
    expect(find.text('Munição atual'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await _settle(tester);
    final saved = c.inventoryDetails['Mosquete']!;
    expect(saved['usesAmmo'], isFalse);
    expect(saved['ammo'], 0);
    expect(saved['ammoMax'], 0);
    expect(saved['ammoItem'], '');
    await _finish(tester);
  });

  testWidgets('editor: arma nova com nome de arco liga; ligado grava usesAmmo true com a munição digitada', (tester) async {
    final c = Character(id: 'p1', name: 'Ana', inventory: ['Arco curto'], inventoryDetails: {'Arco curto': {'category': 'Arma'}});
    await _pump(tester, c);
    await _openInventory(tester);
    await tester.tap(find.text('Arco curto'));
    await _settle(tester);
    expect(_switchOn(tester), isTrue, reason: 'arma antiga sem usesAmmo: pelo nome');
    await tester.enterText(find.widgetWithText(TextField, 'Munição atual'), '4');
    await tester.enterText(find.widgetWithText(TextField, 'Munição máxima'), '6');
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await _settle(tester);
    final saved = c.inventoryDetails['Arco curto']!;
    expect(saved['usesAmmo'], isTrue);
    expect(saved['ammo'], 4);
    expect(saved['ammoMax'], 6);
    await _finish(tester);
  });

  testWidgets('arma antiga com ammoMax > 0 sem usesAmmo continua com munição (lista e Recarregar)', (tester) async {
    final c = Character(id: 'p1', name: 'Ana', inventory: ['Machado'], inventoryDetails: {'Machado': {'category': 'Arma', 'ammo': 1, 'ammoMax': 3}});
    await _pump(tester, c);
    expect(find.byTooltip('Recarregar'), findsOneWidget);
    expect(find.text('Munição 1/3'), findsOneWidget);
    await _openInventory(tester);
    expect(find.textContaining('Munição 1/3'), findsWidgets);
    expect(c.inventoryDetails['Machado']!.containsKey('usesAmmo'), isFalse, reason: 'sem migração ao carregar');
    await _finish(tester);
  });

  testWidgets('Em Cena e lista: arma branca sem contagem, sem "Recarregar" e sem "Reserva"', (tester) async {
    final c = Character(id: 'p1', name: 'Ana', inventory: ['Sabre', 'Flechas'], inventoryDetails: {
      // Arma branca salva pela 1.3.99 (com restos antigos ignorados).
      'Sabre': {'category': 'Arma', 'usesAmmo': false, 'ammo': 2, 'ammoMax': 3, 'ammoItem': 'Flechas'},
      'Flechas': {'category': 'Munição', 'quantity': 10},
    });
    await _pump(tester, c);
    expect(find.text('Atacar'), findsOneWidget);
    expect(find.byTooltip('Recarregar'), findsNothing);
    expect(find.textContaining('Munição'), findsNothing);
    expect(find.textContaining('Reserva'), findsNothing);
    // Atacar não gasta munição.
    await tester.tap(find.text('Atacar'));
    await _settle(tester);
    expect(c.inventoryDetails['Sabre']!['ammo'], 2);
    await _openInventory(tester);
    expect(find.textContaining('Munição 2/3'), findsNothing);
    expect(find.textContaining('Reserva'), findsNothing);
    await _finish(tester);
  });
}
