// 2.0.0 — achados da revisão do PR #101:
// A1) em tela larga, rolar o mouse nas margens vazias (fora da faixa de 820
//     px do conteúdo) rola a página;
// A2) trocar de aba antes de as preferências do modo dividido terminarem de
//     carregar mantém a aba escolhida (sem esse toque, a ficha continua
//     abrindo na primeira aba).
//
// Este arquivo não usa SharedPreferences.setMockInitialValues: as
// preferências vêm do canal simulado abaixo, que só responde quando o teste
// libera (para o toque acontecer antes de a leitura terminar).
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/wide_layout.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('plugins.flutter.io/shared_preferences');

/// Preferências simuladas: `getAll` espera [gate] (quando há um).
Map<String, Object> _stored = {};
Completer<void>? _gate;

void _mockPrefs(WidgetTester tester, Map<String, Object> values) {
  _stored = {for (final e in values.entries) 'flutter.${e.key}': e.value};
  _gate = null;
  SharedPreferences.resetStatic();
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (call) async {
    if (call.method.startsWith('getAll')) {
      final gate = _gate;
      if (gate != null) await gate.future;
      return Map<String, Object>.from(_stored);
    }
    if (call.method.startsWith('set') || call.method == 'remove' || call.method == 'clear') return true;
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _scrollAt(WidgetTester tester, Offset at, double dy) async {
  final pointer = TestPointer(1, PointerDeviceKind.mouse);
  pointer.hover(at);
  await tester.sendEventToBinding(pointer.scroll(Offset(0, dy)));
  await tester.pump();
}

List<AbyssTabCell> _cells(WidgetTester tester) => tester.widgetList<AbyssTabCell>(find.byType(AbyssTabCell)).toList();

String _selectedTab(WidgetTester tester) => _cells(tester).firstWhere((c) => c.selected).label;

/// Abre a ficha em 1920 px com as preferências [prefs], que só terminam de
/// carregar depois de [beforePrefs].
Future<void> _openSheet(WidgetTester tester, Map<String, Object> prefs, Future<void> Function() beforePrefs) async {
  tester.view.physicalSize = const Size(1920, 1080);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _mockPrefs(tester, {'auto_sync': false, 'reduce_animations': true, ...prefs});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força'], resources: ['Vida', 'Energia']));
  state.characters.add(Character(
    id: 'p1',
    name: 'Ana',
    systemId: 'sys',
    resourceValues: {'Vida': 10, 'Energia': 5},
    resourceMaxValues: {'Vida': 10, 'Energia': 5},
  ));
  // A ficha lê as preferências de novo (instância nova), e essa leitura fica
  // presa até o teste liberar.
  SharedPreferences.resetStatic();
  final gate = Completer<void>();
  _gate = gate;
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await tester.pump();
  await beforePrefs();
  gate.complete();
  await _settle(tester);
}

void main() {
  group('A1 — rolagem nas margens (1920 px)', () {
    Future<void> pumpList(WidgetTester tester, Widget Function(ScrollController) body) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: CenteredContent(child: body(controller)))));
      expect(controller.offset, 0);
      return;
    }

    testWidgets('ListView: rolar o mouse na margem esquerda e na direita rola a lista; o conteúdo continua com 820 px', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CenteredContent(
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.all(16),
              children: [for (var i = 0; i < 80; i++) SizedBox(height: 60, child: Text('Item $i'))],
            ),
          ),
        ),
      ));
      expect(tester.getSize(find.byType(ListView)).width, kContentMaxWidth, reason: 'o visual não muda');
      expect(tester.getTopLeft(find.byType(ListView)).dx, (1920 - kContentMaxWidth) / 2);

      await _scrollAt(tester, const Offset(100, 500), 300);
      expect(controller.offset, 300, reason: 'margem esquerda rola a página');
      await _scrollAt(tester, const Offset(1850, 500), -120);
      expect(controller.offset, 180, reason: 'margem direita rola a página');
      await _scrollAt(tester, const Offset(960, 500), 100);
      expect(controller.offset, 280, reason: 'em cima do conteúdo continua igual');
      await _scrollAt(tester, const Offset(100, 500), -10000);
      expect(controller.offset, 0, reason: 'respeita o limite da lista');
    });

    testWidgets('lista dentro de Column/Expanded também rola pela margem', (tester) async {
      late ScrollController controller;
      await pumpList(tester, (c) {
        controller = c;
        return Column(children: [
          const SizedBox(height: 80, child: Text('Topo')),
          Expanded(child: ListView(controller: c, children: [for (var i = 0; i < 80; i++) SizedBox(height: 60, child: Text('Item $i'))])),
        ]);
      });
      await _scrollAt(tester, const Offset(60, 600), 240);
      expect(controller.offset, 240);
    });

    testWidgets('abaixo de 820 px nada muda: sem área extra de rolagem', (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: CenteredContent(child: ListView(children: const [Text('a')])))));
      expect(tester.getSize(find.byType(ListView)).width, 800);
      expect(find.ancestor(of: find.byType(ListView), matching: find.byType(Align)), findsNothing);
    });
  });

  group('A2 — aba ao abrir a ficha', () {
    testWidgets('trocar de aba antes de as preferências carregarem mantém a aba escolhida', (tester) async {
      await _openSheet(tester, {kSheetSplitModeKey: false}, () async {
        expect(_selectedTab(tester), 'Status', reason: 'primeiro quadro: modo dividido padrão');
        await tester.tap(find.widgetWithText(AbyssTabCell, 'Inventário'));
        await tester.pump();
        expect(_selectedTab(tester), 'Inventário');
      });
      expect(find.byKey(const ValueKey('sheet-split-left')), findsNothing, reason: 'a preferência salva (sem dividir) foi aplicada');
      expect(_selectedTab(tester), 'Inventário', reason: 'o toque não é desfeito');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('sem toque, a preferência que muda as abas da direita abre na primeira aba (como antes)', (tester) async {
      await _openSheet(tester, {kSheetSplitModeKey: false}, () async {});
      expect(find.byKey(const ValueKey('sheet-split-left')), findsNothing);
      expect(_selectedTab(tester), 'Em Cena');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('preferência diferente que não muda as abas da direita não reposiciona', (tester) async {
      // Só a proporção salva difere: as abas da direita são as mesmas.
      await _openSheet(tester, {kSheetSplitRatioKey: 0.5}, () async {
        await tester.tap(find.widgetWithText(AbyssTabCell, 'Inventário'));
        await tester.pump();
      });
      expect(find.byKey(const ValueKey('sheet-split-left')), findsOneWidget);
      expect(_selectedTab(tester), 'Inventário');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
