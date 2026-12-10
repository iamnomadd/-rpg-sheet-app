// 1.3.88 — Mestre: combate ativo × pausado pela opacidade da arte, selo do
// tipo do NPC e estados vazios com arte grande (56 px).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/campaigns/campaigns_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _campaigns = 'assets/icons/master/master_campaigns.webp';
const _npcs = 'assets/icons/master/master_npcs.webp';

Future<void> _settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Future<AppState> _pump(WidgetTester tester, Widget Function() screen, {bool combat = false, bool empty = false, bool noNpcs = false, double width = 800, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'master_tools_enabled': true});
  final state = AppState();
  await state.load();
  if (!empty) {
    state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'dnd5e'));
    Map<String, dynamic> npc(String id, String name, String kind) => {'id': id, 'name': name, 'kind': kind, 'sheet': Character(id: id, name: name).toJson()};
    state.campaigns.add(Campaign(
      id: 'c1',
      name: 'Mesa',
      characterIds: ['p1'],
      combatActive: combat,
      initiative: [
        {'id': 'p1', 'name': 'Ana', 'value': 12},
      ],
      npcSheets: noNpcs ? [] : [npc('n1', 'Orc', 'Monstro'), npc('n2', 'Rei', 'Chefe'), npc('n3', 'Guarda', 'Aliado'), npc('n4', 'Taverneiro', 'NPC')],
    ));
  }
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: screen()),
  ));
  await _settle(tester);
  return state;
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text(label)));
  await _settle(tester);
}

void main() {
  group('combate ativo × pausado', () {
    for (final combat in [false, true]) {
      testWidgets(combat ? 'ativo: opacidade 1 no Resumo e na aba Sessão' : 'pausado: opacidade .5 no Resumo e na aba Sessão', (tester) async {
        await _pump(tester, () => const MasterScreen(), combat: combat);
        final key = ValueKey('session-art-${combat ? 'ativo' : 'pausado'}');
        final other = ValueKey('session-art-${combat ? 'pausado' : 'ativo'}');
        // Resumo: o cartão "Sessão em andamento / preparada".
        final summary = find.ancestor(of: find.text(combat ? 'Sessão em andamento' : 'Sessão preparada'), matching: find.byType(ListTile)).first;
        final art = find.descendant(of: summary, matching: find.byKey(key));
        expect(art, findsOneWidget);
        expect((tester.widget<Image>(find.descendant(of: art, matching: find.byType(Image))).opacity?.value ?? 1.0), combat ? 1.0 : .5);
        expect(find.byKey(other), findsNothing);
        // Aba Sessão: a linha "Combate ativo / Sem combate ativo" (o texto fica).
        await _tab(tester, 'Sessão');
        final row = find.ancestor(of: find.text(combat ? 'Combate ativo' : 'Sem combate ativo').last, matching: find.byType(Row)).first;
        final sessionArt = find.descendant(of: row, matching: find.byKey(key));
        expect(sessionArt, findsOneWidget);
        expect((tester.widget<Image>(find.descendant(of: sessionArt, matching: find.byType(Image))).opacity?.value ?? 1.0), combat ? 1.0 : .5);
        await _finish(tester);
      });
    }
  });

  group('selo do tipo do NPC', () {
    void expectBadges(WidgetTester tester) {
      const expected = {'Monstro': Icons.bug_report_outlined, 'Chefe': Icons.workspace_premium_outlined, 'Aliado': Icons.shield_outlined};
      for (final entry in expected.entries) {
        final badge = find.byKey(ValueKey('npc-kind-badge-${entry.key}'));
        expect(badge, findsOneWidget, reason: entry.key);
        expect(find.descendant(of: badge, matching: find.byIcon(entry.value)), findsOneWidget, reason: entry.key);
        // Círculo de ~14 px, com borda, sobre o canto inferior direito da arte.
        expect(tester.getSize(badge), const Size(14, 14));
        final decoration = tester.widget<Container>(badge).decoration! as BoxDecoration;
        expect(decoration.shape, BoxShape.circle);
        expect(decoration.border, isNotNull);
        final stack = find.ancestor(of: badge, matching: find.byType(Stack)).first;
        final art = find.descendant(of: stack, matching: find.byKey(const ValueKey('abyss-art-$_npcs')));
        expect(art, findsOneWidget);
        expect(tester.getBottomRight(badge).dx, greaterThan(tester.getCenter(art).dx));
        expect(tester.getBottomRight(badge).dy, greaterThan(tester.getCenter(art).dy));
      }
      expect(find.byKey(const ValueKey('npc-kind-badge-NPC')), findsNothing);
      final plain = find.ancestor(of: find.text('Taverneiro'), matching: find.byType(ListTile)).first;
      expect(find.descendant(of: plain, matching: find.byKey(const ValueKey('abyss-art-$_npcs'))), findsOneWidget);
      expect(find.descendant(of: plain, matching: find.byType(Stack)), findsNothing, reason: 'NPC comum: só a arte, sem selo');
    }

    testWidgets('painel do Mestre, aba NPCs: Monstro, Chefe e Aliado com selo; NPC sem', (tester) async {
      await _pump(tester, () => const MasterScreen());
      await _tab(tester, 'NPCs');
      expectBadges(tester);
      await _finish(tester);
    });

    testWidgets('ferramentas do Mestre, lista de NPCs: o mesmo selo', (tester) async {
      await _pump(tester, () => const MasterToolsScreen(campaignId: 'c1'));
      await tester.tap(find.textContaining('NPCs ('));
      await _settle(tester);
      expectBadges(tester);
      await _finish(tester);
    });
  });

  group('estados vazios com 56 px', () {
    testWidgets('Mestre sem campanha', (tester) async {
      await _pump(tester, () => const MasterScreen(), empty: true);
      expect(tester.getSize(find.byKey(const ValueKey('abyss-art-$_campaigns'))), const Size(56, 56));
      await _finish(tester);
    });

    testWidgets('lista de campanhas vazia', (tester) async {
      await _pump(tester, () => const CampaignsScreen(), empty: true);
      expect(tester.getSize(find.byKey(const ValueKey('abyss-art-$_campaigns'))), const Size(56, 56));
      await _finish(tester);
    });

    testWidgets('NPCs vazio no painel do Mestre', (tester) async {
      await _pump(tester, () => const MasterScreen(), noNpcs: true);
      await _tab(tester, 'NPCs');
      final empty = find.ancestor(of: find.text('Nenhum NPC ou monstro cadastrado.'), matching: find.byType(Column)).first;
      final art = find.descendant(of: empty, matching: find.byKey(const ValueKey('abyss-art-$_npcs')));
      expect(art, findsOneWidget);
      expect(tester.getSize(art), const Size(56, 56));
      await _finish(tester);
    });
  });

  testWidgets('sem estouro em 320 px com texto 2.0 (selo e estados vazios)', (tester) async {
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
    await _pump(tester, () => const MasterToolsScreen(campaignId: 'c1'), width: 320, textScale: 2.0);
    await tester.tap(find.textContaining('NPCs ('));
    await _settle(tester);
    await _finish(tester);
    await _pump(tester, () => const CampaignsScreen(), empty: true, width: 320, textScale: 2.0);
    await _finish(tester);
    await _pump(tester, () => const MasterScreen(), empty: true, width: 320, textScale: 2.0);
    await _finish(tester);
    FlutterError.onError = previous;
    // 1.3.89: nenhum estouro em lugar nenhum destas telas (sem filtro por arquivo).
    expect(overflows, isEmpty);
  });
}
