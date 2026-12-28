// 1.3.82 — (A) sem "dupla animação" ao tocar numa aba distante; (B) botões
// secundários como OutlinedButton; (C) ícones ilustrados dos atributos.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_attribute_art.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/resource_quick_adjust.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/screens/systems/system_editor_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Ordem padrão das abas de uma ficha nova.
const _labels = ['Em Cena', 'Status', 'Árvore', 'Habilidades', 'Perícias', 'Inventário', 'Seções'];

void main() {
  late AppState state;

  Future<void> pumpSheet(WidgetTester tester, {bool reduceMotion = false, double width = 360, double textScale = 1.0, String systemId = 'dnd5e'}) async {
    tester.view.physicalSize = Size(width, 1800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': reduceMotion});
    state = AppState();
    await state.load();
    // 1.3.96: classe com modelo de árvore para a aba Árvore aparecer.
    state.characters.add(Character(id: 'p1', name: 'Ana', systemId: systemId, className: 'Paladino'));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
    ));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Finder tabCell(String label) => find.ancestor(of: find.descendant(of: find.byType(AbyssTabCell), matching: find.text(label)), matching: find.byType(AbyssTabCell)).first;

  /// Índices das abas marcadas agora.
  List<int> selected(WidgetTester tester) => [
        for (var i = 0; i < _labels.length; i++)
          if (tester.widget<AbyssTabCell>(tabCell(_labels[i])).selected) i,
      ];

  PageController pages(WidgetTester tester) => tester.widget<PageView>(find.byType(PageView)).controller!;

  Future<void> tapTab(WidgetTester tester, String label) async {
    // Só a barra rola até a aba (sem tocar), e o toque vem logo depois.
    final position = tester.state<ScrollableState>(find.ancestor(of: tabCell('Em Cena'), matching: find.byType(Scrollable)).first).position;
    final rect = tester.getRect(tabCell(label));
    if (rect.right > tester.view.physicalSize.width || rect.left < 0) {
      position.jumpTo((position.pixels + rect.center.dx - tester.view.physicalSize.width / 2).clamp(0.0, position.maxScrollExtent));
      await tester.pump();
    }
    await tester.tap(tabCell(label));
  }

  group('A: abas sem dupla animação', () {
    testWidgets('tocar na última aba: só o destino fica marcado em todos os pumps; no fim tab = página', (tester) async {
      await pumpSheet(tester);
      await tapTab(tester, 'Seções');
      final last = _labels.length - 1;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(selected(tester), [last], reason: 'pump $i: nenhuma aba do meio marcada');
      }
      await settle(tester);
      expect(selected(tester), [last]);
      expect(pages(tester).page!.round(), last);
      final rect = tester.getRect(tabCell('Seções'));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
      await finish(tester);
    });

    testWidgets('tocar em A e logo em B termina em B (só B marcada)', (tester) async {
      await pumpSheet(tester);
      await tapTab(tester, 'Inventário');
      await tester.pump(const Duration(milliseconds: 60));
      await tapTab(tester, 'Status');
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(selected(tester), [1], reason: 'pump $i');
      }
      await settle(tester);
      expect(selected(tester), [1]);
      expect(pages(tester).page!.round(), 1);
      await finish(tester);
    });

    testWidgets('arrastar com o dedo continua marcando cada página', (tester) async {
      await pumpSheet(tester);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await settle(tester);
      expect(pages(tester).page!.round(), 1);
      expect(selected(tester), [1]);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await settle(tester);
      expect(selected(tester), [2]);
      await finish(tester);
    });

    testWidgets('arrastar no meio da animação de um toque: o arrasto manda', (tester) async {
      await pumpSheet(tester);
      await tapTab(tester, 'Seções');
      await tester.pump(const Duration(milliseconds: 120));
      final gesture = await tester.startGesture(const Offset(180, 900));
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      await gesture.up();
      await settle(tester);
      expect(selected(tester), [pages(tester).page!.round()], reason: 'a marcação segue a página real');
      await finish(tester);
    });

    testWidgets('com "reduzir movimento", pula direto', (tester) async {
      await pumpSheet(tester, reduceMotion: true);
      await tapTab(tester, 'Inventário');
      await tester.pump();
      expect(pages(tester).page, 5);
      expect(selected(tester), [5]);
      await finish(tester);
    });
  });

  group('B: botões secundários', () {
    test('no código só ficaram TextButton que são links ou ações soltas (sem botão principal ao lado)', () {
      final kept = <String, int>{};
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        if (file.path.endsWith('abyss_theme.dart')) continue;
        final count = 'TextButton'.allMatches(file.readAsStringSync()).length;
        if (count > 0) kept[file.path.replaceAll(r'\', '/')] = count;
      }
      expect(kept, {
        'lib/screens/auth/access_gate.dart': 1, // "Esqueci minha senha" (link)
        'lib/screens/systems/system_editor_screen.dart': 1, // "Adicionar" (ações da seção); o card "Dados" saiu na 1.3.84
        'lib/screens/character/character_actions_tab.dart': 1, // "Alterar" ao lado do título "Condições ativas"
        'lib/screens/campaigns/master_session.dart': 1, // "Limpar registro" (ação solta do card; 2.15.0: veio do Painel)
        'lib/screens/campaigns/master_player_summary.dart': 1, // 2.15.0: "Fechar" (única ação do resumo só leitura)
        'lib/widgets/save_failed_banner.dart': 1, // "Tentar de novo" (única ação do aviso)
        'lib/widgets/short_buttons.dart': 1, // 2.8.0: tema da largura mínima dos botões curtos (não é botão)
      });
    });

    Finder dialogTextButtons() => find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton));
    Finder outlinedCancel() => find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(OutlinedButton, 'Cancelar'));

    testWidgets('editar atributo: "Cancelar" é OutlinedButton', (tester) async {
      await pumpSheet(tester, width: 800);
      await tapTab(tester, 'Status');
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('attribute-art-Força')));
      await settle(tester);
      expect(outlinedCancel(), findsOneWidget);
      expect(dialogTextButtons(), findsNothing);
      await finish(tester);
    });

    testWidgets('apagar ficha: "Cancelar" é OutlinedButton', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      final s = AppState();
      await s.load();
      await s.addCharacter(name: 'Ana');
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(value: s, child: const MaterialApp(home: HomeScreen())));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byTooltip('Excluir ficha'));
      await settle(tester);
      expect(outlinedCancel(), findsOneWidget);
      expect(dialogTextButtons(), findsNothing);
      await finish(tester);
    });

    testWidgets('editor de recurso: nenhum TextButton', (tester) async {
      await pumpSheet(tester, width: 800);
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('general-health')), matching: find.byType(ResourceBarTapTarget)).last);
      await settle(tester);
      expect(find.text('Valor atual'), findsOneWidget);
      // Só dentro da folha do editor (o "Alterar" das condições fica atrás, de propósito).
      expect(find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextButton)), findsNothing);
      expect(find.descendant(of: find.byType(BottomSheet), matching: find.byType(OutlinedButton)), findsWidgets);
      await finish(tester);
    });

    testWidgets('editor de sistema com alterações não salvas: "Continuar editando" é OutlinedButton', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      final s = AppState();
      await s.load();
      final system = RpgSystem(id: 'x', name: 'Novo');
      s.systems.add(system);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: s,
        child: MaterialApp(home: Builder(builder: (context) => Scaffold(body: Center(child: FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SystemEditorScreen(system: system))), child: const Text('abrir')))))),
      ));
      await tester.tap(find.text('abrir'));
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Nome do sistema'), 'Outro nome');
      await tester.pageBack();
      await settle(tester);
      expect(find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(OutlinedButton, 'Continuar editando')), findsOneWidget);
      expect(dialogTextButtons(), findsNothing);
      await finish(tester);
    });
  });

  group('C: ícones dos atributos', () {
    test('o detector devolve o ícone certo (palavra inteira) e o genérico para os desconhecidos', () {
      const expected = {
        'FOR': 'attr_strength',
        'Força': 'attr_strength',
        'Strength': 'attr_strength',
        'DES': 'attr_dexterity',
        'Destreza Manual': 'attr_dexterity',
        'Agilidade': 'attr_agility',
        'CON': 'attr_constitution',
        'Vigor': 'attr_vigor',
        'INT': 'attr_intelligence',
        'Intelecto': 'attr_intelligence',
        'SAB': 'attr_wisdom',
        'CAR': 'attr_charisma',
        'Presença': 'attr_presence',
        'Percepção': 'attr_perception',
        'Vontade': 'attr_will',
        'Força de Vontade': 'attr_will',
        '  inteligência  ': 'attr_intelligence',
        'Fortuna': 'attr_generic',
        'Conhecimento': 'attr_generic',
        'Interpretação': 'attr_generic',
        'Carga': 'attr_generic',
        'Tecnologia': 'attr_generic',
        '': 'attr_generic',
      };
      for (final entry in expected.entries) {
        expect(abyssAttributeKind(entry.key), entry.value, reason: entry.key);
      }
      expect(abyssAttributeArt('Força'), 'assets/icons/attributes/attr_strength.webp');
    });

    test('os 13 assets existem e a pasta está no pubspec', () {
      final files = {for (final (file, _) in abyssAttributeRules) file, abyssAttributeGeneric};
      expect(files, hasLength(13)); // 1.3.89: + attr_malice
      for (final file in files) {
        expect(File('$abyssAttributeArtFolder$file.webp').existsSync(), isTrue, reason: file);
      }
      expect(File('pubspec.yaml').readAsStringSync(), contains('    - assets/icons/attributes/\n'));
    });

    // 1.3.90: a arte fica dentro do medalhão (≈75% do diâmetro), acima do nome.
    testWidgets('aba Status: ícone no medalhão acima do nome, sem tint, cards da mesma altura', (tester) async {
      await pumpSheet(tester, width: 800);
      await tapTab(tester, 'Status');
      await settle(tester);
      final system = state.systems.firstWhere((s) => s.id == 'dnd5e');
      final heights = <double>{};
      for (final name in system.attributes) {
        final art = find.byKey(ValueKey('attribute-art-$name'));
        expect(art, findsOneWidget, reason: name);
        final image = tester.widget<Image>(art);
        expect(image.fit, BoxFit.contain);
        expect(image.filterQuality, FilterQuality.medium);
        expect(image.color, isNull);
        final card = find.ancestor(of: art, matching: find.byType(Card)).first;
        final medallion = find.descendant(of: card, matching: find.byKey(const ValueKey('attribute-medallion')));
        expect(find.descendant(of: medallion, matching: art), findsOneWidget, reason: name);
        // 1.3.92: a arte ocupa 85% do diâmetro.
        expect(tester.getSize(art).width, closeTo(tester.getSize(medallion).width * .85, 0.01), reason: name);
        expect(tester.getRect(art).bottom, lessThanOrEqualTo(tester.getRect(find.descendant(of: card, matching: find.text(name))).top));
        heights.add(tester.getSize(card).height);
      }
      expect(heights, hasLength(1));
      await finish(tester);
    });

    for (final scale in [1.15, 2.0]) {
      testWidgets('aba Status com texto $scale em 320 px: sem estouro nos cards de atributo', (tester) async {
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
        await pumpSheet(tester, width: 320, textScale: scale);
        await tapTab(tester, 'Status');
        await settle(tester);
        expect(find.byKey(const ValueKey('attribute-art-Força')), findsOneWidget);
        await finish(tester);
        FlutterError.onError = previous;
        expect(overflows.where((o) => o.contains('character_status_tab.dart:5') || o.contains('character_status_tab.dart:6')), isEmpty);
      });
    }

    // 1.3.92: no Em Cena, medalhões compactos (arte a 85% de um círculo de 44 a 60 px).
    testWidgets('Em Cena: os medalhões compactos mostram o ícone', (tester) async {
      await pumpSheet(tester, width: 800);
      final card = find.byKey(const ValueKey('general-attributes'));
      expect(card, findsOneWidget);
      final art = find.descendant(of: card, matching: find.byKey(const ValueKey('attribute-art-Força')));
      expect(art, findsOneWidget);
      expect(tester.getSize(art).width, inInclusiveRange(44 * .85, 60 * .85));
      expect(find.descendant(of: card, matching: find.byKey(const ValueKey('attribute-medallion'))), findsNWidgets(6));
      expect(find.descendant(of: card, matching: find.byType(Image)), findsNWidgets(6 + 1), reason: '6 atributos + arte do título do card');
      await finish(tester);
    });
  });
}
