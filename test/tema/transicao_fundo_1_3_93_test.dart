// 1.3.93 — fundo "piscando cinza" ao entrar/sair da ficha. As telas são
// transparentes sobre o AbyssBackground; a transição padrão do Android (e do
// web no Android) pintava um ColoredBox com colorScheme.surface por trás das
// rotas durante a animação. Agora a transição não pinta fundo.
import 'package:flutter/foundation.dart';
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

const _themes = ['abyss', 'vampire', 'cyberpunk', 'parchment', 'classic'];

/// Cores opacas pintadas por ColoredBox/Material de tela cheia abaixo do
/// Navigator (o AbyssBackground fica acima dele, no builder do MaterialApp).
List<Color> _opaqueFills(WidgetTester tester) {
  final navigator = find.byType(Navigator);
  final fills = <Color>[];
  for (final element in find.descendant(of: navigator, matching: find.byType(ColoredBox)).evaluate()) {
    final color = (element.widget as ColoredBox).color;
    final size = (element.renderObject as RenderBox?)?.size ?? Size.zero;
    if (color.a == 1 && size.width >= 400 && size.height >= 400) fills.add(color);
  }
  for (final element in find.descendant(of: navigator, matching: find.byType(Material)).evaluate()) {
    final material = element.widget as Material;
    final color = material.color;
    final size = (element.renderObject as RenderBox?)?.size ?? Size.zero;
    if (material.type != MaterialType.transparency && color != null && color.a == 1 && size.width >= 400 && size.height >= 400) fills.add(color);
  }
  return fills;
}

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({'auto_sync': false});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', attributes: ['Força'], resources: ['Vida']));
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: {'Força': 1}));
  return state;
}

void main() {
  test('o pageTransitionsTheme de todos os temas não pinta fundo na transição', () {
    for (final themeId in _themes) {
      final theme = buildAppTheme(themeId, false);
      final builders = theme.pageTransitionsTheme.builders;
      final android = builders[TargetPlatform.android];
      expect(android, isA<PredictiveBackPageTransitionsBuilder>(), reason: themeId);
      expect((android! as PredictiveBackPageTransitionsBuilder).fallbackColor, Colors.transparent, reason: themeId);
      for (final platform in [TargetPlatform.windows, TargetPlatform.linux, TargetPlatform.fuchsia]) {
        final builder = builders[platform];
        expect(builder, isA<ZoomPageTransitionsBuilder>(), reason: '$themeId/$platform');
        expect((builder! as ZoomPageTransitionsBuilder).backgroundColor, Colors.transparent, reason: '$themeId/$platform');
      }
      expect(theme.scaffoldBackgroundColor.a, 0, reason: 'telas transparentes ($themeId)');
    }
  });

  for (final themeId in _themes) {
    testWidgets('$themeId: push e pop da ficha sem cor opaca da transição; fundo do tema por trás', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state();
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          theme: buildAppTheme(themeId, false),
          builder: (context, child) => AbyssBackground(child: child!),
          home: const Scaffold(body: Center(child: Text('Início'))),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(defaultTargetPlatform, TargetPlatform.android);

      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const CharacterScreen(characterId: 'p1')));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(_opaqueFills(tester), isEmpty, reason: 'push, quadro $i');
        expect(find.byType(AbyssBackground), findsOneWidget);
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(CharacterScreen), findsOneWidget);

      navigatorKey.currentState!.pop();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(_opaqueFills(tester), isEmpty, reason: 'pop, quadro $i');
        expect(find.byType(AbyssBackground), findsOneWidget);
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(CharacterScreen), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
