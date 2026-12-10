// 2.9.0+229 — botões curtos centralizados (mínima 112 × 44, 12 px entre eles,
// margem de 24 px nos diálogos do celular), ícones decodificados no tamanho
// exibido, pré-carregamento depois do primeiro frame, "select" nas telas e
// listas sob demanda.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' as w;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_attribute_art.dart';
import 'package:rpg_sheet_app/app/abyss_icon_cache.dart';
import 'package:rpg_sheet_app/app/abyss_resource_art.dart';
import 'package:rpg_sheet_app/app/abyss_tab_art.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/app_precache.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/campaigns/campaigns_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_sprites.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/screens/settings/settings_screen.dart';
import 'package:rpg_sheet_app/screens/settings/sync_screen.dart';
import 'package:rpg_sheet_app/screens/systems/systems_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/widgets/lazy_list.dart';
import 'package:rpg_sheet_app/widgets/short_buttons.dart';
import 'package:rpg_sheet_app/widgets/tarot_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Larguras reais dos rótulos (a fonte de teste deixa cada letra com 14 px).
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

late AppState _state;

Future<void> _pump(WidgetTester tester, Widget home, {Size size = const Size(390, 844), double dpr = 1, bool? narrow, String theme = 'abyss', void Function(AppState)? setup}) async {
  tester.view.physicalSize = size * dpr;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'theme_id': theme});
  _state = AppState();
  await _state.load();
  setup?.call(_state);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme(theme, false, narrow: narrow ?? size.width < kAbyssDialogNarrowWidth), home: home),
  ));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Widget _dialogOpener({String no = 'Cancelar', String yes = 'Salvar', String content = 'Conteúdo'}) => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Teste'),
                content: Text(content),
                actions: abyssDialogActions([
                  OutlinedButton(onPressed: () => Navigator.pop(dialogContext), child: Text(no)),
                  FilledButton(onPressed: () => Navigator.pop(dialogContext), child: Text(yes)),
                ]),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );

Widget _tarotOpener() => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => TarotDialog(
                card: const TarotCard(seal: TarotSeal.tier(1), title: 'Carta'),
                showClose: false,
                actions: [
                  OutlinedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
                  FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Salvar')),
                ],
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );

Finder _dialogMaterial() => find.descendant(of: find.byType(Dialog), matching: find.byType(Material)).first;

Rect _button(WidgetTester tester, String label) =>
    tester.getRect(find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)).first);

AssetImage _assetOf(ImageProvider p) => (p is ResizeImage ? p.imageProvider : p) as AssetImage;

RpgSystem _system() => RpgSystem(id: 'sys', name: 'Sistema de Teste', attributes: ['Força', 'Destreza'], resources: ['Vida', 'Mana']);

Character _character() => Character(
      id: 'p1',
      name: 'Aaron',
      systemId: 'sys',
      attributes: {'Força': 2, 'Destreza': 3},
      resourceValues: {'Vida': 10, 'Mana': 4},
      resourceMaxValues: {'Vida': 10, 'Mana': 4},
    );

void main() {
  setUpAll(_loadRealFonts);

  group('1) botões curtos: um padrão centralizado', () {
    test('constantes: mínima 112 × 44 e 12 px entre os botões', () {
      expect(kShortButtonMinWidth, 112);
      expect(kShortButtonMinHeight, 44);
      expect(kShortButtonGap, 12);
      expect(kTarotCloseWidth, kShortButtonMinWidth);
    });

    testWidgets('diálogo comum em 360 px: lado a lado, ≥ 112 × 44, 12 px entre eles, centralizados', (tester) async {
      await _pump(tester, _dialogOpener(), size: const Size(360, 800));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final cancel = _button(tester, 'Cancelar');
      final save = _button(tester, 'Salvar');
      expect(cancel.width, greaterThanOrEqualTo(112));
      expect(save.width, greaterThanOrEqualTo(112));
      expect(cancel.height, greaterThanOrEqualTo(44));
      expect(save.height, greaterThanOrEqualTo(44));
      expect(cancel.center.dy, closeTo(save.center.dy, .5), reason: 'mesma linha em 360 px');
      expect(save.left - cancel.right, closeTo(12, .5));
      final dialog = tester.getRect(_dialogMaterial());
      expect((cancel.left + save.right) / 2, closeTo(dialog.center.dx, .5), reason: 'centralizados');
      await _finish(tester);
    });

    // 112 + 12 + 112 + 2 × 24 (ações) + 2 × 24 (margem) = 332 px.
    testWidgets('diálogo comum em 332 px: ainda lado a lado', (tester) async {
      await _pump(tester, _dialogOpener(), size: const Size(332, 800));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      expect(_button(tester, 'Cancelar').center.dy, closeTo(_button(tester, 'Salvar').center.dy, .5));
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });

    testWidgets('sem espaço (300 px): empilham centralizados, principal em cima', (tester) async {
      await _pump(tester, _dialogOpener(), size: const Size(300, 800));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final cancel = _button(tester, 'Cancelar');
      final save = _button(tester, 'Salvar');
      expect(save.bottom, lessThanOrEqualTo(cancel.top), reason: 'principal em cima');
      final dialog = tester.getRect(_dialogMaterial());
      expect(save.center.dx, closeTo(dialog.center.dx, .5));
      expect(cancel.center.dx, closeTo(dialog.center.dx, .5));
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });

    testWidgets('rótulo longo: o botão cresce além de 112', (tester) async {
      await _pump(tester, _dialogOpener(yes: 'Enviar mesmo assim'), size: const Size(390, 800));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      expect(_button(tester, 'Enviar mesmo assim').width, greaterThan(112));
      await _finish(tester);
    });

    testWidgets('celular (< 600 px): margem lateral de 24 px no diálogo comum', (tester) async {
      // Conteúdo longo: o diálogo ocupa toda a largura disponível.
      await _pump(tester, _dialogOpener(content: 'Um texto bem comprido ' * 12), size: const Size(360, 800));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final dialog = tester.getRect(_dialogMaterial());
      expect(dialog.left, closeTo(24, .5));
      expect(360 - dialog.right, closeTo(24, .5));
      await _finish(tester);
    });

    testWidgets('tela larga: margem de 40 px e o limite de 560 como antes', (tester) async {
      expect(abyssDialogInsetPadding(false).left, 40);
      expect(abyssDialogInsetPadding(true).left, 24);
      await _pump(tester, _dialogOpener(), size: const Size(1000, 800));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final dialog = tester.getRect(_dialogMaterial());
      expect(dialog.width, lessThanOrEqualTo(560));
      final theme = Theme.of(tester.element(find.text('Teste')));
      expect(theme.dialogTheme.insetPadding, abyssDialogInsetPadding(false));
      await _finish(tester);
    });

    test('o tema do app segue a largura (cache troca ao mudar)', () {
      final cache = AppThemeCache();
      final phone = cache.resolve('abyss', false, narrow: true);
      expect(phone.dialogTheme.insetPadding, abyssDialogInsetPadding(true));
      expect(identical(cache.resolve('abyss', false, narrow: true), phone), isTrue);
      final wide = cache.resolve('abyss', false, narrow: false);
      expect(wide.dialogTheme.insetPadding, abyssDialogInsetPadding(false));
    });

    testWidgets('carta (tarô): margem de 16 px, ações centralizadas lado a lado em 360 px', (tester) async {
      await _pump(tester, _tarotOpener(), size: const Size(360, 800));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final card = tester.getRect(find.byKey(const ValueKey('tarot-card')));
      expect(card.left, closeTo(16, .5));
      final cancel = _button(tester, 'Cancelar');
      final save = _button(tester, 'Salvar');
      expect(cancel.width, greaterThanOrEqualTo(112));
      expect(cancel.height, greaterThanOrEqualTo(44));
      expect(cancel.center.dy, closeTo(save.center.dy, .5));
      expect(save.left - cancel.right, closeTo(12, .5));
      expect((cancel.left + save.right) / 2, closeTo(card.center.dx, .5));
      await _finish(tester);
    });

    testWidgets('"Fechar" da carta: mínima de 112 (antes 130), centralizado', (tester) async {
      await _pump(tester, Scaffold(body: Builder(builder: (context) => TextButton(
        onPressed: () => showDialog<void>(context: context, builder: (_) => const TarotDialog(card: TarotCard(seal: TarotSeal.tier(1), title: 'Carta'))),
        child: const Text('abrir'),
      ))), size: const Size(360, 800));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final close = tester.getRect(find.byKey(const ValueKey('tarot-close')));
      final card = tester.getRect(find.byKey(const ValueKey('tarot-card')));
      expect(close.width, greaterThanOrEqualTo(112));
      expect(close.width, lessThan(130));
      expect(close.height, greaterThanOrEqualTo(44));
      expect(close.center.dx, closeTo(card.center.dx, .5));
      await _finish(tester);
    });
  });

  group('2a) ícones decodificados no tamanho exibido', () {
    test('tamanho de decodificação = exibido × densidade (até 256)', () {
      expect(abyssIconCacheSize(32, 1), 32);
      expect(abyssIconCacheSize(32, 2), 64);
      expect(abyssIconCacheSize(29.7, 3), 90);
      expect(abyssIconCacheSize(200, 3), kAbyssIconSourceSize);
    });

    testWidgets('atributo e recurso: ResizeImage com a largura do tamanho exibido × dpr', (tester) async {
      await _pump(tester, const Scaffold(body: Column(children: [
        AttributeArtIcon('Força', size: 32),
        ThemedResourceIcon('abyss', 'Vida', fallbackIcon: Icons.favorite),
      ])), dpr: 2);
      final attribute = tester.widget<Image>(find.byKey(const ValueKey('attribute-art-Força')));
      expect(attribute.image, isA<ResizeImage>());
      expect((attribute.image as ResizeImage).width, 64);
      expect(_assetOf(attribute.image).assetName, abyssAttributeArt('Força'));
      final resource = tester.widgetList<Image>(find.byType(Image)).firstWhere((i) => _assetOf(i.image).assetName == abyssResourceArt('Vida'));
      expect((resource.image as ResizeImage).width, 80, reason: '40 px × 2');
      await _finish(tester);
    });
  });

  group('2b) pré-carregamento depois do primeiro frame', () {
    late List<ImageProvider> calls;
    late AppImagePrecacher original;
    setUp(() {
      calls = [];
      original = appPrecacheImage;
      appPrecacheImage = (provider, context) async => calls.add(provider);
    });
    tearDown(() => appPrecacheImage = original);

    List<String> names() => [for (final p in calls) _assetOf(p).assetName];

    testWidgets('abas + personagem do tema atual depois do 1º frame; o do tema novo ao trocar', (tester) async {
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      var builtBeforePrecache = false;
      await tester.pumpWidget(MaterialApp(home: AppImagePrecache(themeId: 'arcane', child: Builder(builder: (context) {
        builtBeforePrecache = calls.isEmpty;
        return const SizedBox();
      }))));
      expect(builtBeforePrecache, isTrue, reason: 'nada antes do primeiro frame');
      final tabs = abyssTabArtFiles.keys.map(abyssTabArt).whereType<String>().toSet();
      expect(names(), containsAll(tabs));
      for (final pose in kCharacterPoses) {
        expect(names(), contains(characterSpritePath(themeId: 'arcane', pose: pose)));
      }
      // Mesma chave do card: arte pintada com a altura da área × dpr.
      final sprite = calls.whereType<ResizeImage>().firstWhere((p) => _assetOf(p).assetName == characterSpritePath(themeId: 'arcane', pose: 'normal'));
      expect(sprite.height, characterSpriteCacheHeight(CharacterArtStyle.painted, 2));
      final tab = calls.whereType<ResizeImage>().firstWhere((p) => _assetOf(p).assetName == tabs.first);
      expect(tab.width, abyssIconCacheSize(kPrecacheTabIconSize * abyssTabArtScale, 2));

      calls.clear();
      await tester.pumpWidget(MaterialApp(home: AppImagePrecache(themeId: 'vampire', child: const SizedBox())));
      expect(names(), [for (final pose in kCharacterPoses) characterSpritePath(themeId: 'vampire', pose: pose)]);
      calls.clear();
      await tester.pumpWidget(MaterialApp(home: AppImagePrecache(themeId: 'vampire', child: const SizedBox(key: ValueKey('x')))));
      expect(calls, isEmpty, reason: 'mesmo tema: nada de novo');
    });

    testWidgets('a ficha aberta pré-carrega os ícones dos recursos e atributos', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), setup: (s) {
        s.systems.insert(0, _system());
        s.characters.add(_character());
      });
      for (final name in ['Vida', 'Mana']) {
        expect(names(), contains(abyssResourceArt(name)));
      }
      for (final name in ['Força', 'Destreza']) {
        expect(names(), contains(abyssAttributeArt(name)));
      }
      await _finish(tester);
    });
  });

  group('2c) select nas telas', () {
    // Reconstruções por aviso do AppState que não muda os dados (ex.: status
    // da sincronização) e por gravação.
    Future<(double, double)> measure(WidgetTester tester, Widget screen) async {
      await _pump(tester, screen, setup: (s) {
        s.systems.insert(0, _system());
        s.characters.add(_character());
        s.campaigns.add(Campaign(id: 'c1', name: 'Mesa', characterIds: ['p1']));
      });
      var count = 0;
      w.debugOnRebuildDirtyWidget = (_, __) => count++;
      for (var i = 0; i < 10; i++) {
        _state.notifyListeners();
        await tester.pump();
      }
      final other = count / 10;
      count = 0;
      for (var i = 0; i < 10; i++) {
        _state.dataRevision++;
        _state.notifyListeners();
        await tester.pump();
      }
      w.debugOnRebuildDirtyWidget = null;
      final data = count / 10;
      await _finish(tester);
      return (other, data);
    }

    for (final (name, screen) in [
      ('Sistemas', const SystemsScreen()),
      ('Fichas', const HomeScreen()),
      ('Configurações', const SettingsScreen()),
      ('Sincronização', const SyncScreen()),
      ('Mestre', const MasterScreen()),
      ('Campanha', const CampaignDetailScreen(campaignId: 'c1')),
      ('Sessão', const SessionToolsScreen(campaignId: 'c1')),
    ]) {
      testWidgets('$name: outro aviso não reconstrói a tela; gravação reconstrói', (tester) async {
        final (other, data) = await measure(tester, screen);
        expect(other, lessThanOrEqualTo(1), reason: 'antes: a tela inteira (centenas de widgets)');
        expect(data, greaterThan(20));
      });
    }

    testWidgets('Sincronização: o status novo aparece', (tester) async {
      await _pump(tester, const SyncScreen());
      _state.characters.add(_character());
      _state.syncStatus = 'Status de teste';
      _state.dataRevision++;
      _state.notifyListeners();
      await tester.pump();
      expect(find.textContaining('1 fichas'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('Configurações: a preferência muda na tela', (tester) async {
      await _pump(tester, const SettingsScreen());
      final before = tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Fundo OLED')).value;
      await _state.setOledBackground(!before);
      await tester.pump();
      expect(tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Fundo OLED')).value, !before);
      await _finish(tester);
    });
  });

  group('2d) listas sob demanda', () {
    test('LazyListView: cabeçalho, itens (com espaços) e fim na ordem', () {
      final list = LazyListView(children: [
        const SizedBox(key: ValueKey('h')),
        LazyItems(const <int>[], (_, i) => const SizedBox()),
        LazyItems([1, 2, 3], (_, i) => SizedBox(key: ValueKey('i$i')), spaced: true),
        const SizedBox(key: ValueKey('f')),
      ]);
      expect(list.childCount, 1 + 0 + 5 + 1);
    });

    testWidgets('Sistemas com 80 sistemas: só os visíveis são montados', (tester) async {
      var built = 0;
      await _pump(tester, const SystemsScreen(), setup: (s) {
        for (var i = 0; i < 80; i++) {
          s.systems.add(RpgSystem(id: 'x$i', name: 'Sistema extra $i', attributes: ['A'], resources: ['Vida']));
        }
      });
      built = find.textContaining('Sistema extra ', skipOffstage: false).evaluate().length;
      expect(built, lessThan(30), reason: 'lista sob demanda');
      await tester.scrollUntilVisible(find.text('Sistema extra 79'), 600, scrollable: find.byType(Scrollable).first);
      expect(find.text('Sistema extra 79'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('NPCs do Mestre com 60 fichas: só os visíveis são montados', (tester) async {
      await _pump(tester, const MasterScreen(), setup: (s) {
        s.systems.insert(0, _system());
        s.campaigns.add(Campaign(id: 'c1', name: 'Mesa', npcSheets: [
          for (var i = 0; i < 60; i++) {'id': 'n$i', 'kind': 'NPC', 'name': 'Goblin $i', 'sheet': _character().toJson()..['id'] = 'n$i'..['name'] = 'Goblin $i'},
        ]));
      });
      await tester.tap(find.text('NPCs').first);
      await _settle(tester);
      expect(find.textContaining('Goblin ', skipOffstage: false).evaluate().length, lessThan(30));
      await _finish(tester);
    });
  });
}
