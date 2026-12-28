// 2.18.0+240 — Bloco 3, renomear no editor de sistema: tudo de uma vez
// (trocar dois nomes não perde valores), sobra de item excluído, recursos em
// habilidades/itens/árvore, item com custo sem recurso (= Energia), fichas de
// NPC (a ilegível é pulada) e sistema usado por NPC que não pode ser excluído.
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/system_renames.dart';
import 'package:shared_preferences/shared_preferences.dart';

RpgSystem _system({List<String>? attributes, List<String>? resources, List<String>? sections, List<String>? skills}) => RpgSystem(
      id: 'sys',
      name: 'Sistema',
      attributes: attributes ?? ['FOR', 'DES'],
      resources: resources ?? ['Vida', 'Energia'],
      sections: sections ?? ['História', 'Notas'],
      skills: skills ?? ['Furtividade', 'Atletismo'],
    );

Character _sheet() => Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'sys',
      attributes: {'FOR': 3, 'DES': 5},
      resourceValues: {'Vida': 8, 'Energia': 2},
      resourceMaxValues: {'Vida': 10, 'Energia': 4},
      sectionNotes: {'História': 'h', 'Notas': 'n'},
      skills: ['Furtividade'],
      abilityDetails: {
        'Golpe': {'cost': 2, 'resource': 'Energia'},
        'Sopro': {'cost': 3}, // com custo e sem recurso: Energia
        'Passiva': {'cost': 0},
      },
      inventoryDetails: {
        'Poção': {'category': 'Consumível', 'effectResource': 'Vida', 'effectValue': 5},
        'Varinha': {'cost': 1, 'resource': ''},
      },
      skillTree: [
        {'id': 'n1', 'reqAttribute': 'FOR', 'ability': {'cost': 1, 'resource': 'Energia'}, 'statBonus': {'resource': 'Vida', 'perRank': 2}},
      ],
    );

Future<AppState> _state({List<Character> characters = const [], List<Campaign> campaigns = const []}) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false});
  final state = AppState();
  await state.load();
  state.systems.add(_system());
  state.characters.addAll(characters);
  state.campaigns.addAll(campaigns);
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('trocar dois nomes entre si não perde valores (atributos, recursos, seções, perícias, reqAttribute)', () async {
    final state = await _state(characters: [_sheet()]);
    await state.updateSystem(
      _system(attributes: ['DES', 'FOR'], resources: ['Energia', 'Vida'], sections: ['Notas', 'História'], skills: ['Atletismo', 'Furtividade']),
      attributeRenames: {'FOR': 'DES', 'DES': 'FOR'},
      resourceRenames: {'Vida': 'Energia', 'Energia': 'Vida'},
      sectionRenames: {'História': 'Notas', 'Notas': 'História'},
      skillRenames: {'Furtividade': 'Atletismo', 'Atletismo': 'Furtividade'},
    );
    final c = state.characters.single;
    expect(c.attributes, {'DES': 3, 'FOR': 5});
    expect(c.resourceValues, {'Energia': 8, 'Vida': 2});
    expect(c.resourceMaxValues, {'Energia': 10, 'Vida': 4});
    expect(c.sectionNotes, {'Notas': 'h', 'História': 'n'});
    expect(c.skills, ['Atletismo']);
    expect(c.skillTree.single['reqAttribute'], 'DES');
    expect(c.abilityDetails['Golpe']!['resource'], 'Vida');
    expect((c.skillTree.single['statBonus'] as Map)['resource'], 'Energia');
  });

  test('nome novo que já existe como sobra de um item excluído: vale o valor do item renomeado', () {
    final c = _sheet()..resourceValues['Mana'] = 99;
    applySystemToSheet(c, _system(resources: ['Vida', 'Mana']), resourceRenames: {'Energia': 'Mana'});
    expect(c.resourceValues['Mana'], 2);
    expect(c.resourceValues.containsKey('Energia'), isFalse);
    expect(renameKeysAtOnce({'A': 1, 'B': 2}, {'A': 'B'}), {'B': 1});
  });

  test('recurso renomeado em habilidades, itens (custo e efeito) e nós da árvore; custo sem recurso conta como Energia', () {
    final c = applySystemToSheet(_sheet(), _system(resources: ['PV', 'Mana']), resourceRenames: {'Vida': 'PV', 'Energia': 'Mana'});
    expect(c.abilityDetails['Golpe']!['resource'], 'Mana');
    expect(c.abilityDetails['Sopro']!['resource'], 'Mana', reason: 'custo sem recurso = Energia');
    expect(c.abilityDetails['Passiva']!.containsKey('resource'), isFalse, reason: 'sem custo, nada muda');
    expect(c.inventoryDetails['Poção']!['effectResource'], 'PV');
    expect(c.inventoryDetails['Varinha']!['resource'], 'Mana');
    expect((c.skillTree.single['ability'] as Map)['resource'], 'Mana');
    expect((c.skillTree.single['statBonus'] as Map)['resource'], 'PV');
    // Renomear outro recurso não mexe no custo sem recurso.
    final other = applySystemToSheet(_sheet(), _system(resources: ['PV', 'Energia']), resourceRenames: {'Vida': 'PV'});
    expect(other.abilityDetails['Sopro']!.containsKey('resource'), isFalse);
  });

  test('fichas de NPC das campanhas seguem as mesmas regras; a ilegível é pulada sem quebrar as outras', () async {
    final npc = _sheet().toJson()..['id'] = 'npc1';
    final broken = {'id': 'npc2', 'systemId': 'sys', 'attributes': 'isto não é um mapa', 'extra': 1};
    final otherSystem = (_sheet().toJson()..['id'] = 'npc3')..['systemId'] = 'outro';
    final campaign = Campaign(id: 'k', name: 'Campanha', npcSheets: [npc, broken, otherSystem]);
    final state = await _state(campaigns: [campaign]);
    await state.updateSystem(_system(resources: ['PV', 'Energia']), resourceRenames: {'Vida': 'PV'});
    final sheets = state.campaigns.single.npcSheets;
    expect((sheets[0]['resourceValues'] as Map)['PV'], 8);
    expect((sheets[0]['resourceValues'] as Map).containsKey('Vida'), isFalse);
    expect(sheets[1], broken, reason: 'ilegível: fica como está');
    expect((sheets[2]['resourceValues'] as Map)['Vida'], 8, reason: 'outro sistema: não muda');
    expect(state.campaigns.single.updatedAt, isNotNull);
  });

  test('sistema usado por uma ficha de NPC não pode ser excluído', () async {
    final campaign = Campaign(id: 'k', name: 'Campanha', npcSheets: [_sheet().toJson()..['id'] = 'npc1']);
    final state = await _state(campaigns: [campaign]);
    expect(await state.deleteSystem('sys'), isFalse);
    expect(state.systems.any((s) => s.id == 'sys'), isTrue);
    state.campaigns.single.npcSheets.clear();
    expect(await state.deleteSystem('sys'), isTrue);
  });
}
