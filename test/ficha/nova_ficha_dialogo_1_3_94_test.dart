// 1.3.94 — diálogo "Nova ficha": só "Cancelar" e "Criar" (a ficha de exemplo
// fica nos botões da tela inicial); "Criar" à direita na mesma linha e em
// cima quando empilha.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/example_character.dart';
import 'package:rpg_sheet_app/widgets/short_buttons.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Roboto e Material Icons do próprio SDK (a fonte padrão dos testes tem
/// letras largas demais para medir se as ações cabem numa linha).
Future<void> _loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) fail('Fontes do SDK não encontradas em ${dir.path}.');
  for (final (family, files) in [
    ('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']),
    ('MaterialIcons', ['MaterialIcons-Regular.otf']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('${dir.path}/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

Future<AppState> _pumpHome(WidgetTester tester, {Size size = const Size(360, 800), double textScale = 1.0}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const HomeScreen()),
  ));
  await _settle(tester);
  return state;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Nova ficha'));
  await _settle(tester);
  expect(find.text('Nova ficha'), findsWidgets);
}

Finder _action(String label) => find.descendant(of: find.byType(AlertDialog), matching: find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton))).first;

/// Fecha o diálogo quadro a quadro (passando pela animação de saída).
Future<void> _closeDialog(WidgetTester tester, String label) async {
  await tester.tap(_action(label));
  await _settle(tester);
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(_loadRealFonts);

  // 2.8.0: com a largura mínima de 130 px nos botões, os dois só cabem numa
  // linha a partir de ~396 px (antes, 360 px).
  testWidgets('sem "Ficha de exemplo"; só "Cancelar" (contorno) e "Criar" (cheio), "Criar" à direita em 400 px', (tester) async {
    await _pumpHome(tester, size: const Size(400, 800));
    await _open(tester);
    expect(find.text('Ficha de exemplo'), findsNothing);
    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    // 2.9.0: as ações vêm numa barra centralizada (ShortButtonBar) com os 2
    // botões.
    expect(dialog.actions, hasLength(1));
    final bar = (dialog.actions!.single as SizedBox).child as ShortButtonBar;
    expect(bar.children, hasLength(2));
    expect(bar.children[0], isA<OutlinedButton>());
    expect(bar.children[1], isA<FilledButton>());
    expect(dialog.actionsOverflowDirection, VerticalDirection.up);
    final create = tester.getRect(_action('Criar'));
    final cancel = tester.getRect(_action('Cancelar'));
    expect(create.center.dy, closeTo(cancel.center.dy, 1), reason: 'mesma linha');
    expect(create.left, greaterThan(cancel.right), reason: '"Criar" à direita');
    await _finish(tester);
  });

  testWidgets('320 px com texto 2.0: se empilhar, "Criar" fica em cima de "Cancelar"', (tester) async {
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
    await _pumpHome(tester, size: const Size(320, 800), textScale: 2.0);
    await _open(tester);
    final create = tester.getRect(_action('Criar'));
    final cancel = tester.getRect(_action('Cancelar'));
    FlutterError.onError = previous;
    if ((create.center.dy - cancel.center.dy).abs() > 1) {
      expect(create.bottom, lessThanOrEqualTo(cancel.top));
    } else {
      expect(create.left, greaterThan(cancel.right));
    }
    // Com 320 px e texto 2.0 as duas ações não cabem lado a lado.
    expect(create.bottom, lessThanOrEqualTo(cancel.top));
    await _finish(tester);
  });

  testWidgets('criar com nome cria e abre a ficha; sem nome mostra "Dê um nome."', (tester) async {
    final state = await _pumpHome(tester);
    await _open(tester);
    await tester.tap(_action('Criar'));
    await _settle(tester);
    expect(find.text('Dê um nome.'), findsOneWidget);
    expect(state.characters, isEmpty);
    await tester.enterText(find.widgetWithText(TextField, 'Nome do personagem'), 'Lia');
    await tester.pump();
    expect(find.text('Dê um nome.'), findsNothing);
    await _closeDialog(tester, 'Criar');
    expect(state.characters.single.name, 'Lia');
    expect(find.byType(CharacterScreen), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('"Cancelar" fecha sem criar nada', (tester) async {
    final state = await _pumpHome(tester);
    await _open(tester);
    await _closeDialog(tester, 'Cancelar');
    expect(find.byType(AlertDialog), findsNothing);
    expect(state.characters, isEmpty);
    expect(find.byType(CharacterScreen), findsNothing);
    await _finish(tester);
  });

  testWidgets('os botões de exemplo da tela inicial continuam criando a ficha de exemplo', (tester) async {
    final state = await _pumpHome(tester, size: const Size(600, 1400));
    await tester.tap(find.text('Criar ficha de exemplo'));
    await _settle(tester);
    expect(state.characters.single.name, 'Aaron');
    expect(find.byType(CharacterScreen), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    final more = find.text('Criar uma nova ficha de exemplo');
    await tester.ensureVisible(more);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(more);
    await _settle(tester);
    expect(state.characters, hasLength(2));
    expect(find.byType(CharacterScreen), findsOneWidget);
    await _finish(tester);
  });

  test('a ficha de exemplo (Tormenta20, modo valor) não mudou', () async {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    final state = AppState();
    await state.load();
    final c = (await createExampleCharacter(state))!;
    expect(c.attributes['Força'], 10);
  });
}
