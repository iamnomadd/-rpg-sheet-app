// 2.18.0+240 — Bloco 7: tela de temas em grade de miniaturas desenhadas em
// código. (Os testes do card único de recurso saíram na 2.18.1, que voltou
// os cards ao desenho da 2.17.1.)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/theme.dart' show appThemes;
import 'package:rpg_sheet_app/screens/settings/theme_screen.dart';
import 'package:rpg_sheet_app/screens/settings/theme_thumbnail.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'theme_id': 'vampire'});
  final state = AppState();
  await state.load();
  return state;
}

void main() {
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

