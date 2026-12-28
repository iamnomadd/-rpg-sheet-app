// 2.16.0+237 — Responsividade: faixas centralizadas em wide_layout.dart
// (celular, tablet em pé, tablet deitado, desktop e desktop largo), menu
// lateral no desktop, grades no Início e na ficha, 2D ao lado das barras no
// tablet, HUD do Mestre em pares, Mestre em 2 e 3 painéis, e os ajustes da
// revisão anterior (recursos extras do NPC, notas antigas sem duplicar,
// npcSecondaryResourceNames removido, compartilhamento separado do
// cloud_service.dart).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/wide_layout.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/campaigns/campaigns_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/resource_card.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _phone = Size(390, 844);
const _tablet = Size(820, 1180);
const _tabletLandscape = Size(1180, 820);
const _desktop = Size(1280, 800);
const _wide = Size(1600, 900);

Future<void> _settle(WidgetTester tester, [int steps = 10]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _resize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await _settle(tester);
}

Future<AppState> _state({bool master = false}) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'master_tools_enabled': master});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força'], resources: ['Vida', 'Energia']));
  return state;
}

Future<void> _pump(WidgetTester tester, AppState state, Widget home) async {
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: home),
  ));
  await _settle(tester);
}

Future<void> _tab(WidgetTester tester, String label) async {
  final tab = find.descendant(of: find.byType(TabBar), matching: find.text(label));
  await tester.ensureVisible(tab);
  await tester.pump();
  await tester.tap(tab);
  await _settle(tester);
}

Map<String, dynamic> _link(String code, String id, String name) => {
      'shareCode': code,
      'status': 'approved',
      'snapshot': {
        'id': id,
        'name': name,
        'systemId': 'sys',
        'className': 'Guerreira',
        'level': 3,
        'resourceValues': {'Vida': 8, 'Energia': 2},
        'resourceMaxValues': {'Vida': 10, 'Energia': 4},
      },
    };

Campaign _campaign() => Campaign(id: 'c1', name: 'Mesa', linkedCharacters: [
      _link('AAA', 'r1', 'Bia'),
      _link('BBB', 'r2', 'Caio'),
      _link('CCC', 'r3', 'Duda'),
    ]);

Finder _hud(String code) => find.byKey(ValueKey('player-hud-card-$code'));
List<String> _tabLabels(WidgetTester tester) =>
    tester.widgetList<Tab>(find.descendant(of: find.byType(TabBar), matching: find.byType(Tab))).map((t) => t.text ?? '').toList();

Widget _page(String role) => Center(child: Text('page-$role'));

Future<(PageController, ValueNotifier<int>)> _pumpShell(WidgetTester tester, AppState state) async {
  final controller = PageController();
  final index = ValueNotifier<int>(0);
  addTearDown(controller.dispose);
  addTearDown(index.dispose);
  await _pump(tester, state, MainTabsShell(controller: controller, index: index, pageBuilder: _page));
  return (controller, index);
}

void main() {
  group('faixas (wide_layout.dart)', () {
    test('os 5 tamanhos caem na faixa certa', () {
      expect(layoutBandFor(_phone.width, _phone.height), LayoutBand.phone);
      expect(layoutBandFor(_tablet.width, _tablet.height), LayoutBand.tabletPortrait);
      expect(layoutBandFor(_tabletLandscape.width, _tabletLandscape.height), LayoutBand.desktop,
          reason: '1180 já passa de 1100 (desktop)');
      expect(layoutBandFor(1000, 700), LayoutBand.tabletLandscape);
      expect(layoutBandFor(_desktop.width, _desktop.height), LayoutBand.desktop);
      expect(layoutBandFor(_wide.width, _wide.height), LayoutBand.wideDesktop);
      // Limites.
      expect(layoutBandFor(599, 900), LayoutBand.phone);
      expect(layoutBandFor(600, 900), LayoutBand.tabletPortrait);
      expect(layoutBandFor(900, 1200), LayoutBand.tabletPortrait, reason: 'em pé');
      expect(layoutBandFor(900, 600), LayoutBand.tabletLandscape);
      expect(layoutBandFor(1099, 700), LayoutBand.tabletLandscape);
      expect(layoutBandFor(1100, 700), LayoutBand.desktop);
      expect(layoutBandFor(1399, 900), LayoutBand.desktop);
      expect(layoutBandFor(1400, 900), LayoutBand.wideDesktop);
    });

    test('colunas, painéis, HUD e ficha dividida', () {
      expect([for (final w in <double>[390, 820, 1180, 1280, 1600]) homeGridColumns(w)], [1, 2, 3, 3, 3]);
      expect([for (final w in <double>[390, 820, 1180]) sheetListColumns(w)], [1, 2, 2]);
      expect([for (final w in <double>[390, 820, 1180, 1280, 1600]) masterPaneCount(w)], [1, 1, 2, 2, 3]);
      expect([for (final w in <double>[390, 820]) playerHudPageSize(w)], [1, 2]);
      expect(allowsSplitSheet(_phone.width, _phone.height), isFalse);
      expect(allowsSplitSheet(_tablet.width, _tablet.height), isFalse);
      expect(allowsSplitSheet(1000, 700), isTrue, reason: 'tablet deitado');
      expect(allowsSplitSheet(_tabletLandscape.width, _tabletLandscape.height), isTrue);
      expect(allowsSplitSheet(_desktop.width, _desktop.height), isTrue);
    });

    test('limites que não mudam: conteúdo 820, janelas 560, Árvore 1200, desktop 1100', () {
      expect(kContentMaxWidth, 820);
      expect(kDialogMaxWidth, 560);
      expect(kTreeMaxWidth, 1200);
      expect(kWideBreakpoint, 1100);
    });

    test('as telas usam as funções de faixa, sem números soltos', () {
      for (final path in [
        'lib/app/app.dart',
        'lib/screens/home/home_screen.dart',
        'lib/screens/character/character_em_cena.dart',
        'lib/screens/character/character_items_tab.dart',
        'lib/screens/campaigns/master_screen.dart',
        'lib/screens/campaigns/master_layout.dart',
        'lib/screens/campaigns/master_player_hud.dart',
      ]) {
        // Sem os comentários.
        final source = File(path).readAsLinesSync().where((l) => !l.trim().startsWith('//')).join('\n');
        for (final number in ['>= 600', '>= 900', '>= 1400', '< 600']) {
          expect(source, isNot(contains(number)), reason: '$path: $number');
        }
      }
    });
  });

  group('menu principal', () {
    testWidgets('celular (390): barra inferior, sem menu lateral', (tester) async {
      _size(tester, _phone);
      final state = await _state();
      await _pumpShell(tester, state);
      expect(find.byKey(const ValueKey('main-side-menu')), findsNothing);
      expect(tester.widget<Scaffold>(find.byType(Scaffold).first).bottomNavigationBar, isNotNull);
      expect(tester.widgetList<AbyssTabCell>(find.byType(AbyssTabCell)).map((c) => c.label).toList(), ['Fichas', 'Sistemas', 'Config.']);
      await _finish(tester);
    });

    testWidgets('tablet (820): continua com a barra inferior', (tester) async {
      _size(tester, _tablet);
      await _pumpShell(tester, await _state());
      expect(find.byKey(const ValueKey('main-side-menu')), findsNothing);
      expect(tester.widget<Scaffold>(find.byType(Scaffold).first).bottomNavigationBar, isNotNull);
      await _finish(tester);
    });

    testWidgets('desktop (1280): menu lateral com os mesmos destinos, na mesma ordem e com a regra do Mestre', (tester) async {
      _size(tester, _desktop);
      final state = await _state(master: true);
      final (_, index) = await _pumpShell(tester, state);
      final side = find.byKey(const ValueKey('main-side-menu'));
      expect(side, findsOneWidget);
      expect(tester.widget<Scaffold>(find.byType(Scaffold).first).bottomNavigationBar, isNull);
      final labels = tester.widgetList<AbyssTabCell>(find.descendant(of: side, matching: find.byType(AbyssTabCell))).map((c) => c.label).toList();
      expect(labels, mainTabs(masterToolsEnabled: true).map((t) => t.label).toList());
      expect(labels, ['Fichas', 'Sistemas', 'Mestre', 'Config.']);
      await tester.tap(find.byKey(const ValueKey('side-menu-systems')));
      await _settle(tester);
      expect(index.value, 1);
      expect(find.text('page-systems'), findsOneWidget);
      // Sem o Mestre ligado, o destino some do menu lateral também.
      await state.setMasterToolsEnabled(false);
      await _settle(tester);
      expect(find.byKey(const ValueKey('side-menu-campaigns')), findsNothing);
      await _finish(tester);
    });

    testWidgets('girar/redimensionar mantém a página aberta (e o estado dela)', (tester) async {
      _size(tester, _phone);
      final state = await _state();
      final (_, index) = await _pumpShell(tester, state);
      await tester.tap(find.text('Sistemas'));
      await _settle(tester);
      expect(index.value, 1);
      final page = tester.element(find.text('page-systems'));
      await _resize(tester, _desktop);
      expect(index.value, 1);
      expect(find.text('page-systems'), findsOneWidget);
      expect(tester.element(find.text('page-systems')), same(page), reason: 'a página não é recriada');
      await _resize(tester, _tablet);
      expect(find.text('page-systems'), findsOneWidget);
      expect(tester.element(find.text('page-systems')), same(page));
      await _finish(tester);
    });
  });

  group('Início', () {
    Future<void> pumpHome(WidgetTester tester, Size size) async {
      _size(tester, size);
      final state = await _state();
      for (final (id, name) in [('a', 'Ana'), ('b', 'Bento'), ('c', 'Clara'), ('d', 'Davi')]) {
        state.characters.add(Character(id: id, name: name, systemId: 'sys'));
      }
      await _pump(tester, state, const HomeScreen());
    }

    double top(WidgetTester tester, String id) => tester.getTopLeft(find.byKey(ValueKey('home-card-$id'))).dy;

    testWidgets('celular: uma coluna (igual a antes)', (tester) async {
      await pumpHome(tester, _phone);
      expect(top(tester, 'a'), lessThan(top(tester, 'b')));
      await _finish(tester);
    });

    testWidgets('tablet: grade de 2 colunas', (tester) async {
      await pumpHome(tester, _tablet);
      expect(top(tester, 'a'), top(tester, 'b'));
      expect(top(tester, 'c'), greaterThan(top(tester, 'a')));
      expect(top(tester, 'c'), top(tester, 'd'));
      await _finish(tester);
    });

    // 2.17.0: no desktop, a Home vai até 1200 px (visual_2_17_0_test.dart).
    testWidgets('desktop: grade de 3 colunas, dentro de 1200', (tester) async {
      await pumpHome(tester, _desktop);
      expect(top(tester, 'a'), top(tester, 'b'));
      expect(top(tester, 'b'), top(tester, 'c'));
      expect(top(tester, 'd'), greaterThan(top(tester, 'a')));
      final left = tester.getTopLeft(find.byKey(const ValueKey('home-card-a'))).dx;
      final right = tester.getTopRight(find.byKey(const ValueKey('home-card-c'))).dx;
      expect(right - left, lessThanOrEqualTo(kHomeDesktopMaxWidth));
      await _finish(tester);
    });
  });

  group('Ficha', () {
    Character sheet() => Character(
          id: 'p1',
          name: 'Lia',
          systemId: 'sys',
          resourceValues: {'Vida': 7, 'Energia': 2},
          resourceMaxValues: {'Vida': 10, 'Energia': 4},
          inventory: ['Espada', 'Escudo', 'Corda'],
          abilities: ['Golpe', 'Defesa'],
        );

    Future<AppState> pumpSheet(WidgetTester tester, Size size) async {
      _size(tester, size);
      final state = await _state();
      state.characters.add(sheet());
      await _pump(tester, state, const CharacterScreen(characterId: 'p1'));
      return state;
    }

    testWidgets('celular: 2D e barras empilhados; sem modo dividido', (tester) async {
      await pumpSheet(tester, _phone);
      expect(find.byKey(const ValueKey('general-item-combat-row')), findsNothing);
      expect(find.byKey(const ValueKey('sheet-split')), findsNothing);
      await _finish(tester);
    });

    testWidgets('tablet em pé: 2D e barras lado a lado; uma coluna, sem modo dividido', (tester) async {
      await pumpSheet(tester, _tablet);
      final row = find.byKey(const ValueKey('general-item-combat-row'));
      expect(row, findsOneWidget);
      final art = tester.getRect(find.byKey(const ValueKey('general-item-combatCharacter')));
      final health = tester.getRect(find.byKey(const ValueKey('general-item-health')));
      final energy = tester.getRect(find.byKey(const ValueKey('general-item-energy')));
      expect(health.left, greaterThan(art.right - 1));
      expect(energy.left, health.left);
      expect(health.top, lessThan(art.bottom));
      // As barras não se repetem abaixo.
      expect(find.byKey(const ValueKey('general-item-health')), findsOneWidget);
      expect(find.byKey(const ValueKey('sheet-split')), findsNothing);
      await _finish(tester);
    });

    for (final (label, tab, first, second) in [
      ('Inventário', 'inventory', 'Espada', 'Escudo'),
      ('Habilidades', 'abilities', 'Golpe', 'Defesa'),
    ]) {
      testWidgets('$label: grade de 2 colunas no tablet; uma no celular', (tester) async {
        for (final size in [_tablet, _phone]) {
          _size(tester, size);
          final state = await _state();
          state.characters.add(sheet());
          SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
          await _pump(tester, state, const CharacterScreen(characterId: 'p1'));
          final cell = find.descendant(of: find.byType(AbyssTabCell), matching: find.text(label)).first;
          await tester.ensureVisible(cell);
          await tester.pump();
          await tester.tap(cell);
          await _settle(tester);
          final a = tester.getTopLeft(find.text(first).last);
          final b = tester.getTopLeft(find.text(second).last);
          if (size == _tablet) {
            expect(a.dy, b.dy, reason: '$tab lado a lado');
            expect(b.dx, greaterThan(a.dx));
          } else {
            expect(b.dy, greaterThan(a.dy), reason: '$tab empilhado');
          }
          await _finish(tester);
        }
      });
    }

    testWidgets('tablet deitado e desktop: modo dividido como antes', (tester) async {
      await pumpSheet(tester, const Size(1000, 700));
      expect(find.byKey(const ValueKey('sheet-split')), findsOneWidget);
      await _finish(tester);
      await pumpSheet(tester, _tabletLandscape);
      expect(find.byKey(const ValueKey('sheet-split')), findsOneWidget);
      await _finish(tester);
    });
  });

  group('Mestre', () {
    Future<AppState> pumpMaster(WidgetTester tester, Size size) async {
      _size(tester, size);
      final state = await _state();
      state.campaigns.add(_campaign());
      await _pump(tester, state, const MasterScreen());
      return state;
    }

    testWidgets('celular: abas no topo e um jogador por vez', (tester) async {
      await pumpMaster(tester, _phone);
      expect(_tabLabels(tester), ['Resumo', 'Jogadores', 'NPCs', 'Sessão', 'Notas']);
      await _tab(tester, 'Jogadores');
      expect(_hud('AAA'), findsOneWidget);
      expect(_hud('BBB'), findsNothing);
      expect(find.byKey(const ValueKey('player-hud-dot-2')), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('tablet: HUD em pares; arrastar troca de par; losangos indicam o par', (tester) async {
      await pumpMaster(tester, _tablet);
      expect(_tabLabels(tester), ['Resumo', 'Jogadores', 'NPCs', 'Sessão', 'Notas']);
      expect(find.byKey(const ValueKey('master-pane-players')), findsNothing);
      await _tab(tester, 'Jogadores');
      expect(_hud('AAA'), findsOneWidget);
      expect(_hud('BBB'), findsOneWidget);
      expect(_hud('CCC'), findsNothing);
      expect(tester.getTopLeft(_hud('AAA')).dy, tester.getTopLeft(_hud('BBB')).dy);
      expect(find.byKey(const ValueKey('player-hud-dot-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('player-hud-dot-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('player-hud-dot-2')), findsNothing);
      await tester.drag(find.byKey(const ValueKey('player-hud-card')), const Offset(-200, 0));
      await _settle(tester);
      expect(_hud('CCC'), findsOneWidget);
      expect(_hud('AAA'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('player-hud-dot-0')));
      await _settle(tester);
      expect(_hud('AAA'), findsOneWidget);
      expect(_hud('BBB'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('desktop (1280): 2 painéis, Jogadores com todos | Sessão, Resumo, NPCs e Notas', (tester) async {
      await pumpMaster(tester, _desktop);
      expect(find.byKey(const ValueKey('master-pane-players')), findsOneWidget);
      expect(find.byKey(const ValueKey('master-pane-tabs')), findsOneWidget);
      expect(find.byKey(const ValueKey('master-pane-session')), findsNothing);
      expect(find.byKey(const ValueKey('player-hud-all')), findsOneWidget);
      for (final code in ['AAA', 'BBB', 'CCC']) {
        expect(_hud(code), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('player-hud-dot-0')), findsNothing, reason: 'sem arrastar');
      expect(_tabLabels(tester), ['Sessão', 'Resumo', 'NPCs', 'Notas']);
      await _finish(tester);
    });

    testWidgets('desktop largo (1600): 3 painéis, sem nenhuma função duplicada', (tester) async {
      await pumpMaster(tester, _wide);
      expect(find.byKey(const ValueKey('master-pane-players')), findsOneWidget);
      expect(find.byKey(const ValueKey('master-pane-session')), findsOneWidget);
      expect(find.byKey(const ValueKey('master-pane-tabs')), findsOneWidget);
      expect(_tabLabels(tester), ['Resumo', 'NPCs', 'Notas']);
      expect(find.byKey(const PageStorageKey<String>('master-session')), findsOneWidget);
      expect(find.byKey(const PageStorageKey<String>('master-players')), findsOneWidget);
      expect(find.byType(TabBar), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('girar/redimensionar mantém a aba e o jogador da HUD', (tester) async {
      await pumpMaster(tester, _phone);
      await _tab(tester, 'Jogadores');
      await tester.tap(find.byKey(const ValueKey('player-hud-dot-2')));
      await _settle(tester);
      expect(_hud('CCC'), findsOneWidget);
      // Celular → tablet: o par que contém Duda.
      await _resize(tester, _tablet);
      expect(_tabLabels(tester).length, 5);
      expect(_hud('CCC'), findsOneWidget);
      expect(_hud('AAA'), findsNothing);
      // Tablet → celular: volta para Duda.
      await _resize(tester, _phone);
      expect(_hud('CCC'), findsOneWidget);
      expect(_hud('BBB'), findsNothing);

      // Aba NPCs passa pelo desktop e pelo desktop largo sem se perder.
      await _tab(tester, 'NPCs');
      expect(find.byKey(const PageStorageKey<String>('master-npcs')), findsOneWidget);
      await _resize(tester, _desktop);
      expect(find.byKey(const PageStorageKey<String>('master-npcs')), findsOneWidget);
      await _resize(tester, _wide);
      expect(find.byKey(const PageStorageKey<String>('master-npcs')), findsOneWidget);
      await _resize(tester, _tablet);
      expect(find.byKey(const PageStorageKey<String>('master-npcs')), findsOneWidget);
      expect(find.byKey(const PageStorageKey<String>('master-session')), findsNothing);
      await _finish(tester);
    });
  });

  group('ajustes da revisão anterior', () {
    testWidgets('NPC: recursos extras salvos aparecem depois dos do sistema, com ajuste rápido', (tester) async {
      _size(tester, const Size(390, 2400));
      final state = await _state();
      final orc = Character(
        id: 'n1',
        name: 'Orc',
        systemId: 'sys',
        resourceValues: {'Vida': 5, 'Energia': 1, 'Fúria': 2, 'Vazio': 0},
        resourceMaxValues: {'Vida': 9, 'Energia': 3, 'Fúria': 4, 'Vazio': 0},
      );
      state.campaigns.add(Campaign(id: 'c1', name: 'Mesa', npcSheets: [
        {'id': 'n1', 'name': 'Orc', 'kind': 'Monstro', 'sheet': orc.toJson()},
      ]));
      await _pump(tester, state, CharacterScreen.npc(campaignId: 'c1', npcId: 'n1'));
      await tester.tap(find.text('Status').first);
      await _settle(tester);
      final energia = find.byKey(const ValueKey('resource-value-Energia'));
      final furia = find.byKey(const ValueKey('resource-value-Fúria'));
      expect(furia, findsOneWidget);
      expect(find.byKey(const ValueKey('resource-value-Vazio')), findsNothing, reason: 'zerado fica oculto');
      expect(tester.getTopLeft(furia).dy, greaterThan(tester.getTopLeft(energia).dy));
      final plus = find.descendant(of: find.ancestor(of: furia, matching: find.byType(ResourceCard)).first, matching: find.byIcon(Icons.add));
      await tester.ensureVisible(plus);
      await tester.tap(plus);
      await _settle(tester);
      final saved = Character.fromJson(Map<String, dynamic>.from(state.campaigns.single.npcSheets.single['sheet'] as Map));
      expect(saved.resourceValues['Fúria'], 3);
      expect(state.systems.first.resources, ['Vida', 'Energia'], reason: 'o sistema não muda');
      await _finish(tester);
    });

    test('sheetResourceNames: ficha comum só com os do sistema; NPC com os extras, sem repetir', () {
      final system = RpgSystem(id: 'sys', name: 'S', resources: ['Vida', 'Energia']);
      final c = Character(id: 'x', name: 'X', resourceValues: {'Vida': 1, 'Mana': 2, '': 3}, resourceMaxValues: {'Mana': 5, 'Sorte': 1, 'Nada': 0});
      expect(sheetResourceNames(system, c, npc: false), ['Vida', 'Energia']);
      expect(sheetResourceNames(system, c, npc: true), ['Vida', 'Energia', 'Mana', 'Sorte']);
    });

    test('notas antigas: o bloco não duplica quando já está em masterNotes', () {
      final first = Campaign.fromJson({'id': 'c1', 'name': 'Mesa', 'sessionNotes': 'Lembrar do mapa'});
      final again = Campaign.fromJson({...first.toJson(), 'sessionNotes': 'Lembrar do mapa'});
      expect(again.masterNotes, '$legacySessionNotesHeader\nLembrar do mapa');
      final edited = Campaign.fromJson({'id': 'c1', 'name': 'Mesa', 'masterNotes': 'Segredo\n\n$legacySessionNotesHeader\nLembrar do mapa', 'sessionNotes': 'Lembrar do mapa'});
      expect(edited.masterNotes, 'Segredo\n\n$legacySessionNotesHeader\nLembrar do mapa');
      final other = Campaign.fromJson({'id': 'c1', 'name': 'Mesa', 'masterNotes': 'Segredo', 'sessionNotes': 'Outra coisa'});
      expect(other.masterNotes, 'Segredo\n\n$legacySessionNotesHeader\nOutra coisa');
    });

    test('npcSecondaryResourceNames removido', () {
      expect(File('lib/screens/campaigns/initiative_tools.dart').readAsStringSync(), isNot(contains('npcSecondaryResourceNames')));
    });

    test('compartilhamento de fichas em arquivo próprio, com as mesmas requisições', () {
      final service = File('lib/services/cloud_service.dart').readAsStringSync();
      final shared = File('lib/services/cloud_shared_characters.dart').readAsStringSync();
      expect(service, contains("part 'cloud_shared_characters.dart';"));
      expect(service, isNot(contains('rest/v1/rpg_shared_characters')));
      expect(service, isNot(contains('resolve_rpg_share_code')));
      expect(shared, contains("part of 'cloud_service.dart';"));
      expect(shared, contains("rest/v1/rpg_shared_characters?on_conflict=owner_id,character_id"));
      expect(shared, contains('rest/v1/rpc/resolve_rpg_share_code'));
      expect(shared, contains("'master_patch': <String,dynamic>{}, 'master_patch_updated_at': null"));
      // As chamadas continuam por CloudService.
      for (final name in ['publishCharacter', 'lookupSharedCharacter', 'deleteSharedCharacter', 'sharedCharacterByCode', 'clearSharedCharacterPatch']) {
        expect(service, contains(' $name('), reason: name);
      }
      expect(service.split('\n').length, lessThan(673));
    });
  });

  test('versão 2.18.0+240 nos 4 arquivos', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: 2.18.0+240'));
    expect(File('lib/core/app_version.dart').readAsStringSync(), allOf(contains("appVersion = '2.18.0'"), contains('appBuildNumber = 240')));
    expect(File('web/version.json').readAsStringSync(), allOf(contains('"version": "2.18.0"'), contains('"build": 240'), contains('"fullVersion": "2.18.0+240"')));
    expect(File('web/rpg_service_worker.js').readAsStringSync(), contains("const VERSION='2.18.0+240';"));
  });
}
