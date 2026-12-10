// 2.1.0 — personagem 2D do tema Arcano em arte pintada (estilo por tema:
// pixel ou painted), respiração leve no Crítico e o Códice da árvore na
// linha do título (contador, Ramos e "+" na linha de baixo).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_painted_breath.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_sprites.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _poses = ['incapacitated', 'critical', 'agony', 'normal'];

/// Vida para cada pose (máximo 10).
const _lifeFor = {'incapacitated': 0, 'critical': 2, 'agony': 4, 'normal': 10};

Future<void> _settle(WidgetTester tester, [int steps = 6]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Ficha aberta na aba Em Cena (card "Estado do personagem") no [theme].
Future<void> _pumpSheet(WidgetTester tester, {required String theme, int life = 10, bool reduceMotion = false, Size size = const Size(800, 4000)}) async {
  _view(tester, size);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'theme_id': theme, 'reduce_animations': reduceMotion});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', resources: ['Vida']));
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', resourceValues: {'Vida': life}, resourceMaxValues: {'Vida': 10}));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme(theme, false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await tester.pump(const Duration(milliseconds: 500));
}

/// 2.7.0: a arte pintada vem num ResizeImage (decodificada no tamanho exibido).
ImageProvider _unwrap(ImageProvider image) => image is ResizeImage ? image.imageProvider : image;

Finder _sprite(String fragment) =>
    find.byWidgetPredicate((w) => w is Image && _unwrap(w.image) is AssetImage && (_unwrap(w.image) as AssetImage).assetName.contains(fragment));

Finder get _card => find.ancestor(of: find.text('Estado do personagem'), matching: find.byType(Card)).first;

Future<AppState> _treeState({bool branches = true}) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', resources: ['Vida'], attributes: ['Força', 'Mente'], treeBranches: branches, treeRanks: true));
  return state;
}

Future<void> _pumpTree(WidgetTester tester, {Size size = const Size(800, 1600), bool branches = true, double textScale = 1.0}) async {
  _view(tester, size);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final state = await _treeState(branches: branches);
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', skillTree: [
    {'id': 'a', 'name': 'Nó a', 'parentId': '', 'level': 1, 'unlocked': true, 'branchId': 'r1'},
    {'id': 'b', 'name': 'Nó b', 'parentId': 'a', 'level': 2, 'unlocked': false},
  ], skillTreeBranches: [
    {'id': 'r1', 'name': 'Ataque', 'color': 0xFFE05A5A},
  ]));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SkillTreeScreen(characterId: 'p1')),
  ));
  await _settle(tester);
}

/// Centro vertical do botão [button] menos o centro do texto do título.
double _codexOffset(WidgetTester tester, Key button, String title) {
  final center = tester.getCenter(find.byKey(button)).dy;
  final text = tester.getCenter(find.descendant(of: find.byType(AbyssTabTitle), matching: find.text(title)).first).dy;
  return center - text;
}

void main() {
  group('estilo da arte por tema', () {
    // 2.2.0: o Pirata ('parchment') passou a ser arte pintada (pedido).
    // 2.3.0: Vampírico e Cyberpunk também passaram a arte pintada (pedido).
    test("'arcane', 'parchment', 'vampire' e 'cyberpunk' = painted; o padrão = pixel", () {
      expect(characterArtStyleFor('arcane'), CharacterArtStyle.painted);
      expect(characterArtStyleFor('parchment'), CharacterArtStyle.painted);
      expect(characterArtStyleFor('vampire'), CharacterArtStyle.painted);
      expect(characterArtStyleFor('cyberpunk'), CharacterArtStyle.painted);
      for (final theme in ['classic', 'abyss', 'tema-desconhecido']) {
        expect(characterArtStyleFor(theme), CharacterArtStyle.pixel, reason: theme);
      }
      expect(characterSpriteFilterQuality(CharacterArtStyle.pixel), FilterQuality.none);
      expect(characterSpriteAntiAlias(CharacterArtStyle.pixel), isFalse);
      expect(characterSpriteFilterQuality(CharacterArtStyle.painted), FilterQuality.medium);
      expect(characterSpriteAntiAlias(CharacterArtStyle.painted), isTrue);
    });

    test('sprites do Arcano: os 4 estados em arcane_*.png; os outros temas com os caminhos de antes', () {
      for (final pose in _poses) {
        expect(characterSpritePath(themeId: 'arcane', pose: pose), 'assets/character2d/arcane_$pose.png');
      }
      expect(characterUsesSpecialSprite('arcane'), isTrue);
      // 2.3.0: personagens pintados novos (pedido).
      expect(characterSpritePath(themeId: 'vampire', pose: 'critical'), 'assets/character2d/vampire_painted_critical.png');
      expect(characterSpritePath(themeId: 'cyberpunk', pose: 'normal'), 'assets/character2d/cyber_merc_normal.png');
      // 2.2.0: o Pirata usa o pirata esqueleto (pedido).
      expect(characterSpritePath(themeId: 'parchment', pose: 'critical'), 'assets/character2d/pirate_captain_critical.png');
      expect(characterSpritePath(themeId: 'classic', pose: 'agony'), 'assets/character2d/agony.png');
    });

    test('respiração: escala vertical ≤ 1,015, topo sobe ≤ 2 px, começa e termina em repouso', () {
      var maxScale = 1.0;
      for (var i = 0; i <= 100; i++) {
        final b = paintedBreathAt(i / 100, height: 182);
        expect(b.scaleY, inInclusiveRange(1.0, 1 + paintedBreathMaxScale));
        expect(b.offset, inInclusiveRange(0.0, paintedBreathMaxOffset + 1e-9));
        if (b.scaleY > maxScale) maxScale = b.scaleY;
      }
      expect(maxScale, greaterThan(1.0));
      expect(paintedBreathAt(0, height: 182).scaleY, 1.0);
      expect(paintedBreathAt(1, height: 182).scaleY, closeTo(1.0, 1e-9));
      expect(paintedBreathPeriod, const Duration(milliseconds: 2400));
    });
  });

  group('card de combate', () {
    // 2.3.0: o Vampírico virou arte pintada; o exemplo de pixel passa a ser
    // o tema padrão.
    testWidgets('Arcano: FilterQuality.medium e isAntiAlias true; padrão (pixel): none e false', (tester) async {
      await _pumpSheet(tester, theme: 'arcane');
      final arcane = tester.widget<Image>(_sprite('arcane_normal.png'));
      expect(arcane.filterQuality, FilterQuality.medium);
      expect(arcane.isAntiAlias, isTrue);
      expect(arcane.fit, BoxFit.contain);
      await _finish(tester);

      await _pumpSheet(tester, theme: 'classic');
      final pixel = tester.widget<Image>(_sprite('assets/character2d/normal.png'));
      expect(pixel.filterQuality, FilterQuality.none);
      expect(pixel.isAntiAlias, isFalse);
      await _finish(tester);
    });

    testWidgets('Crítico no Arcano: respira (escala ≤ 1,015, topo ≤ 2 px, pés parados, sem rotação)', (tester) async {
      await _pumpSheet(tester, theme: 'arcane', life: 2);
      final image = _sprite('arcane_critical.png');
      expect(image, findsOneWidget);
      final transform = find.byKey(const ValueKey('painted-breath'));
      expect(transform, findsOneWidget);
      final bottom = tester.getRect(image).bottom;
      var maxScale = 1.0;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final m = tester.widget<Transform>(transform).transform;
        final scaleY = m.entry(1, 1);
        expect(scaleY, inInclusiveRange(1.0, 1.015));
        expect(m.entry(0, 0), 1.0, reason: 'sem escala na horizontal');
        expect(m.entry(0, 1), 0.0, reason: 'sem rotação');
        expect(m.entry(1, 0), 0.0, reason: 'sem rotação');
        final rect = tester.getRect(image);
        expect(rect.bottom, closeTo(bottom, 0.01), reason: 'pés na linha do chão');
        // Em repouso a imagem tem 212 px (área da 2.2.0): o topo sobe no
        // máximo 2 px.
        expect(rect.height - 212, inInclusiveRange(-0.01, 2.01), reason: 'deslocamento até 2 px');
        if (scaleY > maxScale) maxScale = scaleY;
      }
      expect(maxScale, greaterThan(1.005), reason: 'anima');
      await _finish(tester);
    });

    testWidgets('Crítico no Arcano com "reduzir movimento": escala 1 e deslocamento 0', (tester) async {
      await _pumpSheet(tester, theme: 'arcane', life: 2, reduceMotion: true);
      final image = _sprite('arcane_critical.png');
      final first = tester.getRect(image);
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final m = tester.widget<Transform>(find.byKey(const ValueKey('painted-breath'))).transform;
        expect(m.entry(1, 1), 1.0);
        expect(tester.getRect(image), first);
      }
      await _finish(tester);
    });

    testWidgets('tema pixel (padrão) no Crítico continua sem a respiração da arte pintada', (tester) async {
      await _pumpSheet(tester, theme: 'classic', life: 2);
      expect(_sprite('assets/character2d/critical.png'), findsOneWidget);
      expect(find.byKey(const ValueKey('painted-breath')), findsNothing);
      await _finish(tester);
    });

    testWidgets('o card tem a mesma altura nos 4 estados do Arcano', (tester) async {
      final heights = <double>[];
      for (final pose in _poses) {
        await _pumpSheet(tester, theme: 'arcane', life: _lifeFor[pose]!);
        expect(_sprite('arcane_$pose.png'), findsOneWidget, reason: pose);
        expect(find.descendant(of: _card, matching: find.byWidgetPredicate((w) => w is SizedBox && w.height == 220)), findsOneWidget, reason: pose);
        heights.add(tester.getSize(_card).height);
        await _finish(tester);
      }
      expect(heights.toSet(), hasLength(1), reason: '$heights');
    });
  });

  group('Códice da árvore', () {
    testWidgets('Códice na linha do título, centro igual ao dos atributos (±1 px); Ramos e "+" na linha do contador', (tester) async {
      // Atributos (aba Status da ficha).
      _view(tester, const Size(800, 2400));
      final state = await _treeState();
      state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: {'Força': 1, 'Mente': 2}));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
      ));
      await tester.pump(const Duration(milliseconds: 500));
      final tab = find.text('Status').first;
      await tester.ensureVisible(tab);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(tab);
      await _settle(tester, 8);
      final attributes = _codexOffset(tester, const ValueKey('attribute-codex'), 'Atributos');
      final attributesSize = tester.getSize(find.byKey(const ValueKey('attribute-codex')));
      await _finish(tester);

      await _pumpTree(tester);
      final codex = find.byKey(const ValueKey('skill-tree-codex-button'));
      final titleRow = tester.getRect(find.byKey(const ValueKey('skill-tree-title-row')));
      final counterRow = tester.getRect(find.byKey(const ValueKey('skill-tree-counter-row')));
      // Na linha do título, com o mesmo tamanho e alinhamento.
      expect(titleRow.contains(tester.getCenter(codex)), isTrue);
      expect(tester.getSize(codex), attributesSize);
      expect(_codexOffset(tester, const ValueKey('skill-tree-codex-button'), 'Árvore de Habilidades'), closeTo(attributes, 1));
      // Ramos e "+" na linha do contador (abaixo do Códice).
      for (final tooltip in ['Ramos', 'Nova habilidade']) {
        final center = tester.getCenter(find.byTooltip(tooltip));
        expect(counterRow.contains(center), isTrue, reason: tooltip);
        expect(center.dy, greaterThan(tester.getRect(codex).bottom), reason: tooltip);
      }
      // Contador sem "role para ver toda a árvore".
      expect(tester.widget<Text>(find.byKey(const ValueKey('skill-tree-counter'))).data, '1 de 2 desbloqueada(s)');
      expect(find.textContaining('role para ver'), findsNothing);
      await _finish(tester);
    });

    testWidgets('sem ramos: só o "+" na linha do contador', (tester) async {
      await _pumpTree(tester, branches: false);
      expect(find.byTooltip('Ramos'), findsNothing);
      expect(tester.getRect(find.byKey(const ValueKey('skill-tree-counter-row'))).contains(tester.getCenter(find.byTooltip('Nova habilidade'))), isTrue);
      await _finish(tester);
    });

    for (final textScale in const [1.0, 2.0]) {
      testWidgets('em 320 px (texto $textScale) o Códice continua na linha do título, sem estouro', (tester) async {
        final overflows = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) => details.toString().contains('overflowed') ? overflows.add(details.toString()) : previous?.call(details);
        addTearDown(() => FlutterError.onError = previous);
        await _pumpTree(tester, size: const Size(320, 900), textScale: textScale);
        final titleRow = tester.getRect(find.byKey(const ValueKey('skill-tree-title-row')));
        final codex = tester.getRect(find.byKey(const ValueKey('skill-tree-codex-button')));
        expect(titleRow.contains(codex.center), isTrue);
        expect(codex.right, lessThanOrEqualTo(320));
        final title = tester.getRect(find.byType(AbyssTabTitle));
        expect(title.right, lessThanOrEqualTo(codex.left));
        await _finish(tester);
        FlutterError.onError = previous;
        expect(overflows, isEmpty, reason: overflows.join('\n'));
      });
    }
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(1920, 1080)]) {
    testWidgets('sem estouro em ${size.width.toInt()}x${size.height.toInt()}: árvore e card do Arcano', (tester) async {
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
      await _pumpTree(tester, size: size);
      await _finish(tester);
      for (final pose in _poses) {
        await _pumpSheet(tester, theme: 'arcane', life: _lifeFor[pose]!, size: size);
        await _finish(tester);
      }
      FlutterError.onError = previous;
      expect(overflows.where((o) => o.contains('skill_tree_screen.dart') || o.contains('character_2d.dart') || o.contains('character_painted_breath.dart')), isEmpty,
          reason: overflows.join('\n'));
    });
  }
}
