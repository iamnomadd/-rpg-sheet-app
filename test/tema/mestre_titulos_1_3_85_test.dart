// 1.3.85 — arte nos títulos do Mestre (campanhas, sessão, jogadores, NPCs e
// condições).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_art_icon.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/campaigns/campaigns_screen.dart';
import 'package:rpg_sheet_app/screens/campaigns/npc_sheet_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 2.9.0: os ícones são decodificados no tamanho exibido (ResizeImage sobre o
// AssetImage).
AssetImage _assetImage(ImageProvider p) => (p is ResizeImage ? p.imageProvider : p) as AssetImage;

const _masterFiles = ['master_campaigns', 'master_session', 'master_players', 'master_npcs', 'master_conditions'];

Future<void> _settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// A arte [file] (28 px, sem tint) na mesma Row do título [title].
void _expectTitleArt(WidgetTester tester, String title, String file) {
  final titleFinder = find.widgetWithText(AbyssTabTitle, title);
  expect(titleFinder, findsOneWidget, reason: title);
  final row = find.ancestor(of: titleFinder, matching: find.byType(Row)).first;
  final art = find.descendant(of: row, matching: find.byKey(ValueKey('abyss-art-${abyssMasterArt(file)}')));
  expect(art, findsOneWidget, reason: '$title → $file');
  final image = tester.widget<Image>(art);
  expect(_assetImage(image.image).assetName, abyssMasterArt(file));
  expect(image.color, isNull);
  expect(image.fit, BoxFit.contain);
  expect(image.filterQuality, FilterQuality.medium);
  expect(tester.getSize(art), const Size(abyssArtTitleSize, abyssArtTitleSize), reason: title);
}

Future<AppState> _pump(WidgetTester tester, Widget Function() screen, {double width = 800, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'master_tools_enabled': true});
  final state = AppState();
  await state.load();
  final sheet = Character(id: 'n1', name: 'Orc', systemId: 'tormenta20', conditions: ['Envenenado']);
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'dnd5e'));
  state.campaigns.add(Campaign(
    id: 'c1',
    name: 'Mesa',
    characterIds: ['p1'],
    npcs: ['Taverneiro'],
    conditions: ['Ana: Envenenado'],
    npcSheets: [
      {'id': 'n1', 'name': 'Orc', 'kind': 'Monstro', 'sheet': sheet.toJson()},
    ],
  ));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: screen()),
  ));
  await _settle(tester);
  return state;
}

void main() {
  test('os 5 assets do Mestre existem e a pasta está no pubspec', () {
    final onDisk = Directory('assets/icons/master').listSync().map((f) => f.uri.pathSegments.last).toSet();
    expect(onDisk, {for (final f in _masterFiles) '$f.webp'});
    for (final f in _masterFiles) {
      expect(File(abyssMasterArt(f)).existsSync(), isTrue, reason: f);
    }
    expect(File('pubspec.yaml').readAsStringSync(), contains('    - assets/icons/master/\n'));
  });

  testWidgets('detalhe da campanha: Personagens → master_players; NPCs → master_npcs', (tester) async {
    await _pump(tester, () => const CampaignDetailScreen(campaignId: 'c1'));
    _expectTitleArt(tester, 'Personagens', 'master_players');
    _expectTitleArt(tester, 'NPCs', 'master_npcs');
    await _finish(tester);
  });

  testWidgets('ficha do NPC: Sessão → master_session; Condições e Condições ativas → master_conditions', (tester) async {
    await _pump(tester, () => const NpcSheetScreen(campaignId: 'c1', npcId: 'n1'));
    _expectTitleArt(tester, 'Sessão', 'master_session');
    _expectTitleArt(tester, 'Condições', 'master_conditions');
    await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Status')));
    await _settle(tester);
    _expectTitleArt(tester, 'Condições ativas', 'master_conditions');
    await _finish(tester);
  });

  testWidgets('sessão: Condições gerais → master_conditions; card da rodada → master_session', (tester) async {
    await _pump(tester, () => const SessionToolsScreen(campaignId: 'c1'));
    _expectTitleArt(tester, 'Condições gerais', 'master_conditions');
    final roundCard = find.ancestor(of: find.text('SESSÃO'), matching: find.byType(Row)).first;
    expect(find.descendant(of: roundCard, matching: find.byKey(ValueKey('abyss-art-${abyssMasterArt('master_session')}'))), findsOneWidget);
    expect(find.byIcon(Icons.repeat), findsNothing);
    // Textos e ordem iguais.
    expect(tester.getTopLeft(find.text('Iniciativa')).dy, lessThan(tester.getTopLeft(find.text('Condições gerais')).dy));
    await _finish(tester);
  });

  // 1.3.86: no painel do Mestre a arte foi para as abas; "Jogadores locais" e
  // "NPCs e Monstros" ficaram só com o título (ver mestre_abas_1_3_86_test).
  testWidgets('painel do Mestre: Jogadores locais e NPCs e Monstros continuam com o título compacto', (tester) async {
    await _pump(tester, () => const MasterScreen());
    await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Jogadores')));
    await _settle(tester);
    expect(find.widgetWithText(AbyssTabTitle, 'Jogadores locais'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('NPCs')));
    await _settle(tester);
    expect(find.widgetWithText(AbyssTabTitle, 'NPCs e Monstros'), findsOneWidget);
    await _finish(tester);
  });

  test('código: os outros títulos com papel de Campanhas e condições usam a arte certa', () {
    final master = File('lib/screens/campaigns/master_screen.dart').readAsStringSync();
    // Folha de troca de campanha ("Campanhas").
    expect(master, contains("leading: AbyssArtIcon(abyssMasterArt('master_campaigns'),"));
    // "Condições" (folha do participante). 1.3.86: master_players só na aba.
    // 1.3.87: master_players pode aparecer em ITENS de lista; os TÍTULOS
    // "Vínculos remotos", "Jogadores locais" e "NPCs e Monstros" seguem sem arte.
    for (final title in ['Vínculos remotos', 'Jogadores locais', 'NPCs e Monstros']) {
      final at = master.indexOf("AbyssTabTitle('$title'");
      expect(at, greaterThan(0), reason: title);
      final before = master.substring((at - 160).clamp(0, at), at);
      expect(before, isNot(contains('AbyssArtIcon(')), reason: title);
    }
    expect(master, contains("AbyssArtIcon(abyssMasterArt('master_conditions'),"));
  });

  for (final scale in [1.15, 2.0]) {
    testWidgets('títulos com arte e texto $scale em 320 px: sem estouro', (tester) async {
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
      for (final screen in <Widget Function()>[
        () => const CampaignDetailScreen(campaignId: 'c1'),
        () => const NpcSheetScreen(campaignId: 'c1', npcId: 'n1'),
        () => const SessionToolsScreen(campaignId: 'c1'),
      ]) {
        await _pump(tester, screen, width: 320, textScale: scale);
        await _finish(tester);
      }
      FlutterError.onError = previous;
      expect(overflows.where((o) => o.contains('AbyssTabTitle') || o.contains('abyss_art_icon.dart')), isEmpty);
    });
  }
}
