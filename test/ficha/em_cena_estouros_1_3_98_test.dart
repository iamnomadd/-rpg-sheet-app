// 1.3.98 — cartões do Em Cena sem estouro com texto grande em tela estreita
// (sem filtrar por arquivo) e, em 360 px com texto 1.0 e 1.15, com os mesmos
// tamanhos e posições de antes (medidos na main da 1.3.97).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Retângulos [left, top, width, height] medidos na main (1.3.97), antes da
/// correção, com esta mesma ficha em 360 px.
const _before = <String, Map<String, List<double>>>{
  '1.0': {
    "general-abilities": [16.0, 1030.17, 328.0, 164.0],
    "general-attributes": [16.0, 856.0, 328.0, 164.17],
    "general-conditions": [16.0, 1960.17, 328.0, 206.0],
    "general-energy": [16.0, 480.0, 328.0, 102.0],
    "general-health": [16.0, 368.0, 328.0, 102.0],
    "general-inventory": [16.0, 1204.17, 328.0, 128.0],
    "general-item-abilities": [16.0, 1030.17, 328.0, 174.0],
    "general-item-attributes": [16.0, 856.0, 328.0, 174.17],
    "general-item-combatCharacter": [16.0, 1530.17, 328.0, 430.0],
    "general-item-conditions": [16.0, 1960.17, 328.0, 216.0],
    "general-item-energy": [16.0, 480.0, 328.0, 376.0],
    "general-item-health": [16.0, 368.0, 328.0, 112.0],
    "general-item-inventory": [16.0, 1204.17, 328.0, 138.0],
    "general-item-quickActions": [16.0, 2176.17, 328.0, 322.0],
    "general-item-sessionOverview": [16.0, 1342.17, 328.0, 188.0],
    "general-resource-Pontos de Determinação": [16.0, 704.0, 328.0, 142.0],
    "general-resource-Sanidade": [16.0, 592.0, 328.0, 102.0],
    "general-session-overview": [16.0, 1342.17, 328.0, 178.0],
    "pill:0 consumíveis#0": [60.0, 1448.17, 162.5, 16.0],
    "pill:1 arma#0": [60.0, 1411.17, 75.0, 16.0],
    "pill:1 magia#0": [182.0, 1411.17, 87.5, 16.0],
    "pill:3 negativos#0": [60.0, 1485.17, 137.5, 16.0],
    "text:17 / 24#0": [175.9, 390.0, 114.1, 24.0],
    "text:3 / 5#0": [208.5, 746.0, 81.5, 24.0],
    "text:40 / 60#0": [175.9, 614.0, 114.1, 24.0],
    "text:8 / 12#0": [192.2, 502.0, 97.8, 24.0],
    "text:Atacar#0": [230.2, 2280.17, 85.8, 20.0],
    "text:Atributos#0": [78.0, 880.0, 128.25, 20.0],
    "text:Lançar#0": [230.2, 2416.17, 85.8, 20.0],
    "text:Nível 12#0": [217.2, 1364.17, 112.8, 20.0],
    "text:Pontos de Determinação#0": [78.0, 718.0, 90.5, 80.0],
    "text:Sessão#0": [78.0, 1364.17, 139.2, 20.0],
  },
  '1.15': {
    "general-abilities": [16.0, 1203.5105, 328.0, 251.0],
    "general-attributes": [16.0, 1026.0, 328.0, 167.5105],
    "general-conditions": [16.0, 2309.5105, 328.0, 209.0],
    "general-energy": [16.0, 511.0, 328.0, 131.0],
    "general-health": [16.0, 393.0, 328.0, 108.0],
    "general-inventory": [16.0, 1464.5105, 328.0, 205.0],
    "general-item-abilities": [16.0, 1203.5105, 328.0, 261.0],
    "general-item-attributes": [16.0, 1026.0, 328.0, 177.5105],
    "general-item-combatCharacter": [16.0, 1873.5105, 328.0, 436.0],
    "general-item-conditions": [16.0, 2309.5105, 328.0, 219.0],
    "general-item-energy": [16.0, 511.0, 328.0, 515.0],
    "general-item-health": [16.0, 393.0, 328.0, 118.0],
    "general-item-inventory": [16.0, 1464.5105, 328.0, 215.0],
    "general-item-quickActions": [16.0, 2528.5105, 328.0, 389.0],
    "general-item-sessionOverview": [16.0, 1679.5105, 328.0, 194.0],
    "general-resource-Pontos de Determinação": [16.0, 816.0, 328.0, 200.0],
    "general-resource-Sanidade": [16.0, 652.0, 328.0, 154.0],
    "general-session-overview": [16.0, 1679.5105, 328.0, 184.0],
    "pill:0 consumíveis#0": [60.0, 1787.5105, 185.8594, 18.0],
    "pill:1 arma#0": [60.0, 1748.5105, 85.7812, 18.0],
    "pill:1 magia#0": [192.7812, 1748.5105, 100.0781, 18.0],
    "pill:3 negativos#0": [60.0, 1826.5105, 157.2656, 18.0],
    "text:17 / 24#0": [159.1656, 416.0, 130.8344, 28.0],
    "text:3 / 5#0": [196.5469, 885.0, 93.4531, 28.0],
    "text:40 / 60#0": [159.1656, 698.0, 130.8344, 28.0],
    "text:8 / 12#0": [177.8562, 545.5, 112.1438, 28.0],
    "text:Atacar#0": [217.6375, 2647.0105, 98.3625, 23.0],
    "text:Atributos#0": [78.0, 1048.5, 147.0938, 23.0],
    "text:Lançar#0": [217.6375, 2816.5105, 98.3625, 23.0],
    "text:Nível 12#0": [200.45, 1700.0105, 129.55, 23.0],
    "text:Pontos de Determinação#0": [78.0, 830.0, 78.5469, 138.0],
    "text:Sessão#0": [78.0, 1700.0105, 122.45, 23.0],
  },
};

/// Ficha completa: 4 recursos, 5 atributos, 3 condições, ações (arma e
/// magia), deslocamento e nome longo.
Character _sheet() => Character(
      id: 'p1',
      name: 'Aldebaran Montenegro de Vasconcelos Albuquerque',
      systemId: 'sys',
      race: 'Meio-elfo',
      className: 'Feiticeiro',
      movement: 10.5,
      level: 12,
      attributes: {'Força': 14, 'Destreza': 12, 'Constituição': 13, 'Inteligência': 18, 'Carisma': 10},
      resourceValues: {'Vida': 17, 'Energia': 8, 'Sanidade': 40, 'Pontos de Determinação': 3},
      resourceMaxValues: {'Vida': 24, 'Energia': 12, 'Sanidade': 60, 'Pontos de Determinação': 5},
      conditions: ['Envenenado', 'Atordoado', 'Amedrontado'],
      abilities: ['Bola de Fogo'],
      abilityDetails: {'Bola de Fogo': {'category': 'Magia', 'damage': '8d6', 'cost': 3, 'resource': 'Energia'}},
      inventory: ['Espada longa'],
      inventoryDetails: {'Espada longa': {'category': 'Arma', 'damage': '1d8'}},
    );

Future<void> _pump(WidgetTester tester, {required double width, required double textScale, double height = 6000}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema de Teste', attributes: ['Força', 'Destreza', 'Constituição', 'Inteligência', 'Carisma'], resources: ['Vida', 'Energia', 'Sanidade', 'Pontos de Determinação'], skills: ['Atletismo']));
  state.characters.add(_sheet());
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Os mesmos retângulos medidos na main: cartões "general-*", valores dos
/// recursos, títulos, botões das ações e pílulas do Sessão.
Map<String, List<double>> _measure(WidgetTester tester) {
  final rects = <String, List<double>>{};
  for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('general-')).evaluate()) {
    final box = e.renderObject;
    if (box is! RenderBox || !box.hasSize) continue;
    final r = box.localToGlobal(Offset.zero) & box.size;
    rects[(e.widget.key! as ValueKey<String>).value] = [r.left, r.top, r.width, r.height];
  }
  for (final t in ['17 / 24', '8 / 12', '40 / 60', '3 / 5', 'Sessão', 'Nível 12', 'Atributos', 'Lançar', 'Atacar', 'Usar', 'Pontos de Determinação']) {
    final f = find.text(t);
    for (var i = 0; i < f.evaluate().length; i++) {
      final r = tester.getRect(f.at(i));
      rects['text:$t#$i'] = [r.left, r.top, r.width, r.height];
    }
  }
  for (final t in ['1 arma', '1 magia', '0 consumíveis', '3 negativos']) {
    final f = find.textContaining(t);
    for (var i = 0; i < f.evaluate().length; i++) {
      final r = tester.getRect(f.at(i));
      rects['pill:$t#$i'] = [r.left, r.top, r.width, r.height];
    }
  }
  return rects;
}

void main() {
  for (final scale in [1.15, 2.0]) {
    testWidgets('320 px com texto $scale: nenhum estouro no Em Cena (sem filtro), botões e valores dentro da tela', (tester) async {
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
      await _pump(tester, width: 320, textScale: scale);
      // Os cartões de conteúdo estão na tela.
      for (final key in ['general-health', 'general-energy', 'general-attributes', 'general-session-overview', 'general-conditions', 'general-item-quickActions', 'general-item-combatCharacter']) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
      // Valores e botões continuam visíveis, dentro da tela, com toque >= 40 px.
      for (final value in ['17 / 24', '8 / 12', '40 / 60', '3 / 5']) {
        final rect = tester.getRect(find.text(value));
        expect(rect.width, greaterThan(0), reason: value);
        expect(rect.right, lessThanOrEqualTo(320), reason: value);
      }
      for (final label in ['Lançar', 'Atacar']) {
        final button = find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)).first;
        final rect = tester.getRect(button);
        expect(rect.right, lessThanOrEqualTo(320), reason: label);
        expect(rect.height, greaterThanOrEqualTo(40), reason: label);
      }
      for (final icon in [Icons.remove, Icons.add]) {
        for (final e in find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)).evaluate()) {
          final size = (e.renderObject! as RenderBox).size;
          expect(size.width, greaterThanOrEqualTo(40));
          expect(size.height, greaterThanOrEqualTo(40));
        }
      }
      await _finish(tester);
      FlutterError.onError = previous;
      expect(overflows, isEmpty);
    });
  }

  for (final scale in [1.0, 1.15]) {
    testWidgets('360 px com texto $scale: tamanhos e posições iguais aos de antes da correção', (tester) async {
      await _pump(tester, width: 360, textScale: scale);
      final now = _measure(tester);
      final before = _before['$scale']!;
      expect(now.keys.toSet(), before.keys.toSet());
      for (final entry in before.entries) {
        final rect = now[entry.key]!;
        for (var i = 0; i < 4; i++) {
          expect(rect[i], closeTo(entry.value[i], .01), reason: '${entry.key} [$i]');
        }
      }
      await _finish(tester);
    });
  }
}
