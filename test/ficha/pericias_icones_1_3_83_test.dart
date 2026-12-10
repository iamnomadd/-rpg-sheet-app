// 1.3.83 — ícones ilustrados nas perícias, com detector por nome.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_skill_art.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 2.9.0: os ícones são decodificados no tamanho exibido (ResizeImage sobre o
// AssetImage).
AssetImage _assetImage(ImageProvider p) => (p is ResizeImage ? p.imageProvider : p) as AssetImage;

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({'auto_sync': false});
  final state = AppState();
  await state.load();
  return state;
}

void main() {
  test('perícias dos sistemas padrão: ícone certo e nenhuma no genérico', () async {
    final state = await _state();
    const expected = {
      // D&D 5e
      'Acrobacia': 'skill_acrobatics', 'Arcanismo': 'skill_mysticism', 'Atletismo': 'skill_athletics', 'Atuação': 'skill_performance',
      'Enganação': 'skill_deception', 'Furtividade': 'skill_stealth', 'História': 'skill_knowledge', 'Intimidação': 'skill_intimidation',
      'Intuição': 'skill_insight', 'Investigação': 'skill_investigation', 'Lidar com Animais': 'skill_animal_handling', 'Medicina': 'skill_medicine',
      'Natureza': 'skill_nature', 'Percepção': 'skill_perception', 'Persuasão': 'skill_diplomacy', 'Prestidigitação': 'skill_thievery',
      'Religião': 'skill_religion', 'Sobrevivência': 'skill_survival',
      // Tormenta20
      'Adestramento': 'skill_animal_handling', 'Cavalgar': 'skill_riding', 'Conhecimento': 'skill_knowledge', 'Cura': 'skill_medicine',
      'Diplomacia': 'skill_diplomacy', 'Fortitude': 'skill_fortitude', 'Guerra': 'skill_war', 'Iniciativa': 'skill_initiative',
      'Jogatina': 'skill_gambling', 'Ladinagem': 'skill_thievery', 'Luta': 'skill_fight', 'Misticismo': 'skill_mysticism',
      'Nobreza': 'skill_nobility', 'Ofício': 'skill_craft', 'Pilotagem': 'skill_piloting', 'Pontaria': 'skill_aim',
      'Reflexos': 'skill_reflexes', 'Vontade': 'skill_will',
      // Ordem Paranormal
      'Artes': 'skill_performance', 'Atualidades': 'skill_current_events', 'Ciências': 'skill_science', 'Crime': 'skill_thievery',
      'Ocultismo': 'skill_mysticism', 'Profissão': 'skill_craft', 'Tática': 'skill_war', 'Tecnologia': 'skill_technology',
    };
    for (final entry in expected.entries) {
      expect(abyssSkillKind(entry.key), entry.value, reason: entry.key);
    }
    for (final id in ['dnd5e', 'tormenta20', 'ordem_paranormal']) {
      final skills = state.systems.firstWhere((s) => s.id == id).skills;
      expect(skills, isNotEmpty, reason: id);
      for (final skill in skills) {
        expect(abyssSkillKind(skill), isNot(abyssSkillGeneric), reason: '$id: $skill');
        expect(expected.containsKey(skill), isTrue, reason: '$id: $skill está na tabela do teste');
      }
    }
  });

  test('grupos, variantes e o genérico; nunca por pedaço de palavra', () {
    const cases = {
      'Arcana': 'skill_mysticism', 'Occultism': 'skill_mysticism',
      'Animal Handling': 'skill_animal_handling', 'Adestrar': 'skill_animal_handling',
      'Primeiros Socorros': 'skill_medicine', 'Medicine': 'skill_medicine',
      'Sleight of Hand': 'skill_thievery', 'Persuasion': 'skill_diplomacy',
      'Sentir Motivação': 'skill_insight', 'Jogos de Azar': 'skill_gambling',
      'Arte': 'skill_performance', 'Blefe': 'skill_deception', 'Briga': 'skill_fight',
      'Etiqueta': 'skill_nobility', 'Montaria': 'skill_riding', 'Condução': 'skill_piloting',
      'Ciência': 'skill_science', 'Acrobacias': 'skill_acrobatics', 'History': 'skill_knowledge',
      '  furtividade  ': 'skill_stealth',
      // Pedaço de palavra não conta.
      'Curandeirismo': 'skill_generic', 'Artesanato': 'skill_generic', 'Lutador': 'skill_generic',
      'Crimes': 'skill_generic', 'Ciencialismo': 'skill_generic',
      'Hacking': 'skill_generic', '': 'skill_generic',
    };
    for (final entry in cases.entries) {
      expect(abyssSkillKind(entry.key), entry.value, reason: entry.key);
    }
    expect(abyssSkillArt('Furtividade'), 'assets/icons/skills/skill_stealth.webp');
  });

  test('os 34 assets existem e a pasta está no pubspec', () {
    final files = {for (final (file, _) in abyssSkillRules) file, abyssSkillGeneric};
    expect(files, hasLength(34));
    for (final file in files) {
      expect(File('$abyssSkillArtFolder$file.webp').existsSync(), isTrue, reason: file);
    }
    final onDisk = Directory('assets/icons/skills').listSync().map((f) => f.uri.pathSegments.last).toSet();
    expect(onDisk, {for (final f in files) '$f.webp'});
    expect(File('pubspec.yaml').readAsStringSync(), contains('    - assets/icons/skills/\n'));
  });

  Future<AppState> pumpSkills(WidgetTester tester, {double width = 800, double textScale = 1.0}) async {
    tester.view.physicalSize = Size(width, 3000);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final state = await _state();
    state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'dnd5e', skills: ['Furtividade']));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    final tab = find.ancestor(of: find.descendant(of: find.byType(AbyssTabCell), matching: find.text('Perícias')), matching: find.byType(AbyssTabCell)).first;
    final position = tester.state<ScrollableState>(find.ancestor(of: tab, matching: find.byType(Scrollable)).first).position;
    final rect = tester.getRect(tab);
    position.jumpTo((position.pixels + rect.center.dx - width / 2).clamp(0.0, position.maxScrollExtent));
    await tester.pump();
    await tester.tap(tab);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return state;
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('aba Perícias: SkillArtIcon (32 px, sem tint) em Treinadas e Outras, sem Icons.psychology e sem mudar a altura', (tester) async {
    final state = await pumpSkills(tester);
    final skills = state.systems.firstWhere((s) => s.id == 'dnd5e').skills;
    expect(find.text('Treinadas'), findsOneWidget);
    expect(find.text('Outras'), findsOneWidget);
    expect(find.byIcon(Icons.psychology), findsNothing);
    for (final skill in ['Furtividade', 'Acrobacia', 'Sobrevivência']) {
      final art = find.byKey(ValueKey('skill-art-$skill'));
      await tester.ensureVisible(art);
      expect(art, findsOneWidget, reason: skill);
      final image = tester.widget<Image>(art);
      expect(_assetImage(image.image).assetName, abyssSkillArt(skill));
      expect(image.color, isNull);
      expect(image.fit, BoxFit.contain);
      expect(image.filterQuality, FilterQuality.medium);
      expect(tester.getSize(art), const Size(32, 32));
    }
    expect(find.byType(SkillArtIcon), findsNWidgets(skills.length));
    // Mesma altura do item com o Icon de antes.
    final tile = find.ancestor(of: find.byKey(const ValueKey('skill-art-Acrobacia')), matching: find.byType(ListTile)).first;
    final height = tester.getSize(tile).height;
    final ref = tester.widget<ListTile>(tile);
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme('abyss', false),
      home: Scaffold(body: Card(child: ListTile(leading: const Icon(Icons.psychology), title: ref.title, subtitle: ref.subtitle, trailing: Checkbox(value: false, onChanged: (_) {})))),
    ));
    expect(tester.getSize(find.byType(ListTile)).height, height);
    await finish(tester);
  });

  testWidgets('aba Perícias: o toque continua rolando a perícia e o checkbox continua marcando', (tester) async {
    final state = await pumpSkills(tester);
    final tile = find.ancestor(of: find.byKey(const ValueKey('skill-art-Acrobacia')), matching: find.byType(ListTile)).first;
    await tester.ensureVisible(tile);
    await tester.tap(find.descendant(of: tile, matching: find.byType(Checkbox)));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(state.characters.single.skills, contains('Acrobacia'));
    await finish(tester);
  });

  for (final scale in [1.15, 2.0]) {
    testWidgets('aba Perícias com texto $scale em 320 px: sem estouro', (tester) async {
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
      await pumpSkills(tester, width: 320, textScale: scale);
      expect(find.byType(SkillArtIcon), findsWidgets);
      await finish(tester);
      FlutterError.onError = previous;
      expect(overflows.where((o) => o.contains('character_skills_sections_tab.dart')), isEmpty);
    });
  }
}
