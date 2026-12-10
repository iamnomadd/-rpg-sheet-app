// 1.3.97 — contorno do botão leve (OutlinedButton) visível em todos os temas:
// destaque do tema a 45% (desabilitado, 20%), nunca o preto da sombra das
// molduras. Mesma altura do botão principal; na tela inicial os dois botões
// do bloco "Sua aventura continua" com a mesma largura.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/theme.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cor do contorno pintada sobre [under] (composição alfa).
Color _over(Color top, Color under) => Color.alphaBlend(top, under);

void main() {
  for (final preset in appThemes) {
    test('${preset.id}: contorno visível, no destaque do tema; desabilitado mais fraco', () {
      final theme = buildAppTheme(preset.id, false);
      final p = theme.extension<AbyssPalette>()!;
      final style = theme.outlinedButtonTheme.style!;
      final side = style.side!.resolve({})!;
      final disabled = style.side!.resolve({WidgetState.disabled})!;
      expect(side.color.a, greaterThan(0));
      expect(side.color, isNot(const Color(0xFF000000)), reason: 'não é o preto da sombra');
      expect(side.color.withValues(alpha: 1), p.gold, reason: 'vem do destaque do tema');
      expect(side.width, inInclusiveRange(1.0, 1.5));
      expect(disabled.color.a, lessThan(side.color.a));
      // Contraste com o fundo do botão e com o fundo da tela.
      for (final background in [p.raised, p.backgroundMiddle, p.backgroundTop]) {
        expect(side.color, isNot(background));
        final drawn = _over(side.color, background);
        final diff = (drawn.computeLuminance() - background.computeLuminance()).abs();
        expect(diff, greaterThan(.03), reason: '${preset.id}: diferença de luminância $diff');
      }
      // O fundo do botão leve se distingue do fundo da tela (2.5.0: dourado
      // do tema a 10%).
      expect(style.backgroundColor!.resolve({}), p.gold.withValues(alpha: .10));
      expect(p.raised, isNot(p.backgroundMiddle));
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('texto $scale: OutlinedButton com a mesma altura do FilledButton (mesmo texto), lado a lado e empilhados', (tester) async {
      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final preset in appThemes) {
        await tester.pumpWidget(MaterialApp(
          theme: buildAppTheme(preset.id, false),
          home: Scaffold(
            body: Column(children: [
              Row(children: [
                OutlinedButton(key: const ValueKey('o'), onPressed: () {}, child: const Text('Cancelar')),
                FilledButton(key: const ValueKey('f'), onPressed: () {}, child: const Text('Cancelar')),
              ]),
              OutlinedButton.icon(key: const ValueKey('oi'), onPressed: () {}, icon: const Icon(Icons.add), label: const Text('Criar')),
              FilledButton.icon(key: const ValueKey('fi'), onPressed: () {}, icon: const Icon(Icons.add), label: const Text('Criar')),
            ]),
          ),
        ));
        final o = tester.getRect(find.byKey(const ValueKey('o')));
        final f = tester.getRect(find.byKey(const ValueKey('f')));
        expect(o.height, closeTo(f.height, .01), reason: preset.id);
        expect(o.center.dy, closeTo(f.center.dy, .01), reason: preset.id);
        expect(o.width, closeTo(f.width, .01), reason: '${preset.id}: mesmo padding');
        expect(tester.getSize(find.byKey(const ValueKey('oi'))).height, closeTo(tester.getSize(find.byKey(const ValueKey('fi'))).height, .01), reason: preset.id);
      }
    });
  }

  Future<void> pumpHome(WidgetTester tester, {double width = 600, double textScale = 1.0}) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    final state = AppState();
    await state.load();
    state.characters.add(Character(id: 'p1', name: 'Ana'));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: const HomeScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('"Sua aventura continua": os dois botões com a mesma largura (a do maior), centralizados', (tester) async {
    await pumpHome(tester);
    final create = tester.getRect(find.widgetWithText(FilledButton, 'Criar uma nova ficha'));
    final example = tester.getRect(find.widgetWithText(OutlinedButton, 'Criar uma nova ficha de exemplo'));
    expect(create.width, closeTo(example.width, .5));
    // 2.6.0: botões largos (coluna fixa do ícone + folga igual do outro
    // lado): altura mínima 52; com a fonte quadrada dos testes o texto mais
    // longo pode quebrar em 2 linhas, então a altura não precisa ser igual.
    expect(create.height, greaterThanOrEqualTo(52));
    expect(example.height, greaterThanOrEqualTo(52));
    expect(create.center.dx, closeTo(example.center.dx, .5));
    expect(create.center.dx, closeTo(300, 1), reason: 'centralizados');
    final exampleText = tester.getSize(find.text('Criar uma nova ficha de exemplo'));
    expect(example.width, greaterThan(exampleText.width), reason: 'a largura é a do maior');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('320 px com texto 2.0: sem estouro na tela inicial e botões dentro da tela', (tester) async {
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
    await pumpHome(tester, width: 320, textScale: 2.0);
    final more = find.widgetWithText(OutlinedButton, 'Criar uma nova ficha de exemplo');
    await tester.ensureVisible(more);
    await tester.pump(const Duration(milliseconds: 200));
    final create = tester.getRect(find.widgetWithText(FilledButton, 'Criar uma nova ficha'));
    final example = tester.getRect(more);
    expect(create.width, closeTo(example.width, .5));
    expect(example.right, lessThanOrEqualTo(320));
    await tester.pumpWidget(const SizedBox());
    FlutterError.onError = previous;
    expect(overflows, isEmpty);
  });
}
