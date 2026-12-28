// 1.3.98 — cartões do Em Cena sem estouro com texto grande em tela estreita
// (sem filtrar por arquivo) e, em 360 px com texto 1.0 e 1.15, com os mesmos
// tamanhos e posições de antes (medidos na main da 1.3.97).
// 2.0.6: o card Sessão saiu do Em Cena; as medidas dele e das pílulas foram
// tiradas e os cartões que vinham depois sobem a altura dele.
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
// 2.4.0: sem a barra do topo com o cabeçalho visível e com o cabeçalho novo,
// tudo sobe 52 px (texto 1.0) e 29 px (texto 1.15); tamanhos e posições
// horizontais iguais (referências recalculadas, pedido).
// 2.18.0: card único de recurso (~52 px, ícone, nome e valor na mesma linha,
// barra embaixo, −/+ à direita): referências recalculadas (pedido); os
// cartões que vêm depois das barras sobem.
const _before = <String, Map<String, List<double>>>{
  '1.0': {
    "general-abilities": [16.0, 738.17, 328.0, 164.0],
    "general-attributes": [16.0, 564.0, 328.0, 164.17],
    "general-conditions": [16.0, 1480.17, 328.0, 206.0],
    "general-energy": [16.0, 378.0, 328.0, 52.0],
    "general-health": [16.0, 316.0, 328.0, 52.0],
    "general-inventory": [16.0, 912.17, 328.0, 128.0],
    "general-item-abilities": [16.0, 738.17, 328.0, 174.0],
    "general-item-attributes": [16.0, 564.0, 328.0, 174.17],
    "general-item-combatCharacter": [16.0, 1050.17, 328.0, 430.0],
    "general-item-conditions": [16.0, 1480.17, 328.0, 216.0],
    "general-item-energy": [16.0, 378.0, 328.0, 186.0],
    "general-item-health": [16.0, 316.0, 328.0, 62.0],
    "general-item-inventory": [16.0, 912.17, 328.0, 138.0],
    "general-item-quickActions": [16.0, 1696.17, 328.0, 322.0],
    "general-resource-Pontos de Determinação": [16.0, 502.0, 328.0, 52.0],
    "general-resource-Sanidade": [16.0, 440.0, 328.0, 52.0],
    "text:17 / 24#0": [130.5, 324.0, 115.5, 24.0],
    "text:3 / 5#0": [163.5, 510.0, 82.5, 24.0],
    "text:40 / 60#0": [130.5, 448.0, 115.5, 24.0],
    "text:8 / 12#0": [147.0, 386.0, 99.0, 24.0],
    "text:Atacar#0": [230.2, 1800.17, 85.8, 20.0],
    "text:Atributos#0": [78.0, 588.0, 128.25, 20.0],
    "text:Lançar#0": [230.2, 1936.17, 85.8, 20.0],
    "text:Pontos de Determinação#0": [66.0, 510.0, 89.5, 24.0],
  },
  '1.15': {
    "general-abilities": [16.0, 805.5105, 328.0, 251.0],
    "general-attributes": [16.0, 628.0, 328.0, 167.5105],
    "general-conditions": [16.0, 1717.5105, 328.0, 209.0],
    "general-energy": [16.0, 430.0, 328.0, 56.0],
    "general-health": [16.0, 364.0, 328.0, 56.0],
    "general-inventory": [16.0, 1066.5105, 328.0, 205.0],
    "general-item-abilities": [16.0, 805.5105, 328.0, 261.0],
    "general-item-attributes": [16.0, 628.0, 328.0, 177.5105],
    "general-item-combatCharacter": [16.0, 1281.5105, 328.0, 436.0],
    "general-item-conditions": [16.0, 1717.5105, 328.0, 219.0],
    "general-item-energy": [16.0, 430.0, 328.0, 198.0],
    "general-item-health": [16.0, 364.0, 328.0, 66.0],
    "general-item-inventory": [16.0, 1066.5105, 328.0, 215.0],
    "general-item-quickActions": [16.0, 1936.5105, 328.0, 389.0],
    "general-resource-Pontos de Determinação": [16.0, 562.0, 328.0, 56.0],
    "general-resource-Sanidade": [16.0, 496.0, 328.0, 56.0],
    "text:17 / 24#0": [122.0, 372.8718, 124.0, 26.2564],
    "text:3 / 5#0": [151.5469, 570.0, 94.4531, 28.0],
    "text:40 / 60#0": [122.0, 504.8718, 124.0, 26.2564],
    "text:8 / 12#0": [132.6563, 438.0, 113.3438, 28.0],
    "text:Atacar#0": [217.6375, 2055.0105, 98.3625, 23.0],
    "text:Atributos#0": [78.0, 650.5, 147.0938, 23.0],
    "text:Lançar#0": [217.6375, 2224.5105, 98.3625, 23.0],
    "text:Pontos de Determinação#0": [66.0, 570.0, 77.5469, 28.0],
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
/// recursos, títulos e botões das ações.
Map<String, List<double>> _measure(WidgetTester tester) {
  final rects = <String, List<double>>{};
  for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('general-')).evaluate()) {
    final box = e.renderObject;
    if (box is! RenderBox || !box.hasSize) continue;
    final r = box.localToGlobal(Offset.zero) & box.size;
    rects[(e.widget.key! as ValueKey<String>).value] = [r.left, r.top, r.width, r.height];
  }
  for (final t in ['17 / 24', '8 / 12', '40 / 60', '3 / 5', 'Atributos', 'Lançar', 'Atacar', 'Usar', 'Pontos de Determinação']) {
    final f = find.text(t);
    for (var i = 0; i < f.evaluate().length; i++) {
      final r = tester.getRect(f.at(i));
      rects['text:$t#$i'] = [r.left, r.top, r.width, r.height];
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
      for (final key in ['general-health', 'general-energy', 'general-attributes', 'general-conditions', 'general-item-quickActions', 'general-item-combatCharacter']) {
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
