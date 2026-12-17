// 1.3.85 — detector de arte das ações/itens mais completo (outras pastas de
// arte, reserva das habilidades e termos novos só pelo nome).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/utils/action_art.dart';

String? _art(ActionArtKind kind, String name, {String description = '', String category = ''}) {
  final path = ActionArtResolver.resolve(kind: kind, name: name, description: description, category: category);
  if (path == null) return null;
  return path.replaceFirst('assets/icons/', '').replaceFirst('.webp', '');
}

String? ability(String name, {String category = 'Habilidade', String description = ''}) =>
    _art(ActionArtKind.ability, name, category: category, description: description);
String? spell(String name, {String description = ''}) => _art(ActionArtKind.spell, name, category: 'Magia', description: description);
String? weapon(String name, {String description = ''}) => _art(ActionArtKind.weapon, name, description: description);
String? item(String name, {String category = 'Outro', String description = ''}) =>
    _art(ActionArtKind.item, name, category: category, description: description);

void main() {
  group('B1: caminhos de outras pastas', () {
    test('com "/" usa assets/icons/<subpasta>/; sem "/", a pasta das ações', () {
      expect(ActionArtResolver.path('skills/skill_investigation'), 'assets/icons/skills/skill_investigation.webp');
      expect(ActionArtResolver.path('resources/res_thirst'), 'assets/icons/resources/res_thirst.webp');
      expect(ActionArtResolver.path('sections/section_inventory'), 'assets/icons/sections/section_inventory.webp');
      expect(ActionArtResolver.path('spell_fire'), 'assets/icons/action/spell_fire.webp');
    });

    test('todo arquivo das tabelas novas existe em disco e está na lista', () {
      final reachable = <String>{
        for (final table in [
          ActionArtResolver.extraSpellTerms,
          ActionArtResolver.abilityExtraTerms,
          ActionArtResolver.extraWeaponTerms,
          ActionArtResolver.extraItemTerms,
        ])
          for (final (file, _) in table) file,
      };
      final known = {...ActionArtResolver.files, ...ActionArtResolver.otherFolderFiles};
      expect(known.containsAll(reachable), isTrue, reason: '${reachable.difference(known)}');
      for (final file in ActionArtResolver.otherFolderFiles) {
        expect(file, contains('/'));
        expect(File(ActionArtResolver.path(file)).existsSync(), isTrue, reason: file);
      }
      expect(ActionArtResolver.otherFolderFiles.toSet(), hasLength(ActionArtResolver.otherFolderFiles.length));
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final folder in ['skills', 'resources', 'sections']) {
        expect(pubspec, contains('    - assets/icons/$folder/\n'));
      }
    });
  });

  group('B2: reserva das habilidades', () {
    test('habilidade que não é Magia → ability_technique; Magia segue genérica; Passiva igual; magias iguais', () {
      expect(ability('Golpe Poderoso'), 'action/ability_technique');
      expect(ability('Golpe Poderoso', category: ''), 'action/ability_technique');
      expect(ability('Golpe Poderoso', category: 'Outro'), 'action/ability_technique');
      expect(ability('Golpe Poderoso', category: 'Técnica'), 'action/ability_technique');
      expect(ability('Golpe Poderoso', category: 'Magia'), 'action/spell_magic_generic');
      expect(ability('Golpe Poderoso', category: 'Passiva'), 'action/ability_passive');
      expect(spell('Golpe Poderoso'), 'action/spell_magic_generic');
      expect(_art(ActionArtKind.spell, 'Truque', category: 'Habilidade'), 'action/spell_magic_generic');
    });
  });

  group('B3: termos novos', () {
    test('habilidades', () {
      const cases = {
        'Leitura de Pistas': 'skills/skill_investigation',
        'Companheiro Animal': 'skills/skill_animal_handling',
        'Tiro Certeiro': 'skills/skill_aim',
        'Primeiros Socorros': 'skills/skill_medicine',
        'Oração': 'skills/skill_religion',
        'Fúria': 'resources/res_fury',
        'Entrevista': 'skills/skill_diplomacy',
        'Lábia': 'skills/skill_deception',
        'Esquiva': 'skills/skill_reflexes',
        'Corrida Selvagem': 'skills/skill_athletics',
        'Rugido': 'skills/skill_intimidation',
        'Plano de Fuga': 'skills/skill_stealth',
        'Ordem de Ataque': 'skills/skill_war',
        'Respiração': 'skills/skill_will',
        'Véu': 'skills/skill_mysticism',
      };
      for (final entry in cases.entries) {
        expect(ability(entry.key), entry.value, reason: entry.key);
      }
      // Só para habilidade que não é Magia.
      expect(ability('Leitura de Pistas', category: 'Magia'), 'action/spell_magic_generic');
      expect(spell('Oração'), 'action/spell_magic_generic');
      expect(ability('Tiro Certeiro', category: 'Passiva'), 'skills/skill_aim'); // 2.14.0: o nome vence a Passiva
    });

    test('magias (spell e ability)', () {
      const cases = {
        'Teletransporte': 'action/spell_portal',
        'Passo Nebuloso': 'action/spell_portal',
        'Contramágica': 'action/spell_dispel',
        'Cicatrização': 'action/spell_heal',
        'Eletrocussão': 'action/spell_lightning',
        'Hemofagia': 'action/spell_blood',
        'Amaldiçoar Arma': 'action/spell_curse',
        'Santuário': 'action/spell_shield',
        'Seta Infalível de Talude': 'action/spell_arcane',
        'Imagem Espelhada': 'action/spell_mind',
        'Marca do Caçador': 'action/spell_vision',
        'Orientação': 'action/spell_blessing',
        'Desintegrar': 'action/spell_death',
        'Queda Suave': 'action/spell_flight',
        'Arma Atroz': 'action/spell_enchanted_weapon',
      };
      for (final entry in cases.entries) {
        expect(spell(entry.key), entry.value, reason: entry.key);
        expect(ability(entry.key), entry.value, reason: '${entry.key} (habilidade)');
      }
      // Elementos continuam antes: "Resistência a Fogo" é fogo.
      expect(spell('Resistência a Fogo'), 'action/spell_fire');
      expect(spell('Resistência a Veneno'), 'action/spell_poison');
    });

    test('armas', () {
      const cases = {
        'Montante': 'action/item_sword',
        'Mangual': 'action/item_mace',
        'Estrela da Manhã': 'action/item_mace',
        'Azagaia': 'action/item_spear',
        'Glaive': 'action/item_spear',
        'Foice': 'action/item_axe',
        'Nunchaku': 'action/item_club',
        'Taco de beisebol': 'action/item_club',
        'Submetralhadora': 'action/item_shotgun',
        'Metralhadora': 'action/item_shotgun',
        'Picareta de Guerra': 'action/item_hammer',
        'Funda': 'action/item_bow',
        'Soqueira': 'action/ability_technique',
        'Manopla': 'action/ability_technique',
        'Chicote': 'skills/skill_intimidation',
      };
      for (final entry in cases.entries) {
        expect(weapon(entry.key), entry.value, reason: entry.key);
        expect(item(entry.key, category: 'Arma'), entry.value, reason: '${entry.key} (item Arma)');
      }
      // A descrição continua com as regras de antes (termos novos não valem nela).
      expect(weapon('Arma Velha', description: 'Um mangual pesado'), 'action/item_sword');
      expect(weapon('Arma Velha', description: 'Lança um dardo'), 'action/item_sword');
    });

    test('itens de "Outro"', () {
      const cases = {
        'Corda': 'skills/skill_athletics',
        'Lupa': 'skills/skill_investigation',
        'Luneta': 'skills/skill_perception',
        'Celular': 'skills/skill_technology',
        'Baralho': 'skills/skill_gambling',
        'Kit de primeiros socorros': 'skills/skill_medicine',
        'Ferramentas de ladrão': 'skills/skill_thievery',
        'Rações': 'action/item_food',
        'Cantil': 'resources/res_thirst',
        'Corrente': 'action/spell_bind',
        'Vela': 'action/item_torch',
        'Mochila': 'sections/section_inventory',
        'Símbolo sagrado': 'skills/skill_religion',
        'Foco arcano': 'action/spell_arcane',
        'Kit de disfarce': 'skills/skill_deception',
        'Pé de cabra': 'action/item_tool',
        'Espelho': 'action/spell_vision',
        'Alaúde': 'skills/skill_performance',
        'Pedra preciosa': 'action/item_accessory',
        'Dados': 'skills/skill_generic',
        'Óleo': 'action/item_potion',
      };
      for (final entry in cases.entries) {
        expect(item(entry.key), entry.value, reason: entry.key);
        expect(item(entry.key, category: ''), entry.value, reason: '${entry.key} (sem categoria)');
      }
      // Só pelo NOME.
      expect(item('Estatueta velha', description: 'Uma corda e uma lupa'), isNull);
      // Categorias com ícone próprio não mudam.
      expect(item('Corda', category: 'Ferramenta'), 'action/item_tool');
      expect(item('Vela', category: 'Consumível'), 'action/item_potion');
      // Frase antes de itemTerms; o resto de itemTerms igual.
      expect(item('Ferramenta de ferreiro'), 'action/item_tool');
      expect(item('Chave'), 'action/item_tool');
    });

    test('sem falso positivo por pedaço de palavra', () {
      expect(ability('Tirolesa'), 'action/ability_technique');
      expect(ability('Tiros Rápidos'), 'skills/skill_aim');
      expect(weapon('Tacada'), 'action/item_sword');
      expect(item('Tacada'), isNull);
      expect(item('Velocidade'), isNull);
      expect(item('Velas'), isNull);
      expect(item('Dado'), isNull);
      expect(item('Dadosos'), isNull);
      expect(weapon('Fundação'), 'action/item_sword');
      expect(item('Liras'), isNull);
      expect(spell('Setas Mágicas'), 'action/spell_arcane');
      expect(spell('Assetado'), 'action/spell_magic_generic');
      expect(ability('Despista'), 'action/ability_technique');
    });
  });

  test('todo caminho devolvido existe em disco (amostra ampla)', () {
    const names = [
      'Golpe Poderoso', 'Leitura de Pistas', 'Tiro Certeiro', 'Fúria', 'Teletransporte', 'Chicote', 'Corda', 'Mochila',
      'Cantil', 'Dados', 'Ferramentas de ladrão', 'Montante', 'Bola de Fogo', 'Espada Longa', 'Poção de Cura', 'Vela',
      'Celular', 'Oração', 'Santuário', 'Kit médico', 'Gazua', 'Incenso', 'Componentes', 'Gancho', 'Bolsa', 'Odre',
      'Algema', 'Binóculo', 'Rádio', 'Gema', 'Cartas', 'Hidromel', 'Bandagens', 'Herbalismo', 'Relicário', 'Cadeado',
    ];
    const categories = ['', 'Magia', 'Habilidade', 'Técnica', 'Passiva', 'Outro', 'Arma', 'Armadura', 'Consumível', 'Munição', 'Acessório', 'Ferramenta'];
    for (final kind in ActionArtKind.values) {
      for (final category in categories) {
        for (final name in names) {
          final path = ActionArtResolver.resolve(kind: kind, name: name, category: category);
          if (path != null) expect(File(path).existsSync(), isTrue, reason: '$kind $category $name → $path');
        }
      }
    }
  });
}
