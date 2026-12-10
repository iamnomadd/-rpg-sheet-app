import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/screens/character/character_sprites.dart';

const _poses = ['incapacitated', 'critical', 'agony', 'normal'];

const _defaultSprites = {
  'incapacitated': 'assets/character2d/incapacitated.png',
  'critical': 'assets/character2d/critical.png',
  'agony': 'assets/character2d/agony.png',
  'normal': 'assets/character2d/normal.png',
};

/// Tabela esperada tema × pose → sprite. Deve ficar idêntica entre a lógica
/// antiga (ternários) e a nova (mapa).
const _expected = <String, Map<String, String>>{
  'classic': _defaultSprites,
  // 2.3.0: capitão pirata (os pirate_skeleton_*.png e pirate_*.webp ficam sem uso).
  'parchment': {
    'incapacitated': 'assets/character2d/pirate_captain_incapacitated.png',
    'critical': 'assets/character2d/pirate_captain_critical.png',
    'agony': 'assets/character2d/pirate_captain_agony.png',
    'normal': 'assets/character2d/pirate_captain_normal.png',
  },
  // 2.3.0: cavaleiro (arte pintada).
  'medieval': {
    'incapacitated': 'assets/character2d/knight_incapacitated.png',
    'critical': 'assets/character2d/knight_critical.png',
    'agony': 'assets/character2d/knight_agony.png',
    'normal': 'assets/character2d/knight_normal.png',
  },
  // 2.1.0: o Arcano ganhou o mago (arte pintada).
  'arcane': {
    'incapacitated': 'assets/character2d/arcane_incapacitated.png',
    'critical': 'assets/character2d/arcane_critical.png',
    'agony': 'assets/character2d/arcane_agony.png',
    'normal': 'assets/character2d/arcane_normal.png',
  },
  // 2.3.0: vampiro pintado (os vampiric_*.png ficam sem uso).
  'vampire': {
    'incapacitated': 'assets/character2d/vampire_painted_incapacitated.png',
    'critical': 'assets/character2d/vampire_painted_critical.png',
    'agony': 'assets/character2d/vampire_painted_agony.png',
    'normal': 'assets/character2d/vampire_painted_normal.png',
  },
  'forest': _defaultSprites,
  // 2.8.0: lobisomem prateado (arte pintada).
  'ocean': {
    'incapacitated': 'assets/character2d/werewolf_silver_incapacitated.png',
    'critical': 'assets/character2d/werewolf_silver_critical.png',
    'agony': 'assets/character2d/werewolf_silver_agony.png',
    'normal': 'assets/character2d/werewolf_silver_normal.png',
  },
  // 2.3.0: mercenário cyber (os cyberpunk_*.png ficam sem uso).
  'cyberpunk': {
    'incapacitated': 'assets/character2d/cyber_merc_incapacitated.png',
    'critical': 'assets/character2d/cyber_merc_critical.png',
    'agony': 'assets/character2d/cyber_merc_agony.png',
    'normal': 'assets/character2d/cyber_merc_normal.png',
  },
  // 2.3.0: demônio infernal (arte pintada).
  'infernal': {
    'incapacitated': 'assets/character2d/infernal_demon_incapacitated.png',
    'critical': 'assets/character2d/infernal_demon_critical.png',
    'agony': 'assets/character2d/infernal_demon_agony.png',
    'normal': 'assets/character2d/infernal_demon_normal.png',
  },
  'ice': _defaultSprites,
  'tema-desconhecido': _defaultSprites,
};

String _pose(int life, int lifeMax, {bool negative = false}) =>
    characterPoseFor(life: life, lifeMax: lifeMax, hasNegativeStatus: negative);

void main() {
  group('pose por vida', () {
    test('vida <= 0 é incapacitado', () {
      expect(_pose(0, 100), 'incapacitated');
      expect(_pose(0, 100, negative: true), 'incapacitated');
      expect(_pose(-5, 100), 'incapacitated');
      expect(_pose(0, 0), 'incapacitated');
    });

    // 2.3.0: pose em terços (pedido): vida × 3 <= máximo é crítico; vida × 3
    // <= máximo × 2 é agony ("ferido").
    test('até 1/3 do máximo é crítico', () {
      expect(_pose(1, 100), 'critical');
      expect(_pose(33, 100), 'critical');
      expect(_pose(3, 10), 'critical');
      expect(_pose(33, 100, negative: true), 'critical');
    });

    test('acima de 1/3 e até 2/3 do máximo é agony', () {
      expect(_pose(34, 100), 'agony');
      expect(_pose(66, 100), 'agony');
      expect(_pose(4, 10), 'agony');
      expect(_pose(6, 10), 'agony');
    });

    test('acima de 2/3 é normal, ou agony com status negativo', () {
      expect(_pose(67, 100), 'normal');
      expect(_pose(67, 100, negative: true), 'agony');
      expect(_pose(7, 10), 'normal');
      expect(_pose(100, 100), 'normal');
      expect(_pose(100, 100, negative: true), 'agony');
    });

    test('máximo 30: 30 a 21 normal, 20 a 11 ferido, 10 a 1 crítico, 0 incapacitado (bordas 20/30 e 10/30)', () {
      for (var life = 30; life >= 21; life--) {
        expect(_pose(life, 30), 'normal', reason: '$life/30');
      }
      for (var life = 20; life >= 11; life--) {
        expect(_pose(life, 30), 'agony', reason: '$life/30');
      }
      for (var life = 10; life >= 1; life--) {
        expect(_pose(life, 30), 'critical', reason: '$life/30');
      }
      expect(_pose(0, 30), 'incapacitated');
      expect(_pose(21, 30), 'normal');
      expect(_pose(20, 30), 'agony');
      expect(_pose(11, 30), 'agony');
      expect(_pose(10, 30), 'critical');
    });

    test('máximo 10: 7 normal, 6 ferido, 3 crítico', () {
      expect(_pose(7, 10), 'normal');
      expect(_pose(6, 10), 'agony');
      expect(_pose(3, 10), 'critical');
    });

    test('characterLifePose segue só a vida (sem condição)', () {
      expect(characterLifePose(life: 20, lifeMax: 30), 'agony');
      expect(characterLifePose(life: 10, lifeMax: 30), 'critical');
      expect(characterLifePose(life: 21, lifeMax: 30), 'normal');
      expect(characterLifePose(life: 0, lifeMax: 30), 'incapacitated');
      expect(characterLifePose(life: 5, lifeMax: 0), 'normal');
    });

    test('vida acima do máximo é tratada como 100%', () {
      expect(_pose(150, 100), 'normal');
    });

    test('sem vida máxima a razão é 1.0', () {
      expect(_pose(10, 0), 'normal');
      expect(_pose(10, 0, negative: true), 'agony');
    });
  });

  group('sprite por tema', () {
    test('a tabela cobre os 10 temas e um tema desconhecido', () {
      expect(_expected.keys, hasLength(11));
    });

    for (final theme in _expected.entries) {
      test('tema ${theme.key}', () {
        for (final pose in _poses) {
          expect(characterSpritePath(themeId: theme.key, pose: pose), theme.value[pose], reason: '${theme.key}/$pose');
        }
      });
    }

    test('temas padrão usam critical.png no crítico', () {
      expect(characterSpritePath(themeId: 'classic', pose: 'critical'), 'assets/character2d/critical.png');
    });

    test('sprites padrão são PNG de 180×278', () {
      for (final name in ['normal', 'agony', 'critical', 'incapacitated']) {
        final file = File('assets/character2d/$name.png');
        expect(file.existsSync(), isTrue, reason: name);
        final bytes = file.readAsBytesSync();
        expect(bytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47], reason: '$name: assinatura PNG');
        int readUint32(int offset) =>
            (bytes[offset] << 24) | (bytes[offset + 1] << 16) | (bytes[offset + 2] << 8) | bytes[offset + 3];
        expect(readUint32(16), 180, reason: '$name: largura');
        expect(readUint32(20), 278, reason: '$name: altura');
      }
    });

    test('todos os sprites esperados existem em disco', () {
      final paths = _expected.values.expand((m) => m.values).toSet();
      for (final path in paths) {
        expect(File(path).existsSync(), isTrue, reason: path);
      }
    });

    test('Pirata, Cyberpunk, Vampírico, Arcano, Medieval e Infernal (2.3.0) usam sprite próprio', () {
      final special = _expected.keys.where(characterUsesSpecialSprite).toSet();
      // 2.8.0: + Lobo Prata ('ocean').
      expect(special, {'parchment', 'cyberpunk', 'vampire', 'arcane', 'medieval', 'infernal', 'ocean'});
    });

    // 2.7.0: o pubspec lista um a um só os sprites em uso (os antigos ficam
    // fora do pacote do app).
    test('pubspec.yaml declara os sprites em uso de assets/character2d/', () {
      final pubspec = File('pubspec.yaml').readAsLinesSync().map((l) => l.trim()).toList();
      for (final preset in _expected.keys) {
        for (final pose in _poses) {
          expect(pubspec, contains('- ${characterSpritePath(themeId: preset, pose: pose)}'), reason: '$preset/$pose');
        }
      }
    });
  });

  group('2.3.0: personagens pintados novos', () {
    const themes = {
      'medieval': 'knight',
      'vampire': 'vampire_painted',
      'parchment': 'pirate_captain',
      'cyberpunk': 'cyber_merc',
      'infernal': 'infernal_demon',
    };
    for (final entry in themes.entries) {
      test('${entry.key}: as 4 poses em ${entry.value}_*.png e estilo painted', () {
        for (final pose in _poses) {
          final path = characterSpritePath(themeId: entry.key, pose: pose);
          expect(path, 'assets/character2d/${entry.value}_$pose.png', reason: pose);
          expect(File(path).existsSync(), isTrue, reason: path);
        }
        expect(characterArtStyleFor(entry.key), CharacterArtStyle.painted);
      });
    }

    test("'arcane' continua igual (arcane_*.png, painted); o padrão continua pixel", () {
      for (final pose in _poses) {
        expect(characterSpritePath(themeId: 'arcane', pose: pose), 'assets/character2d/arcane_$pose.png');
      }
      expect(characterArtStyleFor('arcane'), CharacterArtStyle.painted);
      // 2.8.0: 'ocean' (Lobo Prata) passou a painted.
      for (final theme in ['classic', 'forest', 'ice', 'abyss', 'tema-desconhecido']) {
        expect(characterArtStyleFor(theme), CharacterArtStyle.pixel, reason: theme);
      }
    });
  });
}
