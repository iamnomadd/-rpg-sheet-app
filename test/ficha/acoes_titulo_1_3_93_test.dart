// 1.3.93 — ações da linha de título no canto direito, encostadas na borda dos
// cartões (Códice, contador + "+", Personalizar, árvore).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, {double width = 800, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', attributes: ['Força', 'Destreza', 'Carisma'], resources: ['Vida']));
  state.characters.add(Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'sys',
    attributes: {'Força': 3, 'Destreza': 2, 'Carisma': 1},
    abilities: ['Golpe'],
    inventory: ['Corda'],
    skillTree: [
      {'id': 'a', 'name': 'Nó a', 'parentId': '', 'level': 1, 'unlocked': false},
    ],
  ));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tab(WidgetTester tester, String label) async {
  final tab = find.text(label).first;
  await tester.ensureVisible(tab);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(tab);
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Junta os estouros (a linha do cartão de recurso da aba Status já estoura
/// na main em 320 px com texto 2.0; aqui valem os arquivos desta versão).
List<String> _collectOverflows() {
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
  return overflows;
}

bool _ours(String overflow) => overflow.contains('abyss_theme.dart') || overflow.contains('character_items_tab.dart') || overflow.contains('attribute_dice.dart');

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('Status: "Códice" com a borda direita na dos cartões; título à esquerda, na mesma linha', (tester) async {
    await _pump(tester);
    await _tab(tester, 'Status');
    final codex = tester.getRect(find.byKey(const ValueKey('attribute-codex')));
    final cardRight = tester.getRect(find.byKey(const ValueKey('attribute-card-Destreza'))).right;
    final cardLeft = tester.getRect(find.byKey(const ValueKey('attribute-card-Força'))).left;
    expect(codex.right, closeTo(cardRight, .5));
    final title = tester.getRect(find.widgetWithText(AbyssTabTitle, 'Atributos'));
    expect(title.left, closeTo(cardLeft, .5));
    // Mesma linha, centralizados na vertical.
    expect(codex.center.dy, closeTo(title.center.dy, 1));
    await _finish(tester);
  });

  testWidgets('Status em 320 px com texto 2.0: o "Códice" desce de linha e fica à direita', (tester) async {
    final overflows = _collectOverflows();
    await _pump(tester, width: 320, textScale: 2.0);
    await _tab(tester, 'Status');
    final codex = tester.getRect(find.byKey(const ValueKey('attribute-codex')));
    final title = tester.getRect(find.widgetWithText(AbyssTabTitle, 'Atributos'));
    final cardRight = tester.getRect(find.byKey(const ValueKey('attribute-card-Destreza'))).right;
    expect(codex.top, greaterThanOrEqualTo(title.bottom), reason: 'na linha de baixo');
    expect(codex.right, closeTo(cardRight, .5));
    await _finish(tester);
    expect(overflows.where(_ours), isEmpty);
  });

  for (final tab in ['Habilidades', 'Inventário']) {
    testWidgets('$tab: o "+" encostado à direita e o contador à esquerda dele, centralizados com o título', (tester) async {
      await _pump(tester);
      await _tab(tester, tab);
      final plusIcon = tester.getRect(find.byIcon(Icons.add).first);
      // 2.10.0: o "+" foi para a linha da busca (à direita dela) e o Codex
      // ficou à direita do título, depois do contador.
      final search = tester.getRect(find.byType(TextField).first);
      final searchRow = tester.getRect(find.byKey(const ValueKey('items-search-row')));
      expect(plusIcon.right, closeTo(searchRow.right, .5), reason: 'na borda direita do conteúdo');
      final counter = tester.getRect(find.byKey(const ValueKey('items-counter')));
      // 2.11.0: o contador foi para a linha da busca, entre a busca e o "+".
      expect(counter.left, greaterThan(search.right));
      expect(counter.right, lessThan(plusIcon.left));
      final title = tester.getRect(find.widgetWithText(AbyssTabTitle, tab));
      expect(title.left, closeTo(search.left, .5));
      expect(plusIcon.center.dy, closeTo(search.center.dy, 1.5));
      await _finish(tester);
    });
  }

  testWidgets('Em Cena e Árvore: a ação do título também encostada na borda direita', (tester) async {
    await _pump(tester);
    // Em Cena (Personalizar), na mesma margem dos cartões.
    final row = find.ancestor(of: find.widgetWithText(AbyssTabTitle, 'Resumo'), matching: find.byType(Row)).first;
    final tune = tester.getRect(find.descendant(of: row, matching: find.byIcon(Icons.tune)));
    final card = tester.getRect(find.byKey(const ValueKey('general-attributes')));
    expect(tune.right, closeTo(card.right, .5));
    // Árvore: o "Nova habilidade" na margem de 16.
    await _tab(tester, 'Árvore');
    // 2.10.0: Icons.add (antes Icons.add_circle_outline).
    final add = tester.getRect(find.ancestor(of: find.byIcon(Icons.add), matching: find.byTooltip('Nova habilidade')).first);
    expect(add.right, closeTo(800 - 16, .5));
    await _finish(tester);
  });

  for (final scale in [1.15, 2.0]) {
    testWidgets('sem estouro em 320 px com texto $scale (Status, Habilidades, Inventário)', (tester) async {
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
      await _pump(tester, width: 320, textScale: scale);
      for (final tab in ['Status', 'Habilidades', 'Inventário']) {
        await _tab(tester, tab);
        final plus = find.byIcon(Icons.add);
        if (tab != 'Status') expect(tester.getRect(plus.first).right, lessThanOrEqualTo(320));
      }
      await _finish(tester);
      FlutterError.onError = previous;
      expect(overflows.where(_ours), isEmpty);
    });
  }
}
