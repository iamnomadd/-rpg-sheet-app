// 1.3.86 — a arte do Mestre foi dos títulos internos para as abas de cima;
// a ficha do NPC usa nas abas as mesmas ilustrações da ficha do jogador.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_art_icon.dart';
import 'package:rpg_sheet_app/app/abyss_tab_art.dart';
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

/// Abas do Mestre: rótulo → (id da chave, arquivo).
final _masterTabs = <String, (String, String)>{
  'Resumo': ('master_campaigns', abyssMasterArt('master_campaigns')),
  'Jogadores': ('master_players', abyssMasterArt('master_players')),
  'NPCs': ('master_npcs', abyssMasterArt('master_npcs')),
  'Sessão': ('master_session', abyssMasterArt('master_session')),
  'Notas': ('section_sections', 'assets/icons/sections/section_sections.webp'),
};

/// Abas da ficha do NPC: rótulo → (papel, arquivo).
const _npcTabs = <String, (String, String)>{
  'Resumo': ('general', 'assets/icons/tabs/tab_scene.webp'),
  'Status': ('attributesResources', 'assets/icons/tabs/tab_status.webp'),
  'Ações': ('actions', 'assets/icons/tabs/tab_actions.webp'),
  'Habilidades': ('abilities', 'assets/icons/tabs/tab_abilities.webp'),
  'Inventário': ('inventory', 'assets/icons/tabs/tab_inventory.webp'),
  'Notas': ('sections', 'assets/icons/tabs/tab_sections.webp'),
};

Future<void> _settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _pump(WidgetTester tester, Widget Function() screen, {double width = 800, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'master_tools_enabled': true});
  final state = AppState();
  await state.load();
  final sheet = Character(id: 'n1', name: 'Orc', systemId: 'tormenta20');
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'dnd5e'));
  state.campaigns.add(Campaign(
    id: 'c1',
    name: 'Mesa',
    characterIds: ['p1'],
    linkedCharacters: [
      {'status': 'approved', 'shareCode': 'X', 'snapshot': {'id': 'r1', 'name': 'Remota'}},
    ],
    npcSheets: [
      {'id': 'n1', 'name': 'Orc', 'kind': 'Monstro', 'sheet': sheet.toJson()},
    ],
  ));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: screen()),
  ));
  await _settle(tester);
}

Finder _tabArt(String id) => find.byKey(ValueKey('abyss-tab-art-$id'));

double _opacity(WidgetTester tester, String id) => (tester.widget<Image>(_tabArt(id)).opacity?.value ?? 1.0);

/// Confere cada aba: arte certa (assetName), sem tint, contain, no tamanho
/// padrão da aba × escala; nenhum Icon Material na barra.
void _expectTabs(WidgetTester tester, Map<String, (String, String)> tabs, {double textScale = 1.0}) {
  final bar = find.byType(TabBar);
  for (final MapEntry(key: label, value: (id, path)) in tabs.entries) {
    final tab = find.ancestor(of: find.descendant(of: bar, matching: find.text(label)), matching: find.byType(Tab));
    final art = find.descendant(of: tab, matching: _tabArt(id));
    expect(art, findsOneWidget, reason: label);
    // 2.7.0: a chave fica na própria imagem (opacidade sem camada).
    final image = tester.widget<Image>(art);
    expect(_assetImage(image.image).assetName, path, reason: label);
    expect(image.color, isNull, reason: label);
    expect(image.fit, BoxFit.contain, reason: label);
    final expectedSize = textScale <= abyssTabArtMaxTextScale ? 24 * abyssTabArtScale : 24.0;
    expect(image.width, closeTo(expectedSize, .001), reason: label);
  }
  expect(find.descendant(of: bar, matching: find.byType(Icon)), findsNothing);
}

void main() {
  group('abas do Mestre', () {
    testWidgets('as 5 abas mostram a arte certa e nenhum Icon Material', (tester) async {
      await _pump(tester, () => const MasterScreen());
      _expectTabs(tester, _masterTabs);
      await _finish(tester);
    });

    testWidgets('opacidade: selecionada 1, as outras com abyssTabArtUnselectedOpacity; muda ao tocar e ao arrastar', (tester) async {
      await _pump(tester, () => const MasterScreen());
      void expectSelected(String selectedId) {
        for (final (id, _) in _masterTabs.values) {
          expect(_opacity(tester, id), id == selectedId ? 1.0 : abyssTabArtUnselectedOpacity, reason: '$id com $selectedId selecionada');
        }
      }

      expectSelected('master_campaigns');
      final height = tester.getSize(find.byType(TabBar)).height;
      await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('NPCs')));
      await _settle(tester);
      expectSelected('master_npcs');
      expect(tester.getSize(find.byType(TabBar)).height, height);
      // Arrastar a página para a esquerda leva à aba Sessão.
      await tester.fling(find.byType(TabBarView), const Offset(-500, 0), 1500);
      await _settle(tester, 10);
      expectSelected('master_session');
      expect(tester.getSize(find.byType(TabBar)).height, height);
      await _finish(tester);
    });

    testWidgets('"Vínculos remotos", "Jogadores locais" e "NPCs e Monstros" sem arte ao lado', (tester) async {
      await _pump(tester, () => const MasterScreen());
      await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Jogadores')));
      await _settle(tester);
      for (final title in ['Vínculos remotos', 'Jogadores locais']) {
        final t = find.widgetWithText(AbyssTabTitle, title);
        expect(t, findsOneWidget, reason: title);
        final row = find.ancestor(of: t, matching: find.byType(Row)).first;
        expect(find.descendant(of: row, matching: find.byType(AbyssArtIcon)), findsNothing, reason: title);
      }
      expect(find.byTooltip('Selecionar fichas locais'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('NPCs')));
      await _settle(tester);
      final npcs = find.widgetWithText(AbyssTabTitle, 'NPCs e Monstros');
      expect(npcs, findsOneWidget);
      final row = find.ancestor(of: npcs, matching: find.byType(Row)).last;
      expect(find.descendant(of: row, matching: find.byType(AbyssArtIcon)), findsNothing);
      await _finish(tester);
    });
  });

  group('abas da ficha do NPC', () {
    testWidgets('as 6 abas mostram a arte da ficha do jogador e nenhum Icon Material', (tester) async {
      await _pump(tester, () => const NpcSheetScreen(campaignId: 'c1', npcId: 'n1'));
      _expectTabs(tester, _npcTabs);
      for (final (role, path) in _npcTabs.values) {
        expect(abyssTabArt(role), path);
      }
      expect(_opacity(tester, 'general'), 1.0);
      expect(_opacity(tester, 'inventory'), abyssTabArtUnselectedOpacity);
      await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Inventário')));
      await _settle(tester);
      expect(_opacity(tester, 'general'), abyssTabArtUnselectedOpacity);
      expect(_opacity(tester, 'inventory'), 1.0);
      await _finish(tester);
    });
  });

  for (final scale in [1.15, 2.0]) {
    testWidgets('texto $scale em 320 px: sem estouro, tamanho da arte certo e altura da barra igual ao trocar de aba', (tester) async {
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
      for (final (screen, tabs, other) in <(Widget Function(), Map<String, (String, String)>, String)>[
        (() => const MasterScreen(), _masterTabs, 'Sessão'),
        (() => const NpcSheetScreen(campaignId: 'c1', npcId: 'n1'), _npcTabs, 'Ações'),
      ]) {
        await _pump(tester, screen, width: 320, textScale: scale);
        _expectTabs(tester, tabs, textScale: scale);
        final height = tester.getSize(find.byType(TabBar)).height;
        final label = find.descendant(of: find.byType(TabBar), matching: find.text(other));
        await tester.ensureVisible(label);
        await tester.pump();
        await tester.tap(label);
        await _settle(tester);
        expect(tester.getSize(find.byType(TabBar)).height, height);
        await _finish(tester);
      }
      FlutterError.onError = previous;
      // (Na aba Sessão já existe na main um estouro de 4 px no card de combate,
      // fora da barra de abas: não entra neste filtro.)
      expect(overflows.where((o) => o.contains('TabBar') || o.contains('Tab:') || o.contains('tabs.dart') || o.contains('abyss_tab_art.dart')), isEmpty);
    });
  }
}
