// 2.15.0+236 — Modo Mestre reformulado: NPC na ficha do jogador ("modo
// NPC"), HUD dos jogadores vinculados com resumo só leitura, limpeza da tela
// do Mestre (Painel e tela de sessão viraram abas), migração dos NPCs e notas
// antigos, condições com duração em rodadas e ajustes da revisão anterior.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/campaigns/campaigns_screen.dart';
import 'package:rpg_sheet_app/screens/campaigns/condition_rounds.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/resource_card.dart';
import 'package:rpg_sheet_app/screens/character/player_turn_banner.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/sheet_source.dart';
import 'package:rpg_sheet_app/widgets/filter_swap.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester, [int steps = 10]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<AppState> _state({bool reduce = false}) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': reduce});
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

Map<String, dynamic> _link(String code, String id, String name, {int vida = 8}) => {
      'shareCode': code,
      'status': 'approved',
      'snapshot': {
        'id': id,
        'name': name,
        'systemId': 'sys',
        'className': 'Guerreira',
        'level': 3,
        'resourceValues': {'Vida': vida, 'Energia': 2},
        'resourceMaxValues': {'Vida': 10, 'Energia': 4},
        'conditions': ['Caído'],
      },
    };

void main() {
  group('A) modo NPC na ficha do jogador', () {
    Future<AppState> pumpNpc(WidgetTester tester) async {
      _tall(tester);
      final state = await _state();
      final orc = Character(id: 'n1', name: 'Orc', systemId: 'sys', resourceValues: {'Vida': 5, 'Energia': 1}, resourceMaxValues: {'Vida': 9, 'Energia': 3});
      state.campaigns.add(Campaign(id: 'c1', name: 'Mesa', npcSheets: [
        {'id': 'n1', 'name': 'Orc', 'kind': 'Monstro', 'sheet': orc.toJson()},
      ]));
      await _pump(tester, state, CharacterScreen.npc(campaignId: 'c1', npcId: 'n1'));
      return state;
    }

    testWidgets('lê da campanha e grava nela; nunca entra em state.characters', (tester) async {
      final state = await pumpNpc(tester);
      expect(find.text('Orc'), findsWidgets);
      expect(find.text('5 / 9'), findsWidgets);
      // + na vida (aba Status) grava na ficha guardada na campanha.
      await tester.tap(find.text('Status').first);
      await _settle(tester);
      final plus = find.descendant(of: find.ancestor(of: find.byKey(const ValueKey('resource-value-Vida')), matching: find.byType(ResourceCard)).first, matching: find.byIcon(Icons.add));
      await tester.tap(plus);
      await _settle(tester);
      final sheet = Character.fromJson(Map<String, dynamic>.from(state.campaigns.single.npcSheets.single['sheet'] as Map));
      expect(sheet.resourceValues['Vida'], 6);
      expect(find.text('6 / 9'), findsWidgets);
      expect(state.characters, isEmpty);
      await _finish(tester);
    });

    testWidgets('sem personagem 2D, compartilhar, pedidos do Mestre e banner do turno', (tester) async {
      await pumpNpc(tester);
      expect(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_CombatCharacter2D'), findsNothing);
      expect(find.byKey(const ValueKey('sheet-header-share')), findsNothing);
      expect(find.byKey(const ValueKey('sheet-header-master-requests')), findsNothing);
      expect(find.byType(PlayerTurnBanner), findsNothing);
      await _finish(tester);
    });

    testWidgets('a ficha do jogador continua com compartilhar e banner', (tester) async {
      _tall(tester);
      final state = await _state();
      state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys'));
      await _pump(tester, state, const CharacterScreen(characterId: 'p1'));
      expect(find.byKey(const ValueKey('sheet-header-share')), findsOneWidget);
      expect(find.byType(PlayerTurnBanner), findsOneWidget);
      await _finish(tester);
    });

    test('CampaignNpcSheetSource: um ponto de leitura e gravação; nome do NPC acompanha a ficha', () async {
      final state = await _state();
      final orc = Character(id: 'n1', name: 'Orc', systemId: 'sys');
      state.campaigns.add(Campaign(id: 'c1', name: 'Mesa', npcSheets: [
        {'id': 'n1', 'name': 'Orc', 'kind': 'Monstro', 'sheet': orc.toJson()},
      ]));
      const source = CampaignNpcSheetSource(campaignId: 'c1', npcId: 'n1');
      expect(source.isNpc, isTrue);
      final c = source.find(state)!;
      expect(identical(source.find(state), c), isTrue, reason: 'mesmo objeto enquanto o mapa não muda');
      c.name = 'Orc chefe';
      await source.save(state, c);
      expect(state.campaigns.single.npcSheets.single['name'], 'Orc chefe');
      expect((state.campaigns.single.npcSheets.single['sheet'] as Map)['name'], 'Orc chefe');
      expect(state.characters, isEmpty);
      expect(const CampaignNpcSheetSource(campaignId: 'c1', npcId: 'x').find(state), isNull);
    });

    test('as telas antigas do NPC e da sessão foram apagadas', () {
      for (final f in ['npc_sheet_screen', 'npc_sheet_summary', 'npc_sheet_tabs', 'npc_sheet_dialogs', 'session_tools_screen', 'session_initiative', 'session_conditions', 'master_tools_screen']) {
        expect(File('lib/screens/campaigns/$f.dart').existsSync(), isFalse, reason: f);
      }
    });
  });

  group('D) migrações', () {
    test('NPC antigo (lista de nomes) vira ficha com player Mestre; a iniciativa aponta para ela', () {
      final c = Campaign.fromJson({
        'id': 'c1',
        'name': 'Mesa',
        'npcs': ['Taverneiro', '  ', 'Guarda'],
        'initiative': [
          {'id': 'legacyNpc:2', 'name': 'Guarda', 'type': 'npc', 'value': 7},
        ],
      });
      expect(c.npcSheets.map((n) => n['name']), ['Taverneiro', 'Guarda']);
      final guard = c.npcSheets.last;
      expect(guard['id'], legacyNpcId('c1', 2));
      final sheet = Character.fromJson(Map<String, dynamic>.from(guard['sheet'] as Map));
      expect(sheet.name, 'Guarda');
      expect(sheet.player, 'Mestre');
      expect(c.initiative.single['id'], 'npc:${legacyNpcId('c1', 2)}');
      // A lista antiga não é mais salva; abrir de novo não duplica.
      final json = c.toJson();
      expect(json.containsKey('npcs'), isFalse);
      final again = Campaign.fromJson({...json, 'npcs': ['Taverneiro', '', 'Guarda']});
      expect(again.npcSheets, hasLength(2));
    });

    test('notas rápidas da sessão vão para as notas privadas (aba Notas)', () {
      final vazia = Campaign.fromJson({'id': 'c1', 'name': 'Mesa', 'sessionNotes': 'Lembrar do mapa'});
      expect(vazia.masterNotes, '$legacySessionNotesHeader\nLembrar do mapa');
      final cheia = Campaign.fromJson({'id': 'c1', 'name': 'Mesa', 'masterNotes': 'Segredo', 'sessionNotes': 'Lembrar do mapa'});
      expect(cheia.masterNotes, 'Segredo\n\n$legacySessionNotesHeader\nLembrar do mapa');
      expect(cheia.toJson().containsKey('sessionNotes'), isFalse);
      final sem = Campaign.fromJson({'id': 'c1', 'name': 'Mesa', 'masterNotes': 'Segredo'});
      expect(sem.masterNotes, 'Segredo');
    });

    testWidgets('abas finais: Resumo, Jogadores, NPCs, Sessão, Notas; cena, objetivos e locais no Resumo', (tester) async {
      _tall(tester);
      final state = await _state();
      state.campaigns.add(Campaign(id: 'c1', name: 'Mesa', masterScene: 'Porto em chamas', masterObjectives: ['Achar o mapa'], locations: ['Porto']));
      await _pump(tester, state, const MasterScreen());
      final labels = tester.widgetList<Tab>(find.descendant(of: find.byType(TabBar), matching: find.byType(Tab))).map((t) => t.text).toList();
      expect(labels, ['Resumo', 'Jogadores', 'NPCs', 'Sessão', 'Notas']);
      expect(find.descendant(of: find.byKey(const ValueKey('summary-scene')), matching: find.text('Porto em chamas')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('summary-objectives')), matching: find.text('Achar o mapa')), findsOneWidget);
      expect(find.byKey(const ValueKey('summary-locations')), findsOneWidget);
      expect(find.text('Recursos rápidos'), findsNothing);
      await _finish(tester);
    });
  });

  group('B/C) HUD dos jogadores e resumo só leitura', () {
    Future<AppState> pumpHud(WidgetTester tester, {bool reduce = false}) async {
      // 2.16.0: no celular (abaixo de 600 px) a HUD mostra um jogador por vez;
      // em 600 px ou mais, um par (visual_2_16_0_test.dart).
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state(reduce: reduce);
      state.campaigns.add(Campaign(id: 'c1', name: 'Mesa', linkedCharacters: [
        _link('AAA', 'r1', 'Bia'),
        _link('BBB', 'r2', 'Caio', vida: 4),
      ]));
      await _pump(tester, state, const MasterScreen());
      await _tab(tester, 'Jogadores');
      return state;
    }

    testWidgets('um card por vez: nome, status, barras na ordem do sistema e losangos', (tester) async {
      await pumpHud(tester);
      expect(find.byKey(const ValueKey('player-hud-card-AAA')), findsOneWidget);
      expect(find.byKey(const ValueKey('player-hud-card-BBB')), findsNothing);
      expect(find.text('Bia'), findsOneWidget);
      expect(find.textContaining('Ficha sincronizada'), findsOneWidget);
      final vida = tester.getTopLeft(find.byKey(const ValueKey('player-hud-resource-Vida')));
      final energia = tester.getTopLeft(find.byKey(const ValueKey('player-hud-resource-Energia')));
      expect(vida.dy, lessThan(energia.dy));
      expect(find.text('8/10'), findsOneWidget);
      expect(find.byKey(const ValueKey('player-hud-dot-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('player-hud-dot-1')), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('arrastar em cima do card troca de jogador (animação de carta) sem trocar a aba', (tester) async {
      await pumpHud(tester);
      await tester.drag(find.byKey(const ValueKey('player-hud-card')), const Offset(-200, 0));
      await tester.pump();
      // No meio da saída, o card anterior ainda aparece.
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.byKey(const ValueKey('player-hud-card-AAA')), findsOneWidget);
      await _settle(tester);
      expect(find.byKey(const ValueKey('player-hud-card-BBB')), findsOneWidget);
      expect(find.text('Caio'), findsOneWidget);
      // Continua na aba Jogadores.
      expect(find.byKey(const ValueKey('player-hud-card')), findsOneWidget);
      // Para a direita volta.
      await tester.drag(find.byKey(const ValueKey('player-hud-card')), const Offset(200, 0));
      await _settle(tester);
      expect(find.byKey(const ValueKey('player-hud-card-AAA')), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('losango troca; com "reduzir movimento" a troca é imediata', (tester) async {
      await pumpHud(tester, reduce: true);
      await tester.tap(find.byKey(const ValueKey('player-hud-dot-1')));
      await tester.pump();
      expect(find.byKey(const ValueKey('player-hud-card-BBB')), findsOneWidget);
      await tester.drag(find.byKey(const ValueKey('player-hud-card')), const Offset(200, 0));
      await tester.pump();
      expect(find.byKey(const ValueKey('player-hud-card-AAA')), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('tocar abre o resumo só leitura: nível, classe, recursos e condições, sem edição', (tester) async {
      await pumpHud(tester);
      await tester.tap(find.text('Bia'));
      await _settle(tester);
      final summary = find.byKey(const ValueKey('player-summary'));
      expect(summary, findsOneWidget);
      expect(find.descendant(of: summary, matching: find.text('Sistema · Guerreira · Nível 3')), findsOneWidget);
      expect(find.descendant(of: summary, matching: find.text('8 / 10')), findsOneWidget);
      expect(find.descendant(of: summary, matching: find.text('Caído')), findsOneWidget);
      expect(find.descendant(of: summary, matching: find.text('Nenhuma habilidade inicial')), findsOneWidget);
      expect(find.descendant(of: summary, matching: find.byType(TextField)), findsNothing);
      await _finish(tester);
    });

    test('o app não envia mais patch ao jogador', () {
      expect(File('lib/services/cloud_service.dart').readAsStringSync(), isNot(contains('updateSharedCharacterPatch')));
      final players = File('lib/screens/campaigns/master_players.dart').readAsStringSync();
      expect(players, isNot(contains("Text('Enviar ao jogador')")));
      expect(players, isNot(contains(r"'Atualizar ${")));
    });
  });

  group('E) condições com duração', () {
    Campaign combat() => Campaign(id: 'c1', name: 'Mesa', initiative: [
          {'id': 'manual:1', 'name': 'Borin', 'type': 'manual', 'value': 10, 'done': false, 'conditions': ['Atordoado', 'Cego']},
        ])
      ..combatActive = true;

    test('diminui a cada rodada, termina em 0 e voltar a rodada restaura', () {
      final c = combat();
      final entry = c.initiative.single;
      setConditionRounds(entry, 'Atordoado', 2);
      expect(conditionLabel('Atordoado', conditionRoundsLeft(entry, 'Atordoado')), 'Atordoado · 2');
      expect(conditionLabel('Cego', conditionRoundsLeft(entry, 'Cego')), 'Cego', reason: 'sem prazo');

      expect(advanceCampaignRound(c), isEmpty);
      expect(c.sessionRound, 2);
      expect(conditionRoundsLeft(entry, 'Atordoado'), 1);

      final expired = advanceCampaignRound(c);
      expect(expired.map((e) => '${e.condition} terminou em ${e.name}'), ['Atordoado terminou em Borin']);
      expect(entry['conditions'], ['Cego']);
      expect(conditionRoundsLeft(entry, 'Atordoado'), isNull);

      expect(rewindCampaignRound(c), isTrue);
      expect(c.sessionRound, 2);
      expect(entry['conditions'], ['Atordoado', 'Cego']);
      expect(conditionRoundsLeft(entry, 'Atordoado'), 1);
      expect(rewindCampaignRound(c), isTrue);
      expect(conditionRoundsLeft(entry, 'Atordoado'), 2);
      expect(c.roundHistory, isEmpty);
    });

    test('jogador local: a condição sai da ficha e volta ao voltar a rodada; histórico salvo e limitado', () {
      final ana = Character(id: 'p1', name: 'Ana')..conditions = ['Atordoado'];
      final c = Campaign(id: 'c1', name: 'Mesa', initiative: [
        {'id': 'p1', 'name': 'Ana', 'type': 'player', 'value': 10},
      ]);
      setConditionRounds(c.initiative.single, 'Atordoado', 1);
      expect(advanceCampaignRound(c, localPlayers: {'p1': ana}).single.condition, 'Atordoado');
      expect(ana.conditions, isEmpty);
      final restored = Campaign.fromJson(c.toJson());
      expect(restored.roundHistory, hasLength(1));
      rewindCampaignRound(c, localPlayers: {'p1': ana});
      expect(ana.conditions, ['Atordoado']);
      for (var i = 0; i < roundHistoryLimit + 5; i++) {
        advanceCampaignRound(c);
      }
      expect(c.roundHistory, hasLength(roundHistoryLimit));
    });

    test('condição antiga (sem duração) e mapa com tipo errado continuam sem prazo', () {
      final entry = <String, dynamic>{'conditions': ['Cego'], conditionRoundsKey: 'tipo errado'};
      expect(conditionRoundsLeft(entry, 'Cego'), isNull);
      final c = Campaign(id: 'c1', name: 'Mesa', initiative: [entry]);
      expect(advanceCampaignRound(c), isEmpty);
      expect(entry['conditions'], ['Cego']);
    });

    testWidgets('na aba Sessão: aplicar com duração, avançar até terminar (aviso) e voltar', (tester) async {
      _tall(tester);
      final state = await _state();
      final c = Campaign(id: 'c1', name: 'Mesa', initiative: [
        {'id': 'manual:1', 'name': 'Borin', 'type': 'manual', 'value': 10, 'done': false},
      ])
        ..combatActive = true;
      state.campaigns.add(c);
      await _pump(tester, state, const MasterScreen());
      await _tab(tester, 'Sessão');
      await tester.tap(find.byTooltip('Adicionar condição a Borin'));
      await _settle(tester);
      expect(find.text('Sem prazo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('condition-rounds-plus')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('condition-rounds-plus')));
      await tester.pump();
      expect(find.text('2 rodadas'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text('Atordoado')));
      await _settle(tester);
      expect(find.widgetWithText(InputChip, 'Atordoado · 2'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('session-round-next')));
      await _settle(tester);
      expect(find.widgetWithText(InputChip, 'Atordoado · 1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('session-round-next')));
      await _settle(tester);
      expect(find.widgetWithText(InputChip, 'Atordoado · 1'), findsNothing);
      expect(find.textContaining('Atordoado terminou em Borin'), findsWidgets);
      expect(c.sessionLog, contains('Atordoado terminou em Borin.'));

      await tester.tap(find.byKey(const ValueKey('session-round-back')));
      await _settle(tester);
      expect(find.widgetWithText(InputChip, 'Atordoado · 1'), findsOneWidget);
      await _finish(tester);
    });
  });

  group('F) ajustes da revisão', () {
    test('troca de filtro: 180 ms de saída e 220 ms de entrada, em sequência e com as mesmas curvas', () {
      expect(filterSwapExit, const Duration(milliseconds: 180));
      expect(filterSwapEnter, const Duration(milliseconds: 220));
      expect(filterSwapTotal, const Duration(milliseconds: 400));
      expect(filterSwapExitFraction, closeTo(180 / 400, 1e-9));
      expect(filterSwapExitCurve, const Cubic(.4, 0, .6, 1));
      expect(filterSwapEnterCurve, const Cubic(.2, .8, .2, 1));
    });

    test('AccessGate: na checagem, fundo vazio na cor do tema (sem spinner)', () {
      final source = File('lib/screens/auth/access_gate.dart').readAsStringSync();
      expect(source, isNot(contains('CircularProgressIndicator')));
      expect(source, contains("ColoredBox(key:const ValueKey('access-gate-loading'),color:Theme.of(context).scaffoldBackgroundColor"));
    });
  });

  test('versão 2.18.0+240 nos 4 arquivos', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: 2.18.0+240'));
    expect(File('lib/core/app_version.dart').readAsStringSync(), allOf(contains("appVersion = '2.18.0'"), contains('appBuildNumber = 240')));
    expect(File('web/version.json').readAsStringSync(), allOf(contains('"version": "2.18.0"'), contains('"build": 240'), contains('"fullVersion": "2.18.0+240"')));
    expect(File('web/rpg_service_worker.js').readAsStringSync(), contains("const VERSION='2.18.0+240';"));
  });
}
