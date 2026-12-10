// 1.3.96 — botões secundários (OutlinedButton) no estilo leve dos chips em
// todos os temas; os principais (FilledButton/ElevatedButton) continuam com a
// moldura de destaque. Os −/+ dos recursos não têm moldura pesada.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/theme.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final preset in appThemes) {
    for (final compact in [false, true]) {
      test('${preset.id}${compact ? ' (compacto)' : ''}: OutlinedButton leve como o chip; FilledButton com a moldura de destaque', () {
        final theme = buildAppTheme(preset.id, compact);
        final outlined = theme.outlinedButtonTheme.style!;
        final filled = theme.filledButtonTheme.style!;
        final elevated = theme.elevatedButtonTheme.style!;
        final chipShape = theme.chipTheme.shape! as AbyssFrameBorder;

        final shape = outlined.shape!.resolve({})! as AbyssFrameBorder;
        expect(shape.shadowOffset, 0, reason: 'sem sombra deslocada');
        expect(shape.innerWidth == 0 || shape.innerColor.a == 0, isTrue, reason: 'sem linha interna');
        expect(shape.ornaments, isFalse);
        expect(shape.chamfer, chipShape.chamfer, reason: 'mesmo formato do chip');
        final side = outlined.side!.resolve({})!;
        // 1.3.97: o contorno é o destaque do tema (o do chip era a sombra
        // preta das molduras, que sumia no fundo escuro). 2.5.0: cheio.
        expect(side.color, theme.extension<AbyssPalette>()!.gold, reason: 'contorno no destaque do tema');
        expect(side.width, inInclusiveRange(1.0, 1.5));
        expect(outlined.backgroundColor!.resolve({}), theme.chipTheme.backgroundColor, reason: 'fundo do chip');
        // Desabilitado continua visível e diferente.
        expect(outlined.backgroundColor!.resolve({WidgetState.disabled}), isNot(outlined.backgroundColor!.resolve({})));
        expect(outlined.foregroundColor!.resolve({WidgetState.disabled}), isNot(outlined.foregroundColor!.resolve({})));
        expect(outlined.overlayColor!.resolve({WidgetState.pressed}), isNotNull, reason: 'toque visível');

        // 2.5.0: todos os botões com texto no mesmo visual (sem sombra
        // deslocada nem contorno preto; borda de 1,5 no destaque).
        for (final main in [filled, elevated]) {
          final frame = main.shape!.resolve({})! as AbyssFrameBorder;
          expect(frame.shadowOffset, 0, reason: 'sem sombra deslocada');
          expect(frame.innerWidth == 0 || frame.innerColor.a == 0, isTrue, reason: 'sem linha interna');
          expect(main.side!.resolve({})!.width, 1.5);
          expect(main.side!.resolve({})!.color, side.color);
          expect(main.backgroundColor!.resolve({}), outlined.backgroundColor!.resolve({}));
        }
        // Altura mínima, padding e densidade iguais aos do principal.
        expect(outlined.minimumSize!.resolve({}), filled.minimumSize!.resolve({}));
        expect(outlined.padding!.resolve({}), filled.padding!.resolve({}));
        expect(outlined.visualDensity, filled.visualDensity);
        expect(outlined.textStyle!.resolve({})!.fontSize, filled.textStyle!.resolve({})!.fontSize);
      });
    }
  }

  Future<void> pumpStatus(WidgetTester tester, {double width = 600, double textScale = 1.0}) async {
    tester.view.physicalSize = Size(width, 2400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
    final state = AppState();
    await state.load();
    state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', attributes: ['Força', 'Destreza'], resources: ['Vida'], attributeMode: 'dice'));
    state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: {'Força': 1, 'Destreza': 1}, resourceValues: {'Vida': 17}, resourceMaxValues: {'Vida': 24}));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    final tab = find.text('Status').first;
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('"Códice" desenhado com a forma leve; −/+ dos recursos sem moldura pesada e com toque ≥ 40 px', (tester) async {
    await pumpStatus(tester);
    final codex = find.byKey(const ValueKey('attribute-codex'));
    final material = tester.widget<Material>(find.descendant(of: codex, matching: find.byType(Material)).first);
    final shape = material.shape! as AbyssFrameBorder;
    expect(shape.shadowOffset, 0);
    expect(shape.innerWidth == 0 || shape.innerColor.a == 0, isTrue);
    expect(tester.getSize(codex).height, greaterThanOrEqualTo(40));
    for (final icon in [Icons.remove, Icons.add]) {
      final button = find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)).first;
      final style = tester.widget<IconButton>(button).style;
      final frame = style?.shape?.resolve({});
      expect(frame is AbyssFrameBorder && (frame.shadowOffset > 0 || frame.innerColor.a > 0), isFalse, reason: 'sem moldura pesada');
      final size = tester.getSize(button);
      expect(size.width, greaterThanOrEqualTo(40));
      expect(size.height, greaterThanOrEqualTo(40));
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final scale in [1.15, 2.0]) {
    testWidgets('320 px com texto $scale: sem estouro nos botões (Status e diálogo)', (tester) async {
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
      await pumpStatus(tester, width: 320, textScale: scale);
      expect(tester.getRect(find.byKey(const ValueKey('attribute-codex'))).right, lessThanOrEqualTo(320));
      await tester.tap(find.byKey(const ValueKey('attribute-card-Força')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(OutlinedButton), findsWidgets);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      FlutterError.onError = previous;
      expect(overflows.where((o) => o.contains('abyss_theme.dart') || o.contains('character_status_tab.dart') || o.contains('attribute_dice.dart')), isEmpty);
    });
  }
}
