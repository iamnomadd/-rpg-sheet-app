// 1.3.90 — cartão de atributo em medalhão: o animal num círculo, o valor num
// selo na base e o nome em Cinzel.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_attribute_art.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 2.9.0: os ícones são decodificados no tamanho exibido (ResizeImage sobre o
// AssetImage).
AssetImage _assetImage(ImageProvider p) => (p is ResizeImage ? p.imageProvider : p) as AssetImage;

RpgSystem _system({bool dice = false}) => RpgSystem(
      id: 'sys',
      name: 'Sistema',
      attributes: ['Força', 'Destreza', 'Constituição', 'Inteligência', 'Sabedoria', 'Carisma'],
      attributeMode: dice ? 'dice' : 'value',
      attributeDie: dice ? 20 : null,
    );

Future<AppState> _pump(WidgetTester tester, {bool dice = false, int value = 18, double width = 800, double textScale = 1.0, String themeId = 'abyss'}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  final system = _system(dice: dice);
  state.systems.insert(0, system);
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: {for (final a in system.attributes) a: value}));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme(themeId, false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await tester.pump(const Duration(milliseconds: 500));
  final tab = find.text('Status').first;
  await tester.ensureVisible(tab);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(tab);
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return state;
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Finder _card(String name) => find.ancestor(of: find.byKey(ValueKey('attribute-art-$name')), matching: find.byType(Card)).first;

void main() {
  for (final themeId in ['abyss', 'vampire']) {
    testWidgets('medalhão ($themeId): arte dentro, borda de 2 px na cor de destaque, selo com o valor e nome em Cinzel', (tester) async {
      await _pump(tester, themeId: themeId);
      final palette = abyssPaletteFor(themeId);
      final card = _card('Força');
      final medallion = find.descendant(of: card, matching: find.byKey(const ValueKey('attribute-medallion')));
      expect(medallion, findsOneWidget);
      final decoration = tester.widget<Container>(medallion).decoration! as BoxDecoration;
      expect(decoration.shape, BoxShape.circle);
      expect((decoration.border! as Border).top.width, 2);
      expect((decoration.border! as Border).top.color, palette.gold);
      expect(decoration.gradient, isA<RadialGradient>());
      expect(decoration.boxShadow, isNotEmpty);
      // A arte do animal, sem tint, ≈ 75% do diâmetro.
      final art = find.descendant(of: medallion, matching: find.byKey(const ValueKey('attribute-art-Força')));
      expect(art, findsOneWidget);
      final image = tester.widget<Image>(art);
      expect(_assetImage(image.image).assetName, abyssAttributeArt('Força'));
      expect(image.color, isNull);
      // 1.3.92: a arte ocupa 85% do diâmetro.
      expect(tester.getSize(art).width, closeTo(tester.getSize(medallion).width * .85, .01));
      // Selo com o valor, encaixado na base do medalhão (sobrepondo a borda).
      final badge = find.descendant(of: card, matching: find.byKey(const ValueKey('attribute-value-badge')));
      expect(find.descendant(of: badge, matching: find.text('18')), findsOneWidget);
      final badgeRect = tester.getRect(badge);
      final medallionRect = tester.getRect(medallion);
      expect(badgeRect.top, lessThan(medallionRect.bottom));
      expect(badgeRect.bottom, greaterThan(medallionRect.bottom));
      final badgeDecoration = tester.widget<Container>(badge).decoration! as BoxDecoration;
      expect((badgeDecoration.border! as Border).top.color, palette.goldLight);
      expect(badgeDecoration.color, palette.card);
      expect(tester.widget<Text>(find.descendant(of: badge, matching: find.text('18'))).style!.fontWeight, FontWeight.w800);
      // Nome embaixo, em Cinzel, 1 linha com reticências.
      final nameText = tester.widget<Text>(find.descendant(of: card, matching: find.text('Força')));
      expect(nameText.style!.fontFamily, abyssTitleFontFamily);
      expect(nameText.maxLines, 1);
      expect(nameText.overflow, TextOverflow.ellipsis);
      expect(tester.getRect(find.descendant(of: card, matching: find.text('Força'))).top, greaterThanOrEqualTo(badgeRect.bottom));
      await _finish(tester);
    });
  }

  testWidgets('a grade continua com 2 colunas e os cards com a mesma altura', (tester) async {
    await _pump(tester);
    final a = tester.getRect(_card('Força'));
    final b = tester.getRect(_card('Destreza'));
    expect(a.top, b.top, reason: '2 por linha');
    expect(b.left - a.right, closeTo(8, .5), reason: 'espaçamento de 8');
    expect(a.height, tester.getRect(_card('Carisma')).height);
    await _finish(tester);
  });

  testWidgets('tocar no cartão abre a edição', (tester) async {
    await _pump(tester);
    await tester.tap(_card('Força'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Editar Força'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Valor'), findsOneWidget);
    await _finish(tester);
  });

  for (final scale in [1.15, 2.0]) {
    for (final dice in [false, true]) {
      testWidgets('sem estouro em 320 px com texto $scale (${dice ? 'modo dados, "4d20"' : 'modo valor, "18"'})', (tester) async {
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
        await _pump(tester, dice: dice, value: dice ? 4 : 18, width: 320, textScale: scale);
        final badge = find.descendant(of: _card('Força'), matching: find.byKey(const ValueKey('attribute-value-badge')));
        expect(find.descendant(of: badge, matching: find.text(dice ? '4d20' : '18')), findsOneWidget);
        // O selo nunca corta o número: cabe inteiro no cartão.
        expect(tester.getRect(badge).left, greaterThanOrEqualTo(tester.getRect(_card('Força')).left));
        expect(tester.getRect(badge).right, lessThanOrEqualTo(tester.getRect(_card('Força')).right));
        await _finish(tester);
        FlutterError.onError = previous;
        // Só o medalhão e a aba Status (a aba Em Cena, montada atrás, tem
        // estouros antigos em 320 px com texto 2.0 que não são desta tarefa).
        expect(overflows.where((o) => o.contains('attribute_dice.dart') || o.contains('character_status_tab.dart')), isEmpty);
      });
    }
  }
}
