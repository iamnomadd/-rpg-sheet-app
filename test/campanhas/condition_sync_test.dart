import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/campaigns/campaigns_screen.dart';
import 'package:rpg_sheet_app/screens/campaigns/initiative_tools.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('conditionsFromRaw', () {
    test('ausente ou tipo errado vira lista vazia', () {
      expect(conditionsFromRaw(null), isEmpty);
      expect(conditionsFromRaw('Envenenado'), isEmpty);
      expect(conditionsFromRaw({'a': 1}), isEmpty);
    });

    test('itens viram texto e vazios são ignorados', () {
      expect(conditionsFromRaw(['Caído', 2, '  ']), ['Caído', '2']);
    });
  });

  group('mergeConditions', () {
    test('une sem duplicar, sem diferenciar maiúsculas, mantendo a primeira grafia', () {
      expect(mergeConditions(['Envenenado', 'Cego'], ['envenenado', 'Caído']), ['Envenenado', 'Cego', 'Caído']);
    });

    test('listas vazias', () {
      expect(mergeConditions(const [], const []), isEmpty);
      expect(mergeConditions(const [], ['Caído']), ['Caído']);
    });
  });

  group('patchedConditions', () {
    test('adicionar', () {
      expect(patchedConditions(['Cego'], add: 'Envenenado'), ['Cego', 'Envenenado']);
    });

    test('adicionar duplicada não repete', () {
      expect(patchedConditions(['Envenenado'], add: 'ENVENENADO'), ['Envenenado']);
    });

    test('remover sem diferenciar maiúsculas', () {
      expect(patchedConditions(['Envenenado', 'Cego'], remove: 'envenenado'), ['Cego']);
    });

    test('remover ausente não muda', () {
      expect(patchedConditions(['Cego'], remove: 'Caído'), ['Cego']);
    });

    test('lista atual com duplicadas é limpa', () {
      expect(patchedConditions(['Cego', 'cego']), ['Cego']);
    });
  });

  group('playerDisplayConditions', () {
    test('snapshot sem pendências', () {
      expect(playerDisplayConditions(['Caído', 'Cego'], const [], const []), ['Caído', 'Cego']);
    });

    test('adição pendente aparece e não duplica', () {
      expect(playerDisplayConditions(['Caído'], ['Envenenado', 'caído'], const []), ['Caído', 'Envenenado']);
    });

    test('remoção pendente esconde a do snapshot (sem diferenciar maiúsculas)', () {
      expect(playerDisplayConditions(['Caído', 'Cego'], const [], ['caído']), ['Cego']);
    });

    test('tipos errados viram listas vazias antes de chegar aqui', () {
      expect(
        playerDisplayConditions(conditionsFromRaw('x'), conditionsFromRaw(3), conditionsFromRaw(null)),
        isEmpty,
      );
    });
  });

  group('pruneConfirmed', () {
    test('adição confirmada sai da pendência', () {
      final r = pruneConfirmed(['Envenenado'], ['envenenado', 'Cego'], const []);
      expect(r.add, ['Cego']);
      expect(r.remove, isEmpty);
    });

    test('remoção confirmada sai da pendência', () {
      final r = pruneConfirmed(['Cego'], const [], ['Caído', 'cego']);
      expect(r.remove, ['cego']);
    });

    test('nada confirmado mantém as pendências', () {
      final r = pruneConfirmed(['Caído'], ['Envenenado'], ['Caído']);
      expect(r.add, ['Envenenado']);
      expect(r.remove, ['Caído']);
    });
  });

  group('patch do mestre no jogador', () {
    test('só condições (sem resourceValues ou com mapa vazio) aplica sozinho', () {
      expect(isConditionsOnlyPatch({'conditions': ['Envenenado']}), isTrue);
      expect(isConditionsOnlyPatch({'conditions': [], 'resourceValues': {}}), isTrue);
    });

    test('com resourceValues ou sem lista de condições continua manual', () {
      expect(isConditionsOnlyPatch({'conditions': ['Cego'], 'resourceValues': {'PM': 2}}), isFalse);
      expect(isConditionsOnlyPatch({'resourceValues': {'PM': 2}}), isFalse);
      expect(isConditionsOnlyPatch({'conditions': 'Cego'}), isFalse);
    });

    test('aplicar manual ignora Vida e PV', () {
      expect(
        patchResourcesWithoutLife({'Vida': 1, 'PV': 2, ' pv ': 3, 'PM': 4, 'Energia': 5.0, 'Sanidade': 'x'}),
        {'PM': 4, 'Energia': 5},
      );
      expect(patchResourcesWithoutLife(null), isEmpty);
      expect(patchResourcesWithoutLife(['Vida']), isEmpty);
    });
  });

  group('Aba Sessão — condições do jogador', () {
    late AppState state;
    late Campaign campaign;

    setUp(() {
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      state = AppState();
      state.characters.add(Character(id: 'p1', name: 'Ana')..conditions = ['Cego']);
      campaign = Campaign(
        id: 'c1',
        name: 'Mesa',
        characterIds: ['p1'],
        linkedCharacters: [
          {
            'shareCode': 'ABC123',
            'status': 'approved',
            'snapshot': {'id': 'r1', 'name': 'Bia', 'conditions': ['Caído']},
          },
        ],
        initiative: [
          {'id': 'p1', 'name': 'Ana', 'type': 'player', 'value': 12, 'done': false},
          {'id': 'r1', 'name': 'Bia', 'type': 'player', 'value': 10, 'done': false},
          {'id': 'manual:1', 'name': 'Lobo', 'type': 'manual', 'value': 8, 'done': false},
        ],
      )..combatActive = true;
      state.campaigns.add(campaign);
    });

    Future<void> pump(WidgetTester tester, {bool tall = true}) async {
      // 2.15.0: a aba Sessão tem a rodada e a iniciativa numa lista só; tela
      // alta para todos os participantes caberem.
      if (tall) {
        tester.view.physicalSize = const Size(800, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
      }
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: MasterScreen()),
      ));
      await tester.pumpAndSettle();
      // 2.15.0: a SessionToolsScreen virou a aba Sessão do Mestre.
      final tab = find.descendant(of: find.byType(TabBar), matching: find.text('Sessão'));
      await tester.ensureVisible(tab);
      await tester.pumpAndSettle();
      await tester.tap(tab);
      await tester.pumpAndSettle();
    }

    testWidgets('seletor mostra presets e "Outra..." normaliza para o nome do preset', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('Adicionar condição a Lobo'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(SimpleDialog), matching: find.text('Envenenado')), findsOneWidget);
      await tester.ensureVisible(find.text('Outra...'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Outra...'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'envenenado');
      await tester.tap(find.text('Adicionar'));
      await tester.pumpAndSettle();
      expect(campaign.initiative.last['conditions'], ['Envenenado']);
    });

    testWidgets('jogador local: adicionar e remover vão para a ficha, sem mexer na vida', (tester) async {
      final ana = state.characters.first;
      final vidaAntes = Map.of(ana.resourceValues);
      await pump(tester);
      await tester.tap(find.byTooltip('Adicionar condição a Ana'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text('Envenenado')));
      await tester.pumpAndSettle();
      expect(ana.conditions, ['Cego', 'Envenenado']);
      expect(campaign.initiative[0].containsKey('conditions'), isFalse);
      expect(campaign.sessionLog.last, 'Ana ficou com Envenenado.');

      ana.conditions = ['Cego', 'Envenenado'];
      await tester.tap(find.widgetWithText(InputChip, 'Envenenado'));
      await tester.pumpAndSettle();
      expect(ana.conditions, ['Cego']);
      expect(campaign.sessionLog.last, 'Ana não está mais com Envenenado.');
      expect(ana.resourceValues, vidaAntes);
    });

    testWidgets('jogador remoto: a condição fica só na iniciativa (2.15.0: nada é enviado à ficha dele)', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('Adicionar condição a Bia'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text('Envenenado')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Não foi possível enviar'), findsNothing);
      expect(campaign.initiative[1]['conditions'], ['Envenenado']);
      expect(campaign.sessionLog.last, 'Bia ficou com Envenenado.');
      // O snapshot do jogador continua o que veio da nuvem.
      expect((campaign.linkedCharacters.first['snapshot'] as Map)['conditions'], ['Caído']);
    });

    testWidgets('jogador local mostra só a ficha; remoto mostra snapshot + pendências; tipo errado tolerado', (tester) async {
      // Valor antigo no item do jogador local é ignorado (a ficha manda).
      campaign.initiative[0]['conditions'] = ['cego', 'Envenenado'];
      campaign.initiative[1]['conditions'] = 'tipo errado';
      campaign.initiative[1]['conditionsRemoved'] = 3;
      await pump(tester);
      expect(find.widgetWithText(InputChip, 'Cego'), findsOneWidget);
      expect(find.widgetWithText(InputChip, 'cego'), findsNothing);
      expect(find.widgetWithText(InputChip, 'Envenenado'), findsNothing);
      // Bia (remota): 'Caído' do snapshot, mesmo com pendências de tipo errado.
      expect(find.widgetWithText(InputChip, 'Caído'), findsOneWidget);
    });

    testWidgets('remoto: adição pendente aparece na hora e remoção pendente esconde o chip do snapshot antigo', (tester) async {
      campaign.initiative[1]['conditions'] = ['Envenenado'];
      campaign.initiative[1]['conditionsRemoved'] = ['caído'];
      await pump(tester);
      expect(find.widgetWithText(InputChip, 'Envenenado'), findsOneWidget);
      expect(find.widgetWithText(InputChip, 'Caído'), findsNothing);
    });

    testWidgets('chip some quando o jogador remove na própria ficha', (tester) async {
      await pump(tester);
      expect(find.widgetWithText(InputChip, 'Cego'), findsOneWidget);
      expect(find.widgetWithText(InputChip, 'Caído'), findsOneWidget);

      // Local: o jogador tira 'Cego' da ficha.
      final ana = state.characters.first..conditions = [];
      await state.updateCharacter(ana);
      // Remoto: a sincronização traz o snapshot sem 'Caído'.
      campaign.linkedCharacters.first['snapshot'] = {'id': 'r1', 'name': 'Bia', 'conditions': <String>[]};
      await state.updateCampaign(campaign);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(InputChip, 'Cego'), findsNothing);
      expect(find.widgetWithText(InputChip, 'Caído'), findsNothing);
    });
  });
}
