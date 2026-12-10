// 2.6.0 — carta de tarô (selo por tipo, ações fora da carta, altura pelo
// conteúdo e rolagem do diálogo), cor de alerta por tema, Lobo Prata, botão
// largo, barra de recurso sem moldura com o ponto lateral, degradê do ramo,
// respiro do card de ramo, chips de filtro com espaços iguais, contador,
// lixeira nova e chip selecionado.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/theme.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/widgets/count_badge.dart';
import 'package:rpg_sheet_app/widgets/danger_button.dart';
import 'package:rpg_sheet_app/widgets/grimorio_notice.dart';
import 'package:rpg_sheet_app/widgets/tarot_card.dart';
import 'package:rpg_sheet_app/widgets/wide_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState _state;

void _view(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(390, 844),
  double textScale = 1,
  Character? character,
  String theme = 'abyss',
  bool realFonts = false,
}) async {
  _view(tester, size, textScale: textScale);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'theme_id': theme});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, _system());
  if (character != null) _state.characters.add(character);
  final appTheme = buildAppTheme(theme, false);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: realFonts ? _withRoboto(appTheme) : appTheme, home: home),
  ));
  await _settle(tester);
}

Future<void> _loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) fail('Fontes do SDK não encontradas em ${dir.path}.');
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('${dir.path}/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  await load('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

ThemeData _withRoboto(ThemeData theme) => theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: 'Roboto'),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

RpgSystem _system() => RpgSystem(
      id: 'sys',
      name: 'Sistema de Teste',
      attributes: ['Força', 'Destreza'],
      resources: ['Vida'],
      sections: ['História'],
      treeBranches: true,
      treeRanks: true,
    );

Character _character({String description = 'Corta.', List<Map<String, dynamic>> tree = const [], List<Map<String, dynamic>> branches = const []}) => Character(
      id: 'p1',
      name: 'Aaron',
      systemId: 'sys',
      attributes: {'Força': 2, 'Destreza': 3},
      resourceValues: {'Vida': 10},
      resourceMaxValues: {'Vida': 10},
      inventory: ['Espada', 'Corda'],
      inventoryDetails: {
        'Espada': {'category': 'Arma', 'damage': '1d8'},
        'Corda': {'category': 'Outro'},
      },
      inventoryDescriptions: {'Espada': description},
      abilities: ['Golpe'],
      abilityDetails: {'Golpe': {'category': 'Técnica'}},
      skillTree: [for (final node in tree) {...node}],
      skillTreeBranches: [for (final branch in branches) {...branch}],
    );

const _tree = [
  {'id': 'a', 'name': 'Golpe Firme', 'parentId': '', 'level': 2, 'rank': 1, 'unlocked': true, 'branchId': 'r1', 'description': 'Um golpe.'},
];
const _branches = [
  {'id': 'r1', 'name': 'Ataque', 'color': 0xFF3DBE7A},
];

Widget _opener(String name, {required bool ability}) => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showItemDetails(context, context.read<AppState>().characters.single, name, ability: ability),
            child: const Text('abrir'),
          ),
        ),
      ),
    );

Future<void> _openItem(WidgetTester tester, String name, {required bool ability, Size size = const Size(390, 844), String description = 'Corta.'}) async {
  await _pump(tester, _opener(name, ability: ability), size: size, character: _character(description: description));
  await tester.tap(find.text('abrir'));
  await _settle(tester);
}

void main() {
  group('1) carta de tarô', () {
    for (final (name, ability, seal) in [('Espada', false, 'sword'), ('Corda', false, 'backpack'), ('Golpe', true, 'star')]) {
      testWidgets('selo do topo: $name → $seal', (tester) async {
        await _openItem(tester, name, ability: ability);
        expect(find.byKey(const ValueKey('tarot-card')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('tarot-seal')), matching: find.byKey(ValueKey('tarot-seal-$seal'))), findsOneWidget);
        for (final corner in ['tl', 'tr', 'bl', 'br']) {
          expect(find.byKey(ValueKey('tarot-corner-$corner')), findsOneWidget);
        }
        await _finish(tester);
      });
    }

    testWidgets('nó da árvore: algarismo romano do tier, moldura e selo na cor do ramo', (tester) async {
      await _pump(tester, const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), character: _character(tree: _tree, branches: _branches));
      await tester.tap(find.text('Golpe Firme').first);
      await _settle(tester);
      expect(tester.widget<Text>(find.byKey(const ValueKey('tarot-seal-tier'))).data, 'II');
      final frame = tester.widget<CustomPaint>(find.byKey(const ValueKey('tarot-frame')));
      expect((frame.painter! as TarotFramePainter).color, const Color(0xFF3DBE7A));
      expect(find.descendant(of: find.byKey(const ValueKey('node-level-chip')), matching: find.text('Nível 2 · Ataque')), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('Codex: selo com o ícone do Codex', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), size: const Size(800, 1600), character: _character());
      await tester.tap(find.text('Status').hitTestable().first);
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('attribute-codex')).first);
      await _settle(tester);
      expect(find.byKey(const ValueKey('tarot-seal-codex')), findsOneWidget);
      expect(tester.widget<Icon>(find.byKey(const ValueKey('tarot-seal-codex'))).icon, TarotSeal.codexIcon);
      await _finish(tester);
    });

    testWidgets('ações fora da carta, embaixo', (tester) async {
      await _openItem(tester, 'Espada', ability: false);
      final card = tester.getRect(find.byKey(const ValueKey('tarot-card')));
      final close = tester.getRect(find.widgetWithText(OutlinedButton, 'Fechar'));
      expect(close.top, greaterThanOrEqualTo(card.bottom));
      expect(find.descendant(of: find.byKey(const ValueKey('tarot-card')), matching: find.text('Fechar')), findsNothing);
      await _finish(tester);
    });

    testWidgets('altura cresce com a descrição longa; largura = área do diálogo (16 px de margem)', (tester) async {
      await _openItem(tester, 'Espada', ability: false);
      final short = tester.getRect(find.byKey(const ValueKey('tarot-card')));
      expect(short.left, 16);
      expect(short.right, 390 - 16);
      await _finish(tester);
      await _openItem(tester, 'Espada', ability: false, description: List.filled(12, 'Uma lâmina antiga com uma longa história.').join('\n'));
      final long = tester.getRect(find.byKey(const ValueKey('tarot-card')));
      expect(long.height, greaterThan(short.height + 100));
      expect(find.text(List.filled(12, 'Uma lâmina antiga com uma longa história.').join('\n')), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('carta maior que a tela: o diálogo rola (carta + ações), sem rolagem dentro da carta', (tester) async {
      await _openItem(tester, 'Espada', ability: false, size: const Size(320, 480), description: List.filled(30, 'Texto longo da descrição.').join('\n'));
      final scroll = find.byKey(const ValueKey('item-details'));
      expect(scroll, findsOneWidget);
      final position = tester.state<ScrollableState>(find.descendant(of: scroll, matching: find.byType(Scrollable)).first).position;
      expect(position.maxScrollExtent, greaterThan(0));
      expect(find.descendant(of: find.byKey(const ValueKey('tarot-card')), matching: find.byType(Scrollable)), findsNothing);
      expect(find.descendant(of: scroll, matching: find.text('Fechar')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });

    testWidgets('em tela larga, a carta não passa de 560', (tester) async {
      await _openItem(tester, 'Espada', ability: false, size: const Size(1200, 900));
      expect(tester.getSize(find.byKey(const ValueKey('tarot-card'))).width, kTarotMaxWidth);
      await _finish(tester);
    });

    test('algarismos romanos', () {
      expect([1, 2, 3, 4, 9, 14].map(tarotRoman).toList(), ['I', 'II', 'III', 'IV', 'IX', 'XIV']);
    });
  });

  group('3) cor de alerta por tema', () {
    test('vermelho em todos, violeta no Vampírico e no Infernal; erro = alerta; aviso âmbar', () {
      for (final preset in appThemes) {
        final expected = preset.id == 'vampire' || preset.id == 'infernal' ? const Color(0xFFB57BFF) : const Color(0xFFE24B4A);
        expect(abyssPaletteFor(preset.id).danger, expected, reason: preset.id);
        expect(buildAppTheme(preset.id, false).colorScheme.error, expected, reason: preset.id);
      }
      expect(kWarningColor, const Color(0xFFF2B33D));
      expect(grimorioSuccessColor, const Color(0xFF6FBF73));
    });

    for (final theme in ['vampire', 'classic']) {
      testWidgets('botão de perigo e lixeira na cor do tema ($theme)', (tester) async {
        final color = abyssPaletteFor(theme).danger;
        await _pump(tester, Scaffold(body: Column(children: [
          DangerButton(key: const ValueKey('danger'), label: 'Excluir', onPressed: () {}),
          const DeleteIcon(key: ValueKey('delete')),
          Builder(builder: (context) => GrimorioNoticeCard(title: 'Aviso', kind: GrimorioNoticeKind.warning, key: ValueKey(GrimorioNoticeCard.colorFor(context, GrimorioNoticeKind.warning)))),
        ])), theme: theme);
        final button = tester.widget<OutlinedButton>(find.descendant(of: find.byKey(const ValueKey('danger')), matching: find.byType(OutlinedButton)));
        expect(button.style!.foregroundColor!.resolve({}), color);
        expect(tester.widget<TrashIcon>(find.descendant(of: find.byKey(const ValueKey('delete')), matching: find.byType(TrashIcon))).color, color);
        expect(find.byKey(const ValueKey(kWarningColor)), findsOneWidget);
        await _finish(tester);
      });
    }
  });

  group('4) Lobo Prata', () {
    test('destaque #9FB8D0 (paleta e seed) e ícone de fichas próprio', () {
      expect(abyssPaletteFor('ocean').gold, const Color(0xFF9FB8D0));
      expect(themePreset('ocean').seed, const Color(0xFF9FB8D0));
      expect(themedMainIcon('ocean', 'characters'), Icons.groups_3_outlined);
      expect(themedMainIcon('ocean', 'characters'), isNot(themedMainIcon('parchment', 'characters')));
      final ids = appThemes.map((t) => t.id);
      expect(ids.map((id) => themedMainIcon(id, 'characters')).toSet(), hasLength(ids.length));
    });
  });

  group('7) botão largo', () {
    testWidgets('coluna fixa do ícone (alinhados) e texto centralizado no botão', (tester) async {
      await _pump(tester, Scaffold(body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          WideButton(key: const ValueKey('a'), icon: const Icon(Icons.add), label: 'Curto', onPressed: () {}),
          const SizedBox(height: 8),
          WideButton(key: const ValueKey('b'), kind: WideButtonKind.danger, icon: const TrashIcon(inheritColor: true), label: 'Um texto bem mais comprido', onPressed: () {}),
        ]),
      )));
      final a = tester.getRect(find.byKey(const ValueKey('a')));
      final b = tester.getRect(find.byKey(const ValueKey('b')));
      expect(a.width, 390 - 32, reason: 'largura toda');
      expect(a.height, greaterThanOrEqualTo(52));
      expect(b.width, a.width, reason: 'mesma largura');
      final iconA = tester.getRect(find.descendant(of: find.byKey(const ValueKey('a')), matching: find.byKey(const ValueKey('wide-button-icon'))));
      final iconB = tester.getRect(find.descendant(of: find.byKey(const ValueKey('b')), matching: find.byKey(const ValueKey('wide-button-icon'))));
      expect(iconA.width, WideButton.iconColumnWidth);
      expect(iconA.center.dx, iconB.center.dx, reason: 'ícones um embaixo do outro');
      for (final key in ['a', 'b']) {
        final label = tester.getRect(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byKey(const ValueKey('wide-button-label'))));
        expect(label.center.dx, closeTo(tester.getRect(find.byKey(ValueKey(key))).center.dx, .5), reason: 'texto centralizado ($key)');
      }
      final danger = tester.widget<OutlinedButton>(find.descendant(of: find.byKey(const ValueKey('b')), matching: find.byType(OutlinedButton)));
      expect(danger.style!.foregroundColor!.resolve({}), kAlertRed);
      await _finish(tester);
    });
  });

  group('8) barra de recurso', () {
    testWidgets('sem moldura nem losangos; ponto de 6 px na cor do recurso à esquerda', (tester) async {
      final key = GlobalKey();
      const colors = [Color(0xFF2D5F96), Color(0xFF5A9BDA)];
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: RepaintBoundary(key: key, child: const SizedBox(width: 200, child: AbyssResourceBar(value: 0, colors: colors)))),
      ));
      final dot = find.byKey(const ValueKey('resource-bar-dot'));
      expect(tester.getSize(dot), const Size(6, 6));
      expect(((tester.widget<Container>(dot).decoration!) as BoxDecoration).color, colors.last);
      expect(tester.getSize(find.byType(AbyssResourceBar)).height, 14);
      final bytes = await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!;
      });
      Color at(int x, int y) {
        final i = (y * 200 + x) * 4;
        return Color.fromARGB(bytes!.getUint8(i + 3), bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
      }

      // Borda de cima e ponta direita: a trilha, sem a linha nem o losango dourados.
      expect(at(100, 0), AbyssPalette.abyss.track);
      expect(at(197, 7), AbyssPalette.abyss.track);
    });
  });

  group('6) árvore', () {
    testWidgets('a) degradê do ramo no cartão (10% junto ao filete → transparente)', (tester) async {
      await _pump(tester, const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), character: _character(tree: _tree, branches: _branches));
      final ink = tester.widget<Ink>(find.byKey(const ValueKey('skill-node-gradient-a')));
      final gradient = (ink.decoration! as BoxDecoration).gradient! as LinearGradient;
      expect(gradient.colors.first, const Color(0xFF3DBE7A).withValues(alpha: .10));
      expect(gradient.colors.last.a, 0);
      await _finish(tester);
    });

    test('c) cor de ramo perto da cor de alerta', () {
      expect(skillTreeBranchNearAlert(const Color(0xFFE03131), kAlertRed), isTrue);
      expect(skillTreeBranchNearAlert(const Color(0xFF3DBE7A), kAlertRed), isFalse);
      expect(skillTreeBranchNearAlert(const Color(0xFFE03131), kAlertViolet), isFalse);
    });

    testWidgets('b) card de ramo: 16/12 de respiro e o rótulo flutuante sem encostar na moldura (texto 1,15)', (tester) async {
      await _loadRealFonts();
      await _pump(tester, const SkillTreeScreen(characterId: 'p1'), size: const Size(320, 900), textScale: 1.15, realFonts: true, character: _character(tree: _tree, branches: _branches));
      await tester.tap(find.byTooltip('Ramos'));
      await _settle(tester);
      final card = tester.getRect(find.byKey(const ValueKey('branch-r1')));
      final padding = tester.widget<Padding>(find.byKey(const ValueKey('branch-card-padding-r1')));
      expect(padding.padding, const EdgeInsets.symmetric(horizontal: 12, vertical: 16));
      final label = tester.getRect(find.text('Nome do ramo'));
      expect(label.top, greaterThan(card.top + 6), reason: 'moldura do card ocupa até ~6 px');
      final name = tester.getRect(find.byKey(const ValueKey('branch-name-r1')));
      final summary = tester.getRect(find.byKey(const ValueKey('branch-description-r1')));
      expect(summary.top - name.bottom, 14);
      final dot = tester.getRect(find.byKey(const ValueKey('branch-color-button-r1')));
      expect(name.left - dot.right, 12);
      expect(dot.center.dy, closeTo((name.top + summary.bottom) / 2, 1));
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });
  });

  group('9) contador, lixeira e chips', () {
    testWidgets('contador: círculo de 28, número de 14 fixo; FittedBox só com 3 dígitos', (tester) async {
      await _pump(tester, Scaffold(body: Column(children: [
        CountBadge.number(7, key: const ValueKey('c7')),
        CountBadge.number(123, key: const ValueKey('c123')),
      ])), textScale: 1.3);
      expect(tester.getSize(find.byKey(const ValueKey('c7'))), const Size(28, 28));
      final seven = tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('c7')), matching: find.byType(Text)));
      expect(seven.style?.fontSize, 14);
      expect(seven.style?.fontWeight, FontWeight.w800);
      expect(find.descendant(of: find.byKey(const ValueKey('c7')), matching: find.byType(FittedBox)), findsNothing);
      expect(find.descendant(of: find.byKey(const ValueKey('c123')), matching: find.byType(FittedBox)), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('lixeira nova: escala com o IconTheme e usa a cor de alerta; DangerButton só com lixeira quando exclui', (tester) async {
      await _pump(tester, Scaffold(body: Column(children: [
        const IconTheme(data: IconThemeData(size: 32), child: TrashIcon(key: ValueKey('big'))),
        const TrashIcon(key: ValueKey('plain')),
        DangerButton(key: const ValueKey('delete'), label: 'Excluir', onPressed: () {}),
        DangerButton(key: const ValueKey('logout'), label: 'Sair sem salvar', icon: const Icon(Icons.logout), onPressed: () {}),
      ])));
      expect(tester.getSize(find.byKey(const ValueKey('big'))), const Size(32, 32));
      final plain = tester.widget<CustomPaint>(find.descendant(of: find.byKey(const ValueKey('plain')), matching: find.byType(CustomPaint)).first);
      expect((plain.painter! as TrashIconPainter).color, kAlertRed);
      expect(find.descendant(of: find.byKey(const ValueKey('delete')), matching: find.byType(TrashIcon)), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('logout')), matching: find.byType(TrashIcon)), findsNothing);
      expect(find.descendant(of: find.byKey(const ValueKey('logout')), matching: find.byIcon(Icons.logout)), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      await _finish(tester);
    });

    testWidgets('filtros: só categorias com itens e 8 px iguais entre os chips', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), size: const Size(800, 2400), character: _character());
      await tester.tap(find.text('Inventário').first);
      await _settle(tester);
      final bar = find.byKey(const ValueKey('item-filter-bar'));
      final chips = find.descendant(of: bar, matching: find.byType(FilterChip));
      expect(chips, findsNWidgets(3), reason: 'Todos, Arma e Outro');
      expect(find.descendant(of: bar, matching: find.byWidgetPredicate((w) => w is SizedBox && w.width == 0 && w.height == 0)), findsNothing);
      final rects = [for (final e in chips.evaluate()) tester.getRect(find.byWidget(e.widget))]..sort((a, b) => a.left.compareTo(b.left));
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].left - rects[i - 1].right, 8);
      }
      await _finish(tester);
    });

    test('chip selecionado: fundo 24%, borda de 2 px, texto e check em cream', () {
      final p = abyssPaletteFor('abyss');
      final chip = buildAppTheme('abyss', false).chipTheme;
      const selected = {WidgetState.selected};
      expect(chip.selectedColor, p.gold.withValues(alpha: .24));
      final side = WidgetStateProperty.resolveAs<BorderSide?>(chip.side, selected)!;
      expect(side.width, 2);
      expect(side.color, p.gold);
      expect(WidgetStateProperty.resolveAs<TextStyle?>(chip.labelStyle, selected)?.color, p.cream);
      expect(chip.checkmarkColor, p.cream);
      final normal = WidgetStateProperty.resolveAs<BorderSide?>(chip.side, const <WidgetState>{})!;
      expect(normal.width, 1);
      expect(chip.backgroundColor, p.gold.withValues(alpha: .10));
    });
  });

  group('2) molduras a 50%', () {
    test('cards a 50% do destaque; diálogos com o filete de antes', () {
      for (final preset in appThemes) {
        final p = abyssPaletteFor(preset.id);
        final theme = buildAppTheme(preset.id, false);
        expect((theme.cardTheme.shape! as AbyssFrameBorder).innerColor, p.gold.withValues(alpha: .5), reason: preset.id);
        expect((theme.dialogTheme.shape! as AbyssFrameBorder).innerColor, p.goldLine, reason: preset.id);
        expect(theme.inputDecorationTheme.enabledBorder, isA<AbyssInputBorder>());
        expect((theme.inputDecorationTheme.enabledBorder! as AbyssInputBorder).borderSide.color, p.goldLine, reason: 'campos sem mudança');
      }
    });
  });
}
