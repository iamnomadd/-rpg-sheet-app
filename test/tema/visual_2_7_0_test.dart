// 2.7.0 — "Fechar" em todas as cartas (centralizado, sem X), fundo
// escurecido de 70% e desfoque só nas cartas/Codex, chips com cor por estado
// (contraste do selecionado >= 4,5), ramo sem contorno extra, moldura num
// único caminho com cor sólida, exportação e "Dados do personagem" como
// carta, selo de arma com "Armas", sprites antigos fora do pacote e medidas
// de desempenho (decodificação da arte pintada e camadas próprias).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/theme.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_share_image.dart';
import 'package:rpg_sheet_app/screens/character/character_sprites.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/widgets/tarot_card.dart';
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
  bool reduce = true,
}) async {
  _view(tester, size, textScale: textScale);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': reduce, 'theme_id': theme});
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

Future<void> _openItem(WidgetTester tester, String name, {required bool ability, Size size = const Size(390, 844), String description = 'Corta.', bool reduce = true}) async {
  await _pump(tester, _opener(name, ability: ability), size: size, character: _character(description: description), reduce: reduce);
  await tester.tap(find.text('abrir'));
  await _settle(tester);
}


double _luminance(Color c) => c.computeLuminance();
double _contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + .05) / (math.min(la, lb) + .05);
}

/// Fechar: presente, centralizado na carta, ~130 px, sem X no topo.
void _expectClose(WidgetTester tester) {
  final close = find.byKey(const ValueKey('tarot-close'));
  expect(close, findsOneWidget);
  expect(find.descendant(of: close, matching: find.text('Fechar')), findsOneWidget);
  final card = tester.getRect(find.byKey(const ValueKey('tarot-card')));
  final rect = tester.getRect(close);
  expect(rect.center.dx, closeTo(card.center.dx, .5));
  expect(rect.width, kTarotCloseWidth);
  expect(rect.top, greaterThan(card.bottom));
  expect(find.byIcon(Icons.close), findsNothing);
  expect(find.byIcon(Icons.close_rounded), findsNothing);
  expect(find.byType(CloseButton), findsNothing);
}

const _redBranches = [
  {'id': 'r1', 'name': 'Sangue', 'color': 0xFFE03131},
];

Character _shareCharacter({int abilities = 3, List<String> conditions = const []}) => Character(
      id: 'p1',
      name: 'Aaron',
      systemId: 'sys',
      race: 'Elfo',
      className: 'Guerreiro',
      level: 2,
      attributes: {'Força': 2, 'Destreza': 3},
      resourceValues: {'Vida': 7},
      resourceMaxValues: {'Vida': 10},
      abilities: [for (var i = 0; i < abilities; i++) 'Hab $i'],
      abilityDetails: {for (var i = 0; i < abilities; i++) 'Hab $i': {'category': 'Técnica', 'cost': 1, 'resource': 'Vida'}},
      abilityDescriptions: {for (var i = 0; i < abilities; i++) 'Hab $i': 'Uma descrição longa da habilidade.'},
      conditions: conditions,
    );

void main() {
  group('1) cartas: Fechar', () {
    testWidgets('detalhes do item: só "Fechar" embaixo (sem Usar/Atacar), centralizado, sem X', (tester) async {
      await _openItem(tester, 'Espada', ability: false);
      _expectClose(tester);
      expect(find.byKey(const ValueKey('tarot-actions-area')), findsNothing);
      expect(find.text('Atacar'), findsNothing);
      expect(find.text('Usar'), findsNothing);
      await _finish(tester);
    });

    testWidgets('detalhes da habilidade: só "Fechar"', (tester) async {
      await _openItem(tester, 'Golpe', ability: true);
      _expectClose(tester);
      expect(find.byKey(const ValueKey('tarot-actions-area')), findsNothing);
      await _finish(tester);
    });

    testWidgets('"Fechar" fecha a carta', (tester) async {
      await _openItem(tester, 'Espada', ability: false);
      await tester.tap(find.byKey(const ValueKey('tarot-close')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('tarot-card')), findsNothing);
      await _finish(tester);
    });

    testWidgets('nó da árvore: ação principal, lápis e lixeira numa linha e "Fechar" embaixo', (tester) async {
      await _pump(tester, const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), size: const Size(600, 900), character: _character(tree: _tree, branches: _branches));
      await tester.tap(find.text('Golpe Firme').first);
      await _settle(tester);
      _expectClose(tester);
      final primary = tester.getRect(find.byKey(const ValueKey('node-primary-action')));
      final edit = tester.getRect(find.byTooltip('Editar'));
      final delete = tester.getRect(find.byTooltip('Excluir'));
      expect(edit.center.dy, closeTo(primary.center.dy, 1));
      expect(delete.center.dy, closeTo(primary.center.dy, 1));
      expect(tester.getRect(find.byKey(const ValueKey('tarot-close'))).top, greaterThan(primary.bottom));
      await _finish(tester);
    });

    testWidgets('Codex dos atributos e da árvore: "Fechar" no mesmo lugar', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), size: const Size(800, 1600), character: _character());
      await tester.tap(find.text('Status').hitTestable().first);
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('attribute-codex')).first);
      await _settle(tester);
      _expectClose(tester);
      expect(find.widgetWithText(FilledButton, 'Fechar'), findsNothing);
      await _finish(tester);

      await _pump(tester, const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), character: _character(tree: _tree, branches: _branches));
      await tester.tap(find.byKey(const ValueKey('skill-tree-codex-button')));
      await _settle(tester);
      _expectClose(tester);
      await _finish(tester);
    });
  });

  group('2) fundo atrás das janelas', () {
    testWidgets('escurecimento de 70% em qualquer diálogo, sem desfoque no diálogo comum', (tester) async {
      await _pump(tester, Scaffold(body: Builder(builder: (context) => TextButton(onPressed: () => showDialog<void>(context: context, builder: (_) => const AlertDialog(title: Text('Oi'))), child: const Text('abrir')))));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final barriers = tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).where((b) => b.color != null && b.color!.a > 0).toList();
      expect(barriers.last.color, Colors.black.withValues(alpha: .70));
      expect(find.byType(BackdropFilter), findsNothing);
      await _finish(tester);
    });

    testWidgets('carta: desfoque leve (sigma 3) só enquanto aberta e escurecimento de 70%', (tester) async {
      await _openItem(tester, 'Espada', ability: false, reduce: false);
      final blur = tester.widget<BackdropFilter>(find.byKey(const ValueKey('tarot-backdrop-blur')));
      expect(blur.filter, ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3));
      expect(find.byType(BackdropFilter), findsOneWidget);
      final barrier = tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).where((b) => b.color != null && b.color!.a > 0).last;
      expect(barrier.color, Colors.black.withValues(alpha: .70));
      await tester.tap(find.byKey(const ValueKey('tarot-close')));
      await _settle(tester);
      expect(find.byType(BackdropFilter), findsNothing);
      await _finish(tester);
    });

    testWidgets('com "reduzir movimento": sem desfoque, só o escurecimento', (tester) async {
      await _openItem(tester, 'Espada', ability: false);
      expect(find.byType(BackdropFilter), findsNothing);
      await _finish(tester);
    });
  });

  group('3) chips', () {
    for (final preset in appThemes) {
      testWidgets('cores por estado e contraste do selecionado >= 4,5 (${preset.id})', (tester) async {
        await _pump(tester, Scaffold(body: Center(child: Wrap(children: [
          FilterChip(key: const ValueKey('on'), selected: true, label: const Text('Sel'), onSelected: (_) {}),
          FilterChip(key: const ValueKey('off'), selected: false, label: const Text('Nao'), onSelected: (_) {}),
          const Chip(key: ValueKey('plain'), label: Text('Chip')),
          ChoiceChip(key: const ValueKey('choice'), selected: true, label: const Text('Esc'), onSelected: (_) {}),
        ]))), theme: preset.id);
        final p = abyssPaletteFor(preset.id);
        Color? colorOf(String text) => tester.renderObject<RenderParagraph>(find.text(text)).text.style?.color;
        expect(colorOf('Sel'), p.cream);
        expect(colorOf('Esc'), p.cream);
        expect(colorOf('Nao'), p.goldLight);
        expect(colorOf('Chip'), p.goldLight);
        final chip = Theme.of(tester.element(find.byKey(const ValueKey('on')))).chipTheme;
        expect(WidgetStateProperty.resolveAs(chip.side, {WidgetState.selected})!.width, 2);
        expect(WidgetStateProperty.resolveAs(chip.side, <WidgetState>{})!.width, 1);
        expect(chip.selectedColor, p.gold.withValues(alpha: .24));
        expect(chip.backgroundColor, p.gold.withValues(alpha: .10));
        expect(chip.checkmarkColor, p.cream);
        final selectedBg = Color.alphaBlend(p.gold.withValues(alpha: .24), p.card);
        expect(_contrast(p.cream, selectedBg), greaterThanOrEqualTo(4.5), reason: preset.id);
        await _finish(tester);
      });
    }
  });

  group('4) árvore', () {
    testWidgets('ramo vermelho: sem contorno extra no filete nem no círculo', (tester) async {
      await _pump(tester, const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), character: _character(tree: _tree, branches: _redBranches));
      final stripe = tester.widget<Container>(find.byKey(const ValueKey('skill-node-stripe-a')));
      expect(stripe.color, const Color(0xFFE03131));
      expect(stripe.decoration, isNull);
      await tester.tap(find.byTooltip('Ramos'));
      await _settle(tester);
      final dot = tester.widget<Container>(find.byKey(const ValueKey('branch-color-dot')).first);
      expect((dot.decoration! as BoxDecoration).border, isNull);
      await _finish(tester);
    });
  });

  group('5) moldura chanfrada', () {
    testWidgets('um caminho só para o filete e os entalhes, cor sólida sobre o fundo', (tester) async {
      await _pump(tester, Builder(builder: (context) {
        final shape = Theme.of(context).cardTheme.shape!;
        return Center(child: SizedBox(key: const ValueKey('framed'), width: 200, height: 120, child: DecoratedBox(decoration: ShapeDecoration(shape: shape))));
      }));
      final p = AbyssPalette.of(tester.element(find.byKey(const ValueKey('framed'))));
      final box = tester.renderObject(find.byKey(const ValueKey('framed')));
      expect(box, paintsExactlyCountTimes(#drawLine, 0));
      expect(box, paintsExactlyCountTimes(#drawPath, 2));
      final inner = Color.alphaBlend(p.frameLine, p.card);
      expect(inner.a, 1);
      expect(box, paints..path(style: PaintingStyle.stroke)..path(style: PaintingStyle.stroke, color: inner));
      await _finish(tester);
    });

    test('mesma cor final da linha translúcida sobre o card', () {
      final p = abyssPaletteFor('classic');
      expect(abyssSolidStroke(p.frameLine, p.card), Color.alphaBlend(p.frameLine, p.card));
      expect(abyssSolidStroke(p.gold, p.card), p.gold);
      expect(abyssSolidStroke(p.frameLine, null), p.frameLine);
    });
  });

  group('7) exportação como carta', () {
    Future<void> pumpShare(WidgetTester tester, Character c) async {
      await _pump(tester, Scaffold(body: SingleChildScrollView(child: Center(child: CharacterShareCard(character: c, system: _system())))), size: const Size(400, 900));
    }

    testWidgets('selo com o nível em romanos, faixa do nome, "Sistema · Raça", categoria, atributos e rodapé', (tester) async {
      await pumpShare(tester, _shareCharacter());
      expect(tester.widget<Text>(find.byKey(const ValueKey('share-seal-level'))).data, 'II');
      expect(tester.widget<Text>(find.byKey(const ValueKey('share-name'))).style?.fontFamily, abyssTitleFontFamily);
      expect(tester.widget<Text>(find.byKey(const ValueKey('share-subtitle'))).data, 'Sistema de Teste · Elfo');
      expect(find.descendant(of: find.byKey(const ValueKey('share-category')), matching: find.text('Guerreiro · Nível 2')), findsOneWidget);
      expect(find.byKey(const ValueKey('share-art-halo')), findsOneWidget);
      expect(find.byKey(const ValueKey('share-attribute-Força')), findsOneWidget);
      expect(find.text('ATRIBUTOS'), findsOneWidget);
      expect(find.text('HABILIDADES'), findsOneWidget);
      expect(find.byKey(const ValueKey('share-ability-stripe-Hab 0')), findsOneWidget);
      expect(find.byKey(const ValueKey('share-ability-description-Hab 0')), findsNothing);
      expect(find.text('Uma descrição longa da habilidade.'), findsNothing);
      expect(tester.widget<Text>(find.byKey(const ValueKey('share-conditions'))).data, 'Nenhuma condição ativa');
      expect(find.text('Grimório'), findsOneWidget);
      final size = tester.getSize(find.byKey(const ValueKey('share-card')));
      expect(size.width, shareCardWidth);
      expect(size.height, inInclusiveRange(shareCardMinHeight, shareCardMaxHeight));
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });

    testWidgets('muitas habilidades: uma carta só, com "+N", sem cortar', (tester) async {
      await pumpShare(tester, _shareCharacter(abilities: 30, conditions: ['Envenenado']));
      final context = tester.element(find.byKey(const ValueKey('share-card')));
      expect(shareCardPageCount(context, _shareCharacter(abilities: 30, conditions: ['Envenenado']), _system()), 1);
      final more = tester.widget<Text>(find.byKey(const ValueKey('share-abilities-more')));
      final shown = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('share-ability-stripe-')).evaluate().length;
      expect(more.data, '+${30 - shown}');
      expect(tester.widget<Text>(find.byKey(const ValueKey('share-conditions'))).data, 'Envenenado');
      expect(tester.getSize(find.byKey(const ValueKey('share-card'))).height, inInclusiveRange(shareCardMinHeight, shareCardMaxHeight));
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });
  });

  group('8) "Dados do personagem" como carta', () {
    Future<void> open(WidgetTester tester, {Size size = const Size(390, 844), double textScale = 1}) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), size: size, textScale: textScale, character: _character());
      await tester.tap(find.byKey(const ValueKey('sheet-header-edit')).first);
      await _settle(tester);
    }

    testWidgets('selo do lápis, faixa "Dados do personagem", pares lado a lado, Cancelar/Salvar fora', (tester) async {
      await open(tester);
      expect(find.byKey(const ValueKey('tarot-seal-pencil')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('tarot-name-band')), matching: find.text('Dados do personagem')), findsOneWidget);
      double top(String key) => tester.getRect(find.byKey(ValueKey(key))).top;
      expect(top('character-basic-class'), top('character-basic-race'));
      expect(top('character-basic-level'), top('character-movement'));
      expect(top('character-basic-player'), greaterThan(top('character-basic-name')));
      expect(top('character-basic-background'), greaterThan(top('character-basic-class')));
      final card = tester.getRect(find.byKey(const ValueKey('tarot-card')));
      expect(tester.getRect(find.widgetWithText(OutlinedButton, 'Cancelar')).top, greaterThan(card.bottom));
      expect(tester.getRect(find.widgetWithText(FilledButton, 'Salvar')).top, greaterThan(card.bottom));
      expect(find.byKey(const ValueKey('tarot-close')), findsNothing);
      await _finish(tester);
    });

    testWidgets('tela estreita com texto grande: pares empilhados, sem estouro', (tester) async {
      await open(tester, size: const Size(320, 900), textScale: 1.5);
      double top(String key) => tester.getRect(find.byKey(ValueKey(key))).top;
      expect(top('character-basic-race'), greaterThan(top('character-basic-class')));
      expect(top('character-movement'), greaterThan(top('character-basic-level')));
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });

    testWidgets('Salvar grava como antes', (tester) async {
      await open(tester);
      await tester.enterText(find.byKey(const ValueKey('character-basic-race')), 'Anão');
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      await _settle(tester);
      expect(_state.characters.single.race, 'Anão');
      await _finish(tester);
    });
  });

  group('9) selo de arma', () {
    test('"Arma"/"Armas" sem diferenciar maiúsculas', () {
      for (final category in ['Arma', 'Armas', 'arma', 'ARMAS', ' Armas ']) {
        expect(itemDetailsSeal({'category': category}, ability: false).kind, TarotSealKind.sword, reason: category);
      }
      expect(itemDetailsSeal({'category': 'Armadura'}, ability: false).kind, TarotSealKind.backpack);
      expect(itemDetailsSeal({'category': 'Armas'}, ability: true).kind, TarotSealKind.star);
    });
  });

  group('11) sprites antigos fora do pacote', () {
    test('pubspec lista só os sprites em uso; todos existem', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final listed = RegExp(r'^\s*- (assets/character2d/[^\s]+)\s*$', multiLine: true).allMatches(pubspec).map((m) => m.group(1)!).toSet();
      expect(listed.any((a) => a.endsWith('/')), isFalse, reason: 'a pasta inteira não pode entrar');
      for (final old in ['vampiric_', 'cyberpunk_', 'pirate_skeleton_', '.webp']) {
        expect(listed.where((a) => a.contains(old)), isEmpty, reason: old);
      }
      final used = <String>{};
      for (final preset in appThemes) {
        for (final pose in ['normal', 'agony', 'critical', 'incapacitated']) {
          used.add(characterSpritePath(themeId: preset.id, pose: pose));
        }
      }
      expect(listed, containsAll(used));
      for (final asset in listed) {
        expect(File(asset).existsSync(), isTrue, reason: asset);
      }
      // Os antigos continuam no repositório (sem alteração).
      expect(File('assets/character2d/vampiric_normal.png').existsSync(), isTrue);
    });
  });

  group('10) desempenho', () {
    test('arte pintada decodificada no tamanho exibido; pixel art inteira', () {
      expect(characterSpriteCacheHeight(CharacterArtStyle.painted, 1), 212);
      expect(characterSpriteCacheHeight(CharacterArtStyle.painted, 2), 424);
      expect(characterSpriteCacheHeight(CharacterArtStyle.pixel, 2), isNull);
    });
  });
}
