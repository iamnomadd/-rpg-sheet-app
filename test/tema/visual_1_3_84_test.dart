// 1.3.84 — padrão visual novo: "Recursos" da aba Status, telas do Mestre,
// Sistemas e Configurações (ícones ilustrados) e o editor de sistemas sem o
// card "Dados".
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_art_icon.dart';
import 'package:rpg_sheet_app/app/abyss_attribute_art.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/condition_presets.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/campaigns/campaigns_screen.dart';
import 'package:rpg_sheet_app/screens/campaigns/npc_sheet_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/settings/settings_screen.dart';
import 'package:rpg_sheet_app/screens/systems/system_editor_screen.dart';
import 'package:rpg_sheet_app/screens/systems/systems_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rpg_sheet_app/widgets/danger_button.dart';
import 'package:rpg_sheet_app/widgets/wide_button.dart';

// 2.9.0: os ícones são decodificados no tamanho exibido (ResizeImage sobre o
// AssetImage).
AssetImage _assetImage(ImageProvider p) => (p is ResizeImage ? p.imageProvider : p) as AssetImage;

const _cfgFiles = [
  'cfg_system', 'cfg_theme', 'cfg_text', 'cfg_density', 'cfg_motion', 'cfg_account',
  'cfg_sync', 'cfg_storage', 'cfg_import_export', 'cfg_share_friend', 'cfg_install', 'cfg_delete_data',
];

Finder _art(String path) => find.byKey(ValueKey('abyss-art-$path'));

/// Confere a arte: o caminho, sem tint, contain e qualidade média.
void _expectArt(WidgetTester tester, Finder finder, String path, {double? size}) {
  expect(finder, findsOneWidget, reason: path);
  final image = tester.widget<Image>(finder);
  expect(_assetImage(image.image).assetName, path);
  expect(image.color, isNull);
  expect(image.fit, BoxFit.contain);
  expect(image.filterQuality, FilterQuality.medium);
  if (size != null) expect(tester.getSize(finder), Size(size, size), reason: path);
}

Future<void> _settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Junta os estouros de layout ("overflowed") do teste. Chame [restore]
/// antes dos expect finais.
late void Function() restore;

List<String> _collectOverflows() {
  final overflows = <String>[];
  final previous = FlutterError.onError;
  restore = () => FlutterError.onError = previous;
  FlutterError.onError = (details) {
    final text = details.toString();
    if (text.contains('overflowed')) {
      overflows.add(text);
    } else {
      previous?.call(details);
    }
  };
  addTearDown(() => FlutterError.onError = previous);
  return overflows;
}

void _view(WidgetTester tester, {double width = 800, double height = 3000, double textScale = 1.0}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  test('os 12 assets cfg_* existem e a pasta está no pubspec', () {
    final onDisk = Directory('assets/icons/settings').listSync().map((f) => f.uri.pathSegments.last).toSet();
    expect(onDisk, {for (final f in _cfgFiles) '$f.webp'});
    for (final f in _cfgFiles) {
      expect(File(abyssSettingsArt(f)).existsSync(), isTrue, reason: f);
    }
    expect(File('pubspec.yaml').readAsStringSync(), contains('    - assets/icons/settings/\n'));
  });

  test('as artes reaproveitadas existem', () {
    for (final path in [
      'assets/icons/sections/section_status.webp',
      'assets/icons/sections/section_skills.webp',
      'assets/icons/sections/section_sections.webp',
      'assets/icons/sections/section_tree.webp',
      'assets/icons/sections/section_scene.webp',
      'assets/icons/sections/section_actions.webp',
      'assets/icons/resources/res_life.webp',
      'assets/icons/skills/skill_war.webp',
      'assets/icons/skills/skill_nobility.webp',
      'assets/icons/skills/skill_investigation.webp',
      'assets/icons/skills/skill_generic.webp',
      'assets/icons/skills/skill_initiative.webp',
      'assets/icons/action/item_map.webp',
    ]) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  group('AbyssArtIcon e AbyssTabTitle compacto', () {
    testWidgets('AbyssArtIcon: sem tint, contain, média; arquivo ausente vira caixa vazia do mesmo tamanho', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: [
        AbyssArtIcon(abyssSettingsArt('cfg_sync')),
        const AbyssArtIcon('assets/icons/settings/nao_existe.webp', size: 28),
      ]))));
      await tester.pump();
      _expectArt(tester, _art(abyssSettingsArt('cfg_sync')), abyssSettingsArt('cfg_sync'), size: 32);
      final missing = _art('assets/icons/settings/nao_existe.webp');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      expect(tester.getSize(missing), const Size(28, 28));
      expect(tester.takeException(), isNull);
    });

    testWidgets('compacto: Cinzel 700 no tamanho e na cor do titleMedium, filete fino da paleta', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: buildAppTheme('abyss', false), home: const Scaffold(body: AbyssTabTitle('Conta', compact: true))));
      final text = tester.widget<Text>(find.text('Conta'));
      final resolved = Theme.of(tester.element(find.text('Conta'))).textTheme.titleMedium!;
      expect(text.style!.fontFamily, abyssTitleFontFamily);
      expect(text.style!.fontWeight, FontWeight.w700);
      expect(text.style!.fontSize, resolved.fontSize);
      expect(text.style!.color, resolved.color);
      final ornament = find.byKey(const ValueKey('abyss-tab-title-ornament'));
      expect(tester.getSize(ornament).height, 7);
      final painter = tester.widget<CustomPaint>(find.descendant(of: ornament, matching: find.byType(CustomPaint))).painter! as AbyssTitleOrnamentPainter;
      expect(painter.compact, isTrue);
      expect(painter.color, abyssPaletteFor('abyss').gold);
    });

    testWidgets('normal continua igual (titleLarge, filete de 9 px)', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: buildAppTheme('abyss', false), home: const Scaffold(body: AbyssTabTitle('Atributos'))));
      final resolved = Theme.of(tester.element(find.text('Atributos'))).textTheme.titleLarge!;
      expect(tester.widget<Text>(find.text('Atributos')).style!.fontSize, resolved.fontSize);
      expect(tester.getSize(find.byKey(const ValueKey('abyss-tab-title-ornament'))).height, 9);
    });
  });

  group('A: "Recursos" da aba Status', () {
    testWidgets('usa o AbyssTabTitle, sem o Icon de antes na linha', (tester) async {
      _view(tester);
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      final state = AppState();
      await state.load();
      state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'dnd5e'));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
      ));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.text('Status').first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Status').first);
      await _settle(tester);
      final title = find.widgetWithText(AbyssTabTitle, 'Recursos');
      expect(title, findsOneWidget);
      expect(tester.widget<AbyssTabTitle>(title).compact, isFalse, reason: 'o mesmo do "Atributos"');
      expect(find.widgetWithText(AbyssTabTitle, 'Atributos'), findsOneWidget);
      // O título não fica mais numa Row com o ícone do tema.
      final parents = <Widget>[];
      tester.element(title).visitAncestorElements((e) {
        parents.add(e.widget);
        return parents.length < 3;
      });
      expect(parents.whereType<Row>(), isEmpty);
      await _finish(tester);
    });
  });

  group('B: Mestre', () {
    Future<AppState> pumpNpc(WidgetTester tester, {double width = 800, double textScale = 1.0}) async {
      _view(tester, width: width, textScale: textScale);
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      final state = AppState();
      await state.load();
      final sheet = Character(
        id: 'n1',
        name: 'Orc',
        systemId: 'tormenta20',
        attributes: {'Força': 3, 'Destreza': 1},
        resourceValues: {'PV': 10, 'PM': 4},
        resourceMaxValues: {'PV': 12, 'PM': 6},
        conditions: ['Envenenado'],
        abilities: ['Golpe'],
        inventory: ['Machado'],
      );
      state.campaigns.add(Campaign(id: 'c1', name: 'Mesa', npcSheets: [
        {'id': 'n1', 'name': 'Orc', 'kind': 'Monstro', 'sheet': sheet.toJson()},
      ]));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const NpcSheetScreen(campaignId: 'c1', npcId: 'n1')),
      ));
      await _settle(tester);
      return state;
    }

    testWidgets('ficha do NPC: AttributeArtIcon, arte de recurso, arte de condição e títulos compactos', (tester) async {
      await pumpNpc(tester);
      for (final name in ['Força', 'Destreza']) {
        final chip = find.ancestor(of: find.text('$name: ${name == 'Força' ? 3 : 1}'), matching: find.byType(ActionChip));
        expect(find.descendant(of: chip, matching: find.byType(AttributeArtIcon)), findsOneWidget, reason: name);
      }
      // Recursos: PM tem arte; o card de Vida também.
      final pm = find.byKey(const ValueKey('npc-resource-art-PM'));
      expect(pm, findsOneWidget);
      final vida = find.byKey(const ValueKey('npc-resource-art-Vida'));
      expect(vida, findsOneWidget);
      final vidaArt = find.descendant(of: vida, matching: find.byType(Image));
      expect(_assetImage(tester.widget<Image>(vidaArt).image).assetName, 'assets/icons/resources/res_life.webp');
      expect(tester.widget<Image>(vidaArt).color, isNull);
      // Condição com arte.
      expect(conditionArtFor('Envenenado'), isNotNull);
      expect(find.byType(ConditionIcon), findsWidgets);
      // Títulos dos cards: AbyssTabTitle compacto; sem os Icons de antes.
      for (final title in ['Sessão', 'Condições', 'Atributos', 'Ações rápidas', 'Habilidades', 'Inventário']) {
        final t = find.widgetWithText(AbyssTabTitle, title);
        expect(t, findsOneWidget, reason: title);
        expect(tester.widget<AbyssTabTitle>(t).compact, isTrue, reason: title);
      }
      for (final old in [Icons.hexagon_outlined, Icons.health_and_safety_outlined, Icons.flash_on_outlined]) {
        expect(find.byIcon(old), findsNothing, reason: '$old');
      }
      _expectArt(tester, _art('assets/icons/sections/section_status.webp'), 'assets/icons/sections/section_status.webp', size: 28);
      // 1.3.85: "Condições" ganhou a arte master_conditions.
      final condRow = find.ancestor(of: find.widgetWithText(AbyssTabTitle, 'Condições'), matching: find.byType(Row)).first;
      expect(find.descendant(of: condRow, matching: _art(abyssMasterArt('master_conditions'))), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('ficha do NPC: títulos das abas usam o AbyssTabTitle', (tester) async {
      await pumpNpc(tester);
      final expected = {'Status': 'Condições ativas', 'Ações': 'Ataques', 'Habilidades': 'Habilidades', 'Inventário': 'Inventário', 'Notas': 'Notas privadas do Mestre'};
      for (final entry in expected.entries) {
        await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text(entry.key)));
        await _settle(tester);
        expect(find.widgetWithText(AbyssTabTitle, entry.value), findsWidgets, reason: entry.key);
      }
      expect(find.widgetWithText(AbyssTabTitle, 'Poderes / Magias'), findsNothing, reason: 'saiu da aba Ações ao trocar');
      await _finish(tester);
    });

    for (final scale in [1.15, 2.0]) {
      testWidgets('ficha do NPC com texto $scale em 320 px: sem estouro', (tester) async {
        final overflows = _collectOverflows();
        await pumpNpc(tester, width: 320, textScale: scale);
        expect(find.byType(AbyssTabTitle), findsWidgets);
        await _finish(tester);
        restore();
        expect(overflows.where((o) => o.contains('npc_sheet_screen.dart') || o.contains('AbyssTabTitle')), isEmpty);
      });
    }

    Future<AppState> pumpCampaignScreen(WidgetTester tester, Widget Function() screen, {double width = 800, double textScale = 1.0}) async {
      _view(tester, width: width, textScale: textScale);
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      final state = AppState();
      await state.load();
      state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'dnd5e', resourceValues: {'Vida': 5}, resourceMaxValues: {'Vida': 8}));
      state.campaigns.add(Campaign(
        id: 'c1',
        name: 'Mesa',
        characterIds: ['p1'],
        locations: ['Taverna'],
        conditions: ['Ana: Envenenado'],
        initiative: [
          {'name': 'Ana', 'value': 12},
        ],
      ));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: screen()),
      ));
      await _settle(tester);
      return state;
    }

    testWidgets('sessão: Iniciativa com skill_initiative, Recursos rápidos com res_life, condições sem ícone; títulos compactos', (tester) async {
      await pumpCampaignScreen(tester, () => const SessionToolsScreen(campaignId: 'c1'));
      for (final title in ['Iniciativa', 'Condições gerais', 'Recursos rápidos']) {
        expect(find.widgetWithText(AbyssTabTitle, title), findsOneWidget, reason: title);
      }
      final initRow = find.ancestor(of: find.widgetWithText(AbyssTabTitle, 'Iniciativa'), matching: find.byType(Row)).first;
      // 1.3.87: o botão "Rolar iniciativa" da mesma linha também usa skill_initiative;
      // a do título é a primeira (28 px) e a outra fica dentro do botão.
      final initArts = find.descendant(of: initRow, matching: _art('assets/icons/skills/skill_initiative.webp'));
      expect(initArts, findsNWidgets(2));
      _expectArt(tester, initArts.first, 'assets/icons/skills/skill_initiative.webp', size: 28);
      expect(find.descendant(of: find.widgetWithText(FilledButton, 'Rolar iniciativa'), matching: _art('assets/icons/skills/skill_initiative.webp')), findsOneWidget);
      final resRow = find.ancestor(of: find.widgetWithText(AbyssTabTitle, 'Recursos rápidos'), matching: find.byType(Row)).first;
      _expectArt(tester, find.descendant(of: resRow, matching: _art('assets/icons/resources/res_life.webp')), 'assets/icons/resources/res_life.webp', size: 28);
      // 1.3.85: "Condições gerais" ganhou a arte master_conditions.
      final condRow = find.ancestor(of: find.widgetWithText(AbyssTabTitle, 'Condições gerais'), matching: find.byType(Row)).first;
      expect(find.descendant(of: condRow, matching: _art(abyssMasterArt('master_conditions'))), findsOneWidget);
      for (final old in [Icons.format_list_numbered, Icons.healing]) {
        expect(find.byIcon(old), findsNothing, reason: '$old');
      }
      await _finish(tester);
    });

    testWidgets('ferramentas do Mestre: Cena atual com section_scene, Locais com item_map, títulos compactos', (tester) async {
      await pumpCampaignScreen(tester, () => const MasterToolsScreen(campaignId: 'c1'));
      _expectArt(tester, _art('assets/icons/sections/section_scene.webp'), 'assets/icons/sections/section_scene.webp', size: 32);
      // 1.3.87: "Objetivos do mestre" também usa item_map; aqui, a de "Locais".
      final locais = find.ancestor(of: find.textContaining('Locais ('), matching: find.byType(ExpansionTile)).first;
      _expectArt(tester, find.descendant(of: locais, matching: _art('assets/icons/action/item_map.webp')), 'assets/icons/action/item_map.webp', size: 32);
      for (final title in ['Objetivos do mestre', 'Registro da sessão']) {
        expect(find.widgetWithText(AbyssTabTitle, title), findsOneWidget, reason: title);
      }
      expect(find.byIcon(Icons.movie_filter_outlined), findsNothing);
      // O cadeado (estado) continua Material.
      expect(find.byIcon(Icons.lock_outline), findsWidgets);
      await _finish(tester);
    });

    for (final scale in [1.15, 2.0]) {
      testWidgets('sessão e ferramentas com texto $scale em 320 px: sem estouro', (tester) async {
        final overflows = _collectOverflows();
        await pumpCampaignScreen(tester, () => const SessionToolsScreen(campaignId: 'c1'), width: 320, textScale: scale);
        await _finish(tester);
        await pumpCampaignScreen(tester, () => const MasterToolsScreen(campaignId: 'c1'), width: 320, textScale: scale);
        await _finish(tester);
        restore();
        expect(overflows.where((o) => o.contains('session_tools_screen.dart') || o.contains('master_tools_screen.dart') || o.contains('AbyssTabTitle')), isEmpty);
      });
    }
  });

  group('C: Sistemas', () {
    late AppState state;

    setUp(() async {
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      state = AppState();
      await state.load();
    });

    testWidgets('lista: cada sistema mostra cfg_system; os botões de ação continuam Material', (tester) async {
      _view(tester, height: 6000);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SystemsScreen()),
      ));
      await _settle(tester);
      expect(state.systems, isNotEmpty);
      for (final system in state.systems) {
        final tile = find.byKey(ValueKey('system-art-${system.id}'));
        expect(tile, findsOneWidget, reason: system.id);
        _expectArt(tester, find.descendant(of: tile, matching: find.byType(Image)), abyssSettingsArt('cfg_system'), size: 32);
      }
      expect(find.descendant(of: find.byType(CircleAvatar), matching: find.byIcon(Icons.auto_awesome)), findsNothing);
      expect(find.byIcon(Icons.add), findsWidgets, reason: '"Criar sistema" continua Material');
      expect(find.byType(PopupMenuButton<String>), findsNWidgets(state.systems.length));
      await _finish(tester);
    });

    Future<void> openEditor(WidgetTester tester, RpgSystem system, {double width = 1200, double textScale = 1.0}) async {
      _view(tester, width: width, height: 5000, textScale: textScale);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: buildAppTheme('abyss', false),
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SystemEditorScreen(system: system))),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
    }

    testWidgets('editor: cada seção com a arte certa (28 px) e o título compacto', (tester) async {
      final system = RpgSystem(id: 'custom', name: 'Meu', attributes: ['Força'], skills: ['Luta'], resources: ['Vida'], sections: ['Notas']);
      await state.addSystem(system);
      await openEditor(tester, system);
      const expected = {
        'Atributos': 'assets/icons/sections/section_status.webp',
        'Perícias': 'assets/icons/sections/section_skills.webp',
        'Recursos': 'assets/icons/resources/res_life.webp',
        'Seções da ficha': 'assets/icons/sections/section_sections.webp',
        'Árvore de Habilidades': 'assets/icons/sections/section_tree.webp',
        'Estrutura do sistema': 'assets/icons/sections/section_scene.webp',
      };
      for (final entry in expected.entries) {
        final title = find.widgetWithText(AbyssTabTitle, entry.key);
        expect(title, findsOneWidget, reason: entry.key);
        expect(tester.widget<AbyssTabTitle>(title).compact, isTrue, reason: entry.key);
        _expectArt(tester, _art(entry.value), entry.value, size: 28);
      }
      for (final old in [Icons.bar_chart, Icons.psychology, Icons.favorite, Icons.view_agenda, Icons.account_tree_outlined]) {
        expect(find.byIcon(old), findsNothing, reason: '$old');
      }
      // Ações continuam Material.
      for (final action in [Icons.edit_outlined, Icons.drag_indicator, Icons.add]) {
        expect(find.byIcon(action), findsWidgets, reason: '$action');
      }
      // 2.6.0: a lixeira é a TrashIcon desenhada no app.
      expect(find.byType(TrashIcon), findsWidgets);
      await _finish(tester);
    });

    testWidgets('D: o editor não tem mais o card "Dados"', (tester) async {
      final system = RpgSystem(id: 'custom', name: 'Meu', dice: [6, 20]);
      await state.addSystem(system);
      await openEditor(tester, system);
      expect(find.text('Defina quais dados aparecem para este sistema na tela de rolagem.'), findsNothing);
      expect(find.text('Dados padrão'), findsNothing);
      expect(find.text('Limpar'), findsNothing);
      expect(find.byTooltip('Adicionar dado'), findsNothing);
      expect(find.byIcon(Icons.casino), findsNothing);
      expect(find.text('d6'), findsNothing);
      expect(find.text('d20'), findsNothing);
      expect(find.byType(InputChip), findsNothing);
      final source = File('lib/screens/systems/system_editor_screen.dart').readAsStringSync();
      expect(source, isNot(contains('_DiceEditorSection')));
      await _finish(tester);
    });

    testWidgets('D: editar e salvar pelo editor mantém os dados do sistema', (tester) async {
      final system = RpgSystem(id: 'custom', name: 'Meu', attributes: ['Força'], dice: [6, 20, 100]);
      await state.addSystem(system);
      await openEditor(tester, system);
      await tester.enterText(find.widgetWithText(TextField, 'Nome do sistema'), 'Meu sistema novo');
      await tester.ensureVisible(find.text('Salvar sistema'));
      await tester.pump();
      await tester.tap(find.text('Salvar sistema'));
      await _settle(tester);
      final saved = state.systems.firstWhere((s) => s.id == 'custom');
      expect(saved.name, 'Meu sistema novo');
      expect(saved.dice, [6, 20, 100]);
      expect(saved.toJson()['dice'], [6, 20, 100]);
      await _finish(tester);
    });

    test('D: JSON antigo com dice é lido, gravado e copiado igual', () {
      final old = {'id': 'x', 'name': 'Antigo', 'dice': [4, 12, 30]};
      final system = RpgSystem.fromJson(old);
      expect(system.dice, [4, 12, 30]);
      expect(system.toJson()['dice'], [4, 12, 30]);
      final again = RpgSystem.fromJson(jsonDecode(jsonEncode(system.toJson())) as Map<String, dynamic>);
      expect(again.dice, [4, 12, 30]);
    });

    for (final scale in [1.15, 2.0]) {
      testWidgets('editor com texto $scale em 320 px: sem estouro', (tester) async {
        final overflows = _collectOverflows();
        final system = RpgSystem(id: 'custom', name: 'Meu', attributes: ['Força'], skills: ['Luta'], resources: ['Vida'], sections: ['Notas']);
        await state.addSystem(system);
        await openEditor(tester, system, width: 320, textScale: scale);
        expect(find.byType(AbyssTabTitle), findsWidgets);
        await _finish(tester);
        restore();
        expect(overflows.where((o) => o.contains('system_editor_screen.dart') || o.contains('AbyssTabTitle')), isEmpty);
      });
    }
  });

  group('C: Configurações', () {
    Future<void> pumpSettings(WidgetTester tester, {double width = 600, double textScale = 1.0}) async {
      _view(tester, width: width, height: 4000, textScale: textScale);
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: AppState(),
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SettingsScreen()),
      ));
      await _settle(tester, 4);
    }

    testWidgets('cada item mostra a arte da tabela; grupos com título compacto', (tester) async {
      await pumpSettings(tester);
      final expected = {
        'Conta e acesso': abyssSettingsArt('cfg_account'),
        'Aparência e temas': abyssSettingsArt('cfg_theme'),
        'Texto maior': abyssSettingsArt('cfg_text'),
        'Modo compacto': abyssSettingsArt('cfg_density'),
        'Reduzir animações': abyssSettingsArt('cfg_motion'),
        'Ativar ferramentas de Mestre': 'assets/icons/skills/skill_war.webp',
        'Resumo dos dados locais': abyssSettingsArt('cfg_storage'),
        'Verificação de integridade': 'assets/icons/skills/skill_investigation.webp',
        // 1.3.95: "Limpar histórico de dados" saiu (o histórico de dados saiu do app).
        'Compartilhar com um amigo': abyssSettingsArt('cfg_share_friend'),
      };
      for (final entry in expected.entries) {
        final tile = find.ancestor(of: find.text(entry.key).last, matching: find.byWidgetPredicate((w) => w is ListTile || w is SwitchListTile)).first;
        _expectArt(tester, find.descendant(of: tile, matching: _art(entry.value)), entry.value, size: 32);
      }
      // 2.6.0: ação perigosa = botão largo de alerta com a arte de apagar dados.
      final delete = find.byKey(const ValueKey('settings-clear-data'));
      expect(tester.widget<WideButton>(delete).kind, WideButtonKind.danger);
      expect(find.descendant(of: delete, matching: _art(abyssSettingsArt('cfg_delete_data'))), findsOneWidget);
      // 1.3.90: o grupo do compartilhar (sem admin) passou a se chamar "Compartilhar".
      for (final group in ['Conta', 'Aparência', 'Mestre', 'Manutenção', 'Compartilhar']) {
        final title = find.widgetWithText(AbyssTabTitle, group);
        expect(title, findsOneWidget, reason: group);
        expect(tester.widget<AbyssTabTitle>(title).compact, isTrue, reason: group);
      }
      for (final old in [Icons.account_circle_outlined, Icons.palette_outlined, Icons.text_fields, Icons.density_small, Icons.motion_photos_off_outlined, Icons.workspace_premium_outlined, Icons.storage_outlined, Icons.history_toggle_off, Icons.delete_forever, Icons.share_outlined]) {
        expect(find.byIcon(old), findsNothing, reason: '$old');
      }
      // Chevrons e switches continuam Material.
      expect(find.byIcon(Icons.chevron_right), findsWidgets);
      // 2.8.0: + "Fundo OLED" (5 switches).
      expect(find.byType(Switch), findsNWidgets(5));
      await _finish(tester);
    });

    for (final scale in [1.15, 2.0]) {
      testWidgets('Configurações com texto $scale em 320 px: sem estouro', (tester) async {
        final overflows = _collectOverflows();
        await pumpSettings(tester, width: 320, textScale: scale);
        expect(find.byType(AbyssArtIcon), findsWidgets);
        await _finish(tester);
        restore();
        expect(overflows.where((o) => o.contains('settings_screen.dart') || o.contains('share_with_friend.dart') || o.contains('AbyssTabTitle')), isEmpty);
      });
    }

    test('mesmo papel, mesma arte: sync, importar/exportar, conta e instalar app', () {
      String read(String p) => File(p).readAsStringSync();
      expect(read('lib/screens/settings/account_screen.dart'), contains("AbyssArtIcon(abyssSettingsArt('cfg_sync'))"));
      expect(read('lib/screens/settings/sync_screen.dart'), contains("AbyssArtIcon(abyssSettingsArt('cfg_import_export'))"));
      expect(read('lib/screens/settings/sync_screen.dart'), contains("AbyssArtIcon(abyssSettingsArt('cfg_sync'))"));
      expect(read('lib/screens/settings/import_export_screen.dart'), contains("AbyssArtIcon(abyssSettingsArt('cfg_system'))"));
      expect("AbyssArtIcon(abyssSettingsArt('cfg_install'))".allMatches(read('lib/widgets/install_app_prompt.dart')), hasLength(2));
      // Estados da nuvem continuam Material.
      expect(read('lib/screens/settings/sync_screen.dart'), contains('Icons.cloud_done_outlined'));
      expect(read('lib/screens/settings/account_screen.dart'), contains('Icons.cloud_done_outlined'));
    });
  });
}
