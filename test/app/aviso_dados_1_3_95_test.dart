// 1.3.95 — aviso na tela inicial quando dados salvos não puderam ser lidos;
// Configurações sem os restos do histórico de dados; diálogo "Nova ficha"
// libera o campo de nome no dispose (sem "used after being disposed" e sem
// timer pendente).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/screens/settings/settings_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/widgets/load_warning_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _pumpHome(WidgetTester tester, Map<String, Object> prefs, {double width = 600, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, ...prefs});
  late AppState state;
  await tester.runAsync(() async {
    state = AppState();
    await state.load();
  });
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const HomeScreen()),
  ));
  await _settle(tester);
  return state;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final _withBadItem = <String, Object>{
  'characters': jsonEncode([Character(id: 'a', name: 'Ana').toJson(), {'id': 'x', 'name': 5}]),
};

void main() {
  group('aviso de dados não lidos na tela inicial', () {
    testWidgets('aparece com loadWarning; "Detalhes" mostra os itens pulados e a cópia; some ao dispensar', (tester) async {
      final state = await _pumpHome(tester, _withBadItem);
      expect(state.loadWarning, isNotNull);
      expect(find.text(loadWarningMessage), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget, reason: 'a ficha boa carregou');
      await tester.tap(find.byKey(const ValueKey('load-warning-details')));
      await _settle(tester);
      expect(find.text('Fichas: 1 item pulado.'), findsOneWidget);
      expect(find.textContaining('Uma cópia do que não pôde ser lido foi guardada'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Fechar'));
      await _settle(tester);
      await tester.tap(find.byTooltip('Dispensar'));
      await _settle(tester);
      expect(find.text(loadWarningMessage), findsNothing);
      expect(state.loadWarningDismissed, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('sem problema nos dados, nenhum aviso', (tester) async {
      await _pumpHome(tester, {'characters': jsonEncode([Character(id: 'a', name: 'Ana').toJson()])});
      expect(find.byType(LoadWarningBanner), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('sem estouro em 320 px com texto 2.0', (tester) async {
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
      await _pumpHome(tester, _withBadItem, width: 320, textScale: 2.0);
      expect(find.byKey(const ValueKey('load-warning-banner')), findsOneWidget);
      final banner = tester.getRect(find.byKey(const ValueKey('load-warning-banner')));
      expect(banner.right, lessThanOrEqualTo(320));
      await tester.tap(find.byKey(const ValueKey('load-warning-details')));
      await _settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Fechar'));
      await _settle(tester);
      await tester.pumpWidget(const SizedBox());
      FlutterError.onError = previous;
      expect(overflows.where((o) => o.contains('load_warning_banner.dart') || o.contains('home_screen.dart')), isEmpty);
    });
  });

  testWidgets('Configurações: sem "rolagens" e sem "Limpar histórico de dados"', (tester) async {
    tester.view.physicalSize = const Size(600, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: AppState(),
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SettingsScreen()),
    ));
    await _settle(tester);
    expect(find.text('Limpar histórico de dados'), findsNothing);
    expect(find.textContaining('rolagens'), findsNothing);
    expect(find.text('0 fichas • 0 sistemas • 0 campanhas'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  group('diálogo "Nova ficha": controlador liberado no dispose', () {
    final errors = <String>[];
    setUp(errors.clear);

    void collect() {
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details.toString());
        previous?.call(details);
      };
      addTearDown(() => FlutterError.onError = previous);
    }

    testWidgets('cancelar: sem "used after being disposed" e sem timer pendente no fim', (tester) async {
      collect();
      final state = await _pumpHome(tester, {});
      await tester.tap(find.byTooltip('Nova ficha'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Cancelar'));
      // Quadro a quadro, passando pela animação de saída.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(AlertDialog), findsNothing);
      expect(state.characters, isEmpty);
      expect(errors.where((e) => e.contains('used after being disposed')), isEmpty);
      // Termina sem esperar: um Future.delayed pendente faria o teste falhar.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('criar com nome: cria e abre a ficha, sem "used after being disposed"', (tester) async {
      collect();
      final state = await _pumpHome(tester, {});
      await tester.tap(find.byTooltip('Nova ficha'));
      await _settle(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Nome do personagem'), 'Lia');
      await tester.tap(find.widgetWithText(FilledButton, 'Criar'));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.characters.single.name, 'Lia');
      expect(find.byType(CharacterScreen), findsOneWidget);
      expect(errors.where((e) => e.contains('used after being disposed')), isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    test('o código não usa mais um tempo fixo para liberar o controlador', () {
      final source = File('lib/screens/home/home_screen.dart').readAsStringSync();
      expect(source, isNot(contains('Future<void>.delayed')));
      expect(source, contains('_nameController.dispose()'));
    });
  });
}
