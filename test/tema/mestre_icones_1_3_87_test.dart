// 1.3.87 — ícones de identificação das telas do Mestre trocados por arte; os
// ícones de controle continuam Material.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_art_icon.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/campaigns/campaigns_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 2.9.0: os ícones são decodificados no tamanho exibido (ResizeImage sobre o
// AssetImage).
AssetImage _assetImage(ImageProvider p) => (p is ResizeImage ? p.imageProvider : p) as AssetImage;

const _players = 'assets/icons/master/master_players.webp';
const _npcs = 'assets/icons/master/master_npcs.webp';
const _campaigns = 'assets/icons/master/master_campaigns.webp';
const _session = 'assets/icons/master/master_session.webp';
const _notes = 'assets/icons/sections/section_sections.webp';
const _scroll = 'assets/icons/action/item_scroll.webp';
const _map = 'assets/icons/action/item_map.webp';
const _book = 'assets/icons/action/item_book.webp';
const _initiative = 'assets/icons/skills/skill_initiative.webp';
const _life = 'assets/icons/resources/res_life.webp';

Future<void> _settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Future<AppState> _pump(WidgetTester tester, Widget Function() screen, {double width = 800, double textScale = 1.0, bool empty = false}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'master_tools_enabled': true});
  final state = AppState();
  await state.load();
  if (!empty) {
    state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'dnd5e', resourceValues: {'Vida': 5}, resourceMaxValues: {'Vida': 8}));
    state.campaigns.add(Campaign(
      id: 'c1',
      name: 'Mesa',
      characterIds: ['p1'],
      npcs: ['Taverneiro'],
      locations: ['Porto'],
      masterObjectives: ['Achar o mapa'],
      sessionLog: ['Rodada 1 começou'],
      notes: 'Notas da mesa',
      initiative: [
        {'id': 'p1', 'name': 'Ana', 'value': 12},
      ],
      npcSheets: [
        {'id': 'n1', 'name': 'Orc', 'kind': 'Monstro', 'sheet': Character(id: 'n1', name: 'Orc').toJson()},
      ],
    ));
  }
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: screen()),
  ));
  await _settle(tester);
  return state;
}

Finder _art(String path) => find.byKey(ValueKey('abyss-art-$path'));

/// A arte [path] (sem tint, contain) dentro do item com o texto [text].
void _expectArtIn(WidgetTester tester, String text, String path, {Type item = ListTile, double size = abyssArtListSize}) {
  final container = find.ancestor(of: find.text(text).first, matching: find.byType(item)).first;
  final art = find.descendant(of: container, matching: _art(path));
  expect(art, findsOneWidget, reason: '$text → $path');
  final image = tester.widget<Image>(art);
  expect(_assetImage(image.image).assetName, path, reason: text);
  expect(image.color, isNull, reason: text);
  expect(image.fit, BoxFit.contain, reason: text);
  expect(tester.getSize(art), Size(size, size), reason: text);
}

void main() {
  testWidgets('detalhe da campanha: Modo Jogador/Mestre, Notas e o menu de compartilhar', (tester) async {
    await _pump(tester, () => const CampaignDetailScreen(campaignId: 'c1'));
    _expectArtIn(tester, 'Modo Jogador', _players, item: SwitchListTile);
    _expectArtIn(tester, 'Notas da campanha', _notes);
    await tester.tap(find.byType(Switch));
    await _settle(tester);
    _expectArtIn(tester, 'Modo Mestre', _campaigns, item: SwitchListTile);
    // Controles continuam Material.
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsWidgets);
    // 2.5.0: lápis = Icons.edit_outlined.
    expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
    await tester.tap(find.byTooltip('Compartilhar campanha'));
    await _settle(tester);
    _expectArtIn(tester, 'Pacote para jogadores', _players);
    _expectArtIn(tester, 'Cópia completa do mestre', _campaigns);
    _expectArtIn(tester, 'Compartilhar resumo', _notes);
    for (final old in [Icons.group_outlined, Icons.workspace_premium_outlined, Icons.text_snippet_outlined, Icons.notes]) {
      expect(find.byIcon(old), findsNothing, reason: '$old');
    }
    await _finish(tester);
  });

  testWidgets('ferramentas do Mestre: Objetivos e Locais com item_map, NPCs com master_npcs, Registro com item_scroll', (tester) async {
    await _pump(tester, () => const MasterToolsScreen(campaignId: 'c1'));
    final objectives = find.ancestor(of: find.text('Objetivos do mestre'), matching: find.byType(Row)).first;
    expect(find.descendant(of: objectives, matching: _art(_map)), findsOneWidget);
    expect(find.descendant(of: find.ancestor(of: find.text('Registro da sessão'), matching: find.byType(Row)).first, matching: _art(_scroll)), findsOneWidget);
    _expectArtIn(tester, 'NPCs (2)', _npcs, item: ExpansionTile);
    _expectArtIn(tester, 'Locais (1)', _map, item: ExpansionTile);
    await tester.tap(find.text('NPCs (2)'));
    await _settle(tester);
    _expectArtIn(tester, 'Orc', _npcs);
    _expectArtIn(tester, 'Taverneiro', _npcs);
    for (final old in [Icons.flag_outlined, Icons.person_search, Icons.history_edu_outlined, Icons.place_outlined, Icons.map_outlined]) {
      expect(find.byIcon(old), findsNothing, reason: '$old');
    }
    expect(find.byIcon(Icons.add), findsWidgets);
    expect(find.byIcon(Icons.delete_sweep_outlined), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('sessão: Rolar iniciativa com skill_initiative, vida com res_life, histórico e notas com item_scroll', (tester) async {
    await _pump(tester, () => const SessionToolsScreen(campaignId: 'c1'));
    final roll = find.widgetWithText(FilledButton, 'Rolar iniciativa');
    expect(find.descendant(of: roll, matching: _art(_initiative)), findsOneWidget);
    expect(find.byIcon(Icons.casino_outlined), findsNothing);
    expect(_art(_life), findsWidgets);
    expect(find.byIcon(Icons.favorite_outline), findsNothing);
    _expectArtIn(tester, 'Notas rápidas da sessão', _scroll);
    _expectArtIn(tester, 'Histórico do combate', _scroll, item: ExpansionTile);
    expect(find.byIcon(Icons.edit_note), findsNothing);
    // Controles continuam Material.
    for (final control in [Icons.remove_circle_outline, Icons.add_circle_outline, Icons.restart_alt]) {
      expect(find.byIcon(control), findsWidgets, reason: '$control');
    }
    await _finish(tester);
  });

  testWidgets('painel do Mestre: campanha, sessão, vínculo, jogadores, NPCs e notas', (tester) async {
    await _pump(tester, () => const MasterScreen());
    expect(find.descendant(of: find.ancestor(of: find.text('Trocar campanha'), matching: find.byType(Row)).first, matching: _art(_book)), findsOneWidget);
    expect(find.byIcon(Icons.menu_book_outlined), findsNothing);
    _expectArtIn(tester, 'Sessão preparada', _session);
    // Cabeçalho do painel (Painel do Mestre) com a arte de campanha.
    expect(_art(_campaigns), findsWidgets);
    // Aba Jogadores.
    await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Jogadores')));
    await _settle(tester);
    _expectArtIn(tester, 'Vincular ficha por código', _players);
    _expectArtIn(tester, 'Ana', _players);
    expect(find.byIcon(Icons.link), findsNothing);
    expect(find.byIcon(Icons.sync), findsWidgets, reason: 'controle continua Material');
    // Aba NPCs.
    await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('NPCs')));
    await _settle(tester);
    _expectArtIn(tester, 'Orc', _npcs);
    _expectArtIn(tester, 'Taverneiro', _npcs);
    // 1.3.88: o tipo do NPC volta como um selo pequeno sobre a arte.
    expect(find.descendant(of: find.byKey(const ValueKey('npc-kind-badge-Monstro')), matching: find.byIcon(Icons.bug_report_outlined)), findsOneWidget);
    // Aba Sessão.
    await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Sessão')));
    await _settle(tester);
    expect(find.descendant(of: find.ancestor(of: find.text('Sem combate ativo'), matching: find.byType(Row)).first, matching: _art(_session)), findsOneWidget);
    _expectArtIn(tester, 'Rodada 1 começou', _scroll);
    // Aba Notas.
    await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Notas')));
    await _settle(tester);
    _expectArtIn(tester, 'Notas da campanha', _notes);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget, reason: 'cadeado continua Material');
    await _finish(tester);
  });

  testWidgets('estados vazios: Mestre sem campanha e lista de campanhas', (tester) async {
    await _pump(tester, () => const MasterScreen(), empty: true);
    expect(_art(_campaigns), findsOneWidget);
    expect(find.byIcon(Icons.workspace_premium_outlined), findsNothing);
    await _finish(tester);
    await _pump(tester, () => const CampaignsScreen(), empty: true);
    expect(_art(_campaigns), findsOneWidget);
    expect(find.byIcon(Icons.groups_2_outlined), findsNothing);
    await _finish(tester);
  });

  testWidgets('lista de campanhas: o cartão usa master_campaigns; ordenar, buscar e + continuam Material', (tester) async {
    await _pump(tester, () => const CampaignsScreen());
    final card = find.ancestor(of: find.text('Mesa'), matching: find.byType(Card)).first;
    expect(find.descendant(of: card, matching: _art(_campaigns)), findsOneWidget);
    expect(find.byIcon(Icons.sort), findsOneWidget);
    expect(find.byIcon(Icons.search), findsOneWidget);
    expect(find.byIcon(Icons.add), findsWidgets);
    await _finish(tester);
  });

  testWidgets('sem estouro em 320 px com texto 2.0 (as linhas com arte)', (tester) async {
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
      () => const MasterToolsScreen(campaignId: 'c1'),
      () => const SessionToolsScreen(campaignId: 'c1'),
      () => const CampaignsScreen(),
      () => const MasterScreen(),
    ]) {
      await _pump(tester, screen, width: 320, textScale: 2.0);
      await _finish(tester);
    }
    FlutterError.onError = previous;
    expect(overflows.where((o) => o.contains('abyss_art_icon.dart') || o.contains('AbyssArtIcon')), isEmpty);
  });
}
