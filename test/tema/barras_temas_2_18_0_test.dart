// 2.18.0+240 — Bloco 6: card único de recurso (Em Cena e Status, inclusive
// NPC): ícone 28, nome e "atual / máximo" na mesma linha, barra de 9 px sem
// ponto, −/+ com 44×44, card de ~52 px, 10 px entre cards; tocar no nome, no
// valor ou na barra abre o mesmo ajuste. Bloco 7: tela de temas em grade de
// miniaturas desenhadas em código.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/theme.dart' show appThemes;
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/resource_card.dart';
import 'package:rpg_sheet_app/screens/settings/theme_screen.dart';
import 'package:rpg_sheet_app/screens/settings/theme_thumbnail.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state({String theme = 'vampire'}) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'theme_id': theme});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', attributes: ['Força'], resources: ['PV', 'Pacto', 'Êxtase com um nome bem comprido demais']));
  state.characters.add(Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'sys',
    attributes: {'Força': 2},
    resourceValues: {'PV': 18, 'Pacto': 2, 'Êxtase com um nome bem comprido demais': 3},
    resourceMaxValues: {'PV': 30, 'Pacto': 3, 'Êxtase com um nome bem comprido demais': 3},
  ));
  return state;
}

Future<void> _sheet(WidgetTester tester, AppState state, {double width = 390, double scale = 1.0}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme(state.themeId, false), home: const CharacterScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _status(WidgetTester tester) async {
  final tab = find.text('Status').first;
  await tester.ensureVisible(tab);
  await tester.tap(tab);
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void _checkCards(WidgetTester tester) {
  final cards = find.byType(ResourceCard);
  expect(cards, findsWidgets);
  for (final card in cards.evaluate()) {
    final finder = find.byWidget(card.widget);
    final cardBox = tester.getRect(find.descendant(of: finder, matching: find.byType(Card)).first);
    // Altura ~52 (o Card do Status inclui os 10 px de espaço embaixo).
    final margin = (card.widget as ResourceCard).margin == null ? 0 : 10;
    expect(cardBox.height - margin, closeTo(52, 1));
    final icon = find.descendant(of: finder, matching: find.byType(FittedBox)).first;
    expect(tester.getSize(icon), const Size(28, 28));
    // Ícone centralizado na altura do card.
    expect(tester.getCenter(icon).dy, closeTo(cardBox.top + (cardBox.height - margin) / 2, 1));
    expect(tester.getTopLeft(icon).dx - cardBox.left, 12);
    for (final i in [Icons.remove, Icons.add]) {
      final button = find.descendant(of: finder, matching: find.ancestor(of: find.byIcon(i), matching: find.byType(IconButton)));
      expect(tester.getSize(button.first).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(button.first).height, greaterThanOrEqualTo(44));
    }
    expect(cardBox.right - tester.getRect(find.descendant(of: finder, matching: find.byTooltip('Aumentar'))).right, closeTo(6, .5));
    final bar = find.descendant(of: finder, matching: find.byType(AbyssResourceBar));
    expect(tester.getSize(bar).height, 9);
    expect(tester.widget<AbyssResourceBar>(bar).showDot, isFalse);
    expect(find.descendant(of: finder, matching: find.byKey(const ValueKey('resource-bar-dot'))), findsNothing);
  }
}

void main() {
  testWidgets('Em Cena (celular): os cards de recurso seguem as medidas; 10 px entre eles', (tester) async {
    final state = await _state();
    await _sheet(tester, state);
    expect(find.byKey(const ValueKey('general-health')), findsOneWidget);
    expect(find.byKey(const ValueKey('general-energy')), findsOneWidget);
    _checkCards(tester);
    final a = tester.getRect(find.byKey(const ValueKey('general-energy')));
    final b = tester.getRect(find.byKey(const ValueKey('general-resource-Êxtase com um nome bem comprido demais')));
    expect(b.top - a.bottom, 10);
    await _finish(tester);
  });

  testWidgets('Status: mesmo card, chaves resource-value-…; nome longo com reticências; sem estouro', (tester) async {
    final state = await _state();
    await _sheet(tester, state, width: 320, scale: 2.0);
    await _status(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('resource-value-PV')), findsOneWidget);
    _checkCardsHeightOnlyWhenScaled(tester);
    final long = tester.widget<Text>(find.text('Êxtase com um nome bem comprido demais').last);
    expect(long.overflow, TextOverflow.ellipsis);
    expect(long.maxLines, 1);
    await _finish(tester);
  });

  testWidgets('Status (texto 1.0): medidas; tocar no nome abre o ajuste; −/+ mudam o valor', (tester) async {
    final state = await _state();
    await _sheet(tester, state);
    await _status(tester);
    _checkCards(tester);
    await tester.tap(find.byTooltip('Diminuir').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.characters.first.resourceValues['PV'], 17);
    await tester.tap(find.text('PV').last);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Valor atual'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('leitor de tela: "Ajustar <recurso>" em cada card', (tester) async {
    final handle = tester.ensureSemantics();
    final state = await _state();
    await _sheet(tester, state);
    expect(find.bySemanticsLabel('Ajustar PV'), findsOneWidget);
    expect(find.bySemanticsLabel('Ajustar Pacto'), findsOneWidget);
    handle.dispose();
    await _finish(tester);
  });

  test('Mestre e imagem da ficha continuam com a barra padrão (ponto e 14 px)', () {
    for (final f in ['lib/screens/campaigns/master_player_hud.dart', 'lib/screens/campaigns/master_player_summary.dart', 'lib/screens/character/character_share_pages.dart']) {
      final src = File(f).readAsStringSync();
      expect(src, contains('AbyssResourceBar('), reason: f);
      expect(src, isNot(contains('showDot')), reason: f);
    }
    const bar = AbyssResourceBar(value: .5);
    expect(bar.showDot, isTrue);
    expect(bar.height, 14);
  });

  group('Bloco 7: tela de temas', () {
    test('colunas: 3 no celular, mais no tablet, menos estreito ou com texto grande', () {
      expect(themeGridColumns(390 - 32 + 12, 1), 3);
      expect(themeGridColumns(360 - 32 + 12, 1), 3);
      expect(themeGridColumns(800 - 32 + 12, 1), greaterThan(3));
      expect(themeGridColumns(260 - 32 + 12, 1), lessThan(3));
      expect(themeGridColumns(390 - 32 + 12, 2), lessThan(3));
    });

    for (final width in [390.0, 900.0]) {
      testWidgets('grade em $width px: mesma ordem e nomes; selecionado com contorno branco; tocar aplica', (tester) async {
        tester.view.physicalSize = Size(width, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final handle = tester.ensureSemantics();
        final state = await _state();
        await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(theme: buildAppTheme('vampire', false), home: const ThemeScreen()),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final thumbs = find.byType(ThemeThumbnail);
        expect(thumbs.evaluate().length, appThemes.length);
        final names = [for (final preset in appThemes) tester.getTopLeft(find.text(preset.name))];
        // Mesma ordem (linha a linha, da esquerda para a direita).
        for (var i = 1; i < names.length; i++) {
          expect(names[i].dy > names[i - 1].dy || (names[i].dy == names[i - 1].dy && names[i].dx > names[i - 1].dx), isTrue);
        }
        final perRow = names.where((o) => o.dy == names.first.dy).length;
        expect(perRow, width < 600 ? 3 : greaterThan(3));
        // Sem imagens: tudo desenhado.
        expect(find.descendant(of: find.byType(ThemeScreen), matching: find.byType(Image)), findsNothing);
        final selected = tester.widget<ThemeThumbnail>(thumbs.evaluate().map((e) => find.byWidget(e.widget)).firstWhere((f) => tester.widget<ThemeThumbnail>(f).selected));
        expect(selected.themeId, 'vampire');
        final box = tester.widget<DecoratedBox>(find.descendant(of: find.byWidget(selected), matching: find.byType(DecoratedBox)).first).decoration as BoxDecoration;
        expect((box.border! as Border).top.color, Colors.white);
        expect((box.border! as Border).top.width, 2);
        expect(tester.widget<Text>(find.text('Vampírico')).style!.fontWeight, FontWeight.w700);
        // Leitor de tela: descrição e qual está selecionado.
        final vampire = appThemes.firstWhere((p) => p.id == 'vampire');
        expect(find.bySemanticsLabel('Vampírico, selecionado. ${vampire.description}'), findsOneWidget);
        expect(find.bySemanticsLabel('Tema atual: Vampírico'), findsOneWidget);
        expect(find.text(vampire.description), findsNothing);
        await tester.tap(find.text('Arcano'));
        await tester.pump();
        expect(state.themeId, 'arcane');
        handle.dispose();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }

    test('miniatura usa as cores da paleta do tema', () {
      final painter = ThemeThumbnailPainter(abyssPaletteFor('cyberpunk'));
      expect(painter.p.gold, abyssPalettes['cyberpunk']!.gold);
      expect(painter.shouldRepaint(ThemeThumbnailPainter(abyssPaletteFor('arcane'))), isTrue);
    });
  });
}

/// Com texto 2.0 a altura cresce; confere só que nada sai do card.
void _checkCardsHeightOnlyWhenScaled(WidgetTester tester) {
  for (final card in find.byType(ResourceCard).evaluate()) {
    final finder = find.byWidget(card.widget);
    final cardBox = tester.getRect(find.descendant(of: finder, matching: find.byType(Card)).first);
    for (final t in find.descendant(of: finder, matching: find.byType(RichText)).evaluate()) {
      final r = (t.renderObject! as RenderBox);
      final rect = MatrixUtils.transformRect(r.getTransformTo(null), Offset.zero & r.size);
      final text = (t.widget as RichText).text.toPlainText();
      expect(rect.right, lessThanOrEqualTo(cardBox.right + .5), reason: text);
      expect(rect.left, greaterThanOrEqualTo(cardBox.left - .5), reason: text);
    }
  }
}
