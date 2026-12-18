// 2.14.0+235 — silhuetas na árvore de habilidades (detector único), palavras
// de RPG em português no detector, −/+ circulares no Nível, animação "Surgir"
// das janelas, cores de aviso e sucesso por tema, tela de carregamento única e
// troca de filtro com a lista saindo como carta.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/utils/action_art.dart';
import 'package:rpg_sheet_app/utils/skill_silhouette.dart';
import 'package:rpg_sheet_app/widgets/filter_swap.dart';
import 'package:rpg_sheet_app/widgets/grimorio_notice.dart';
import 'package:rpg_sheet_app/widgets/surge_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Arte escolhida para uma habilidade (sem a pasta e sem a extensão).
String _art(String name, {String category = 'Habilidade', String description = ''}) =>
    ActionArtResolver.resolveFile(kind: ActionArtKind.ability, name: name, category: category, description: description) ?? 'nenhuma';

late AppState _state;

Future<void> _pumpSheet(WidgetTester tester, {required bool reduce}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': reduce, 'theme_id': 'abyss'});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força'], resources: ['Vida'], sections: ['História']));
  _state.characters.add(Character(
    id: 'p1',
    name: 'Aaron',
    systemId: 'sys',
    attributes: {'Força': 2},
    resourceValues: {'Vida': 10},
    resourceMaxValues: {'Vida': 10},
    inventory: ['Espada', 'Corda'],
    inventoryDetails: {
      'Espada': {'category': 'Arma'},
      'Corda': {'category': 'Outro'},
    },
  ));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.tap(find.text('Inventário').first);
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('1) silhuetas na árvore', () {
    test('os 51 arquivos existem e estão no pubspec', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final files = Directory('assets/skill_silhouettes').listSync().whereType<File>().where((f) => f.path.endsWith('.png')).map((f) => f.uri.pathSegments.last.replaceAll('.png', '')).toSet();
      expect(files, hasLength(51));
      expect(files, skillSilhouetteFiles);
      for (final name in files) {
        expect(pubspec, contains('    - assets/skill_silhouettes/$name.png'), reason: name);
      }
    });

    testWidgets('pintada com srcIn na cor pedida e no tamanho do ícone', (tester) async {
      await tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: Center(child: SkillSilhouette(path: 'assets/skill_silhouettes/spell_fire.png', size: 28, color: Color(0xFF3DBE7A)))));
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.color, const Color(0xFF3DBE7A));
      expect(image.colorBlendMode, BlendMode.srcIn);
      expect(image.width, 28);
      expect(image.height, 28);
    });

    test('a silhueta é a da arte escolhida pelo ActionArt (mesmo nome de arquivo)', () {
      expect(skillSilhouetteForArt('skills/skill_aim'), 'assets/skill_silhouettes/skill_aim.png');
      expect(skillSilhouetteForArt('spell_fire'), 'assets/skill_silhouettes/spell_fire.png');
      expect(skillSilhouetteForArt('item_sword'), 'assets/skill_silhouettes/ability_technique.png');
      expect(skillSilhouettePath({'name': 'Bola de Fogo'}), 'assets/skill_silhouettes/spell_fire.png');
      expect(skillSilhouettePath({'name': 'Golpe Duplo'}), 'assets/skill_silhouettes/ability_technique.png');
      expect(skillSilhouettePath({'name': 'Nó', 'description': 'Envolve o alvo em chamas.'}), 'assets/skill_silhouettes/spell_fire.png');
    });

    test('nó do card e carta de detalhe usam a silhueta; skillNodeSilhouette saiu', () {
      expect(File('lib/screens/character/skill_tree_node_card.dart').readAsStringSync(), contains('SkillSilhouette('));
      expect(File('lib/screens/character/skill_tree_dialogs.dart').readAsStringSync(), contains('SkillSilhouette(path: skillSilhouettePath(node)'));
      expect(File('lib/screens/character/skill_tree_layout.dart').readAsStringSync(), isNot(contains('skillNodeSilhouette')));
    });
  });

  group('3) detector: nome → categoria → descrição', () {
    test('o nome vence a categoria (inclusive Passiva) e a categoria vence a descrição', () {
      expect(_art('Pele de Fogo', category: 'Passiva'), 'spell_fire');
      expect(_art('Golpe Duplo', category: 'Passiva', description: 'Envolve o alvo em chamas.'), 'ability_passive');
      expect(_art('Golpe Duplo', category: 'Técnica', description: 'Envolve o alvo em chamas.'), 'ability_technique');
      expect(_art('Golpe Duplo', description: 'Envolve o alvo em chamas.'), 'spell_fire');
    });

    test('palavras de RPG em português, com plural e gênero', () {
      expect(_art('Escudos Sagrados'), 'spell_shield');
      expect(_art('Sombras Vivas'), 'spell_shadow');
      expect(_art('Aura Sombria'), 'spell_shadow');
      expect(_art('Toque Sombrio'), 'spell_shadow');
      expect(_art('Sopro Gélido'), 'spell_ice');
      expect(_art('Mira Certeira'), 'skills/skill_aim');
      expect(_art('Presságio'), isNot('spell_time'));
      expect(_art('Mar Revolto'), 'spell_water');
    });

    // Relatório do item 3 (vai para a descrição do PR): arte escolhida para
    // habilidades de exemplo e quais caíram na reserva.
    test('relatório: arte escolhida e reservas', () {
      const examples = [
        'Curativo', 'Escudos Sagrados', 'Sombras Vivas', 'Aura Sombria', 'Toque Sombrio', 'Queimadura', 'Tempestade', 'Peçonha',
        'Terremoto', 'Areia Movediça', 'Muralha de Pedra', 'Raiz Viva', 'Forma Selvagem', 'Paralisar', 'Bênção da Aurora', 'Maldição',
        'Invocar Lobo', 'Brilho Lunar', 'Sopro Gélido', 'Ventania', 'Regeneração', 'Sono Profundo', 'Terror', 'Canção de Batalha',
        'Grito de Guerra', 'Mar Revolto', 'Guarda Alta', 'Postura Defensiva', 'Bloqueio', 'Barreira', 'Fúria Selvagem', 'Frenesi',
        'Pontaria', 'Mira Certeira', 'Esconderijo', 'Emboscada', 'Acrobacia', 'Investida', 'Diplomacia', 'Enganar', 'Rastrear Presa',
        'Estratégia de Guerra', 'Força de Vontade', 'Meditação', 'Conhecimento Oculto', 'Devoção', 'Reflexos Rápidos', 'Desviar',
        'Contra-ataque', 'Montaria', 'Medicina de Campo', 'Presságio',
        'Golpe Duplo', 'CABEÇADA', 'Agarrão', 'Pistola Dupla', 'Ataque Furioso', 'Corte Profundo', 'Golpe Mortal', 'Procura', 'Talento',
        'Economia', 'Marca Profunda',
      ];
      final fallback = <String>[];
      final lines = <String>[];
      for (final name in examples) {
        final art = _art(name);
        lines.add('$name → $art');
        if (art == 'ability_technique' || art == 'spell_magic_generic') fallback.add(name);
      }
      // ignore: avoid_print
      print('ARTES:\n${lines.join('\n')}\nRESERVA (${fallback.length}): ${fallback.join(', ')}');
      expect(fallback, ['Presságio', 'Golpe Duplo', 'CABEÇADA', 'Agarrão', 'Pistola Dupla', 'Ataque Furioso', 'Corte Profundo', 'Golpe Mortal', 'Procura', 'Talento', 'Economia', 'Marca Profunda']);
    });
  });

  test('4) Nível com −/+ circulares de "Editar Têmpera"', () {
    final src = File('lib/screens/character/character_em_cena.dart').readAsStringSync();
    final dialog = src.substring(src.indexOf('class _LevelDialogState'));
    expect(dialog, allOf(contains('Icons.remove_circle_outline'), contains('Icons.add_circle_outline'), contains('IconButton(')));
    expect(dialog, isNot(contains('OutlinedButton(\n          key: const ValueKey(\'level-minus\')')));
  });

  group('5) animação "Surgir"', () {
    test('curva, durações e escalas', () {
      expect(surgeOpenCurve, const Cubic(.2, .8, .2, 1));
      expect(surgeOpenDuration, const Duration(milliseconds: 320));
      expect(surgeCloseDuration, const Duration(milliseconds: 160));
      expect(surgeBarrierFade, const Duration(milliseconds: 200));
      expect(surgeScaleAt(0, closing: false), closeTo(.86, 1e-9));
      expect(surgeScaleAt(1, closing: false), closeTo(1, 1e-9));
      var peak = 0.0;
      for (var i = 0; i <= 100; i++) {
        peak = math.max(peak, surgeScaleAt(i / 100, closing: false));
      }
      expect(peak, closeTo(1.03, .002));
      expect(surgeScaleAt(1, closing: true), closeTo(1, 1e-9));
      expect(surgeScaleAt(0, closing: true), closeTo(.95, 1e-9));
      expect(surgeOpacityAt(0, closing: false), 0);
      expect(surgeOpacityAt(1, closing: false), closeTo(1, 1e-9));
    });

    testWidgets('abre com escala e opacidade; com "reduzir movimento", sem animação', (tester) async {
      for (final reduce in [false, true]) {
        late BuildContext ctx;
        await tester.pumpWidget(MaterialApp(
          key: ValueKey(reduce),
          builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: reduce), child: child!),
          home: Builder(builder: (c) {
            ctx = c;
            return const SizedBox();
          }),
        ));
        showSurgeDialog<void>(context: ctx, builder: (_) => const AlertDialog(key: ValueKey('surge'), content: Text('Oi')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        final surge = find.ancestor(of: find.byKey(const ValueKey('surge')), matching: find.byType(SurgeScale));
        if (reduce) {
          expect(surge, findsNothing, reason: 'reduzir movimento: sem escala');
          expect(find.byKey(const ValueKey('surge')), findsOneWidget, reason: 'abre de uma vez');
        } else {
          final scale = tester.widget<ScaleTransition>(find.descendant(of: surge, matching: find.byType(ScaleTransition)).first);
          expect(scale.scale.value, lessThan(1));
          expect(scale.scale.value, greaterThanOrEqualTo(.86));
        }
        await tester.pump(const Duration(milliseconds: 400));
        Navigator.of(ctx, rootNavigator: true).pop();
        await tester.pump(const Duration(milliseconds: 400));
      }
    });

    test('todas as janelas (menos a carta de tarô) usam showSurgeDialog', () {
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        if (file.path.endsWith('surge_dialog.dart')) continue;
        final src = file.readAsStringSync();
        for (final match in RegExp(r'showDialog(<[^>]*>)?\(').allMatches(src)) {
          final around = src.substring(match.start, math.min(src.length, match.start + 1500));
          expect(around, contains('TarotDialog'), reason: '${file.path}: showDialog sem o "Surgir"');
        }
      }
    });
  });

  group('6) aviso e sucesso por tema', () {
    test('padrões e exceções', () {
      for (final entry in abyssPalettes.entries) {
        final p = entry.value;
        expect(p.warning, entry.key == 'medieval' || entry.key == 'parchment' ? const Color(0xFF7FA8D9) : const Color(0xFFF2B33D), reason: entry.key);
        expect(p.success, entry.key == 'classic' ? const Color(0xFF6FB3E0) : const Color(0xFF6FBF73), reason: entry.key);
      }
      expect(kWarningColor, const Color(0xFFF2B33D));
      expect(kSuccessColor, const Color(0xFF6FBF73));
    });

    testWidgets('GrimorioNoticeCard.colorFor lê o tema', (tester) async {
      for (final id in ['medieval', 'classic', 'abyss']) {
        late BuildContext ctx;
        await tester.pumpWidget(MaterialApp(key: ValueKey(id), theme: buildAppTheme(id, false), home: Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        })));
        expect(GrimorioNoticeCard.colorFor(ctx, GrimorioNoticeKind.warning), abyssPaletteFor(id).warning, reason: id);
        expect(GrimorioNoticeCard.colorFor(ctx, GrimorioNoticeKind.success), abyssPaletteFor(id).success, reason: id);
      }
    });
  });

  group('7) tela de carregamento única', () {
    final html = File('web/index.html').readAsStringSync();

    test('só a carta girando e a frase; sem ícone e sem título', () {
      expect(html, contains('Carregando suas aventuras…'));
      expect(html, isNot(contains('rpg-splash-title')));
      expect(html, isNot(contains('rpg-splash-icon')));
      expect(html, contains('url(icons/tarot_back.png)'));
      expect(html, contains('url(icons/tarot_front.png)'));
      expect(html, contains('mix-blend-mode:color'));
      expect(html, contains('mask-image:url(icons/tarot_front.png)'));
      expect(html, contains('animation:rpg-flip 1.8s'));
      expect(html, contains('rotateY(180deg)'));
      expect(html, contains('rotateY(360deg)'));
      expect(html, contains('font-size:19px;font-weight:500'));
      // 2.17.0: com "reduzir movimento", carta parada (sem o pulso).
      expect(html, contains('@media (prefers-reduced-motion: reduce){.rpg-tarot-card{animation:none}}'));
      final width = int.parse(RegExp(r'\.rpg-tarot\{width:(\d+)px').firstMatch(html)!.group(1)!);
      expect(width, inInclusiveRange(64, 80));
    });

    test('cores do tema salvo, iguais às paletas do app', () {
      expect(html, contains("localStorage.getItem('flutter.theme_id')"));
      expect(html, contains("localStorage.getItem('flutter.oled_background')==='true'"));
      expect(html, contains("oled?'#000':colors[0]"));
      for (final entry in abyssPalettes.entries) {
        final p = entry.value;
        expect(html, contains("${entry.key}:['${_hex(p.backgroundTop)}','${_hex(p.cream)}','${_hex(p.gold)}']"), reason: entry.key);
      }
    });

    // 2.17.0: a segurança passou para 30 s (a carta fica até a tela estar pronta).
    test('segurança de 30 s; o primeiro quadro do Flutter não esconde mais o splash', () {
      expect(html, contains('setTimeout(()=>window.rpgHideSplash(),30000)'));
      expect(html, isNot(contains("addEventListener('flutter-first-frame',()=>window.rpgHideSplash")));
    });

    test('Flutter chama rpgHideSplash quando carrega; home sem spinner; artes no precache', () {
      expect(File('lib/services/web_platform_web.dart').readAsStringSync(), contains('rpgHideSplash'));
      // 2.17.0: o app avisa StartupSplash (dados + AccessGate); ele chama hideSplash().
      expect(File('lib/app/app.dart').readAsStringSync(), allOf(contains('s.loaded'), contains('StartupSplash.dataLoaded()')));
      expect(File('lib/app/startup_splash.dart').readAsStringSync(), contains('hideSplash()'));
      expect(File('lib/screens/home/home_screen.dart').readAsStringSync(), matches(RegExp(r'!state\.loaded\s*\?\s*const SizedBox\.shrink\(\)')));
      final sw = File('web/rpg_service_worker.js').readAsStringSync();
      expect(sw, allOf(contains("'/icons/tarot_back.png'"), contains("'/icons/tarot_front.png'")));
    });
  });

  group('8) troca de filtro', () {
    test('quadros: sai à esquerda girando, entra pela direita com escala', () {
      expect(filterSwapExit + filterSwapEnter, filterSwapTotal);
      expect(filterSwapExitCurve, const Cubic(.4, 0, .6, 1));
      expect(filterSwapEnterCurve, const Cubic(.2, .8, .2, 1));
      final rest = filterSwapFrame(0, 1);
      expect([rest.dx, rest.angle, rest.scale, rest.opacity], [0, 0, 1, 1]);
      final out = filterSwapFrame(filterSwapExitFraction - 1e-6, 1);
      expect(out.dx, closeTo(-1.1, .01));
      expect(out.angle, closeTo(-6 * math.pi / 180, .01));
      expect(out.opacity, closeTo(0, .01));
      final enter = filterSwapFrame(filterSwapExitFraction, 1);
      expect(enter.dx, closeTo(.6, 1e-9));
      expect(enter.angle, closeTo(4 * math.pi / 180, 1e-9));
      expect(enter.scale, closeTo(.96, 1e-9));
      expect(enter.opacity, 0);
      final back = filterSwapFrame(.2, -1);
      expect(back.dx, greaterThan(0), reason: 'filtro à esquerda: a lista sai para a direita');
      final done = filterSwapFrame(1, 1);
      expect([done.dx, done.angle, done.scale, done.opacity], [0, 0, 1, 1]);
    });

    testWidgets('toque no chip: a lista atual sai e a nova entra; toque no meio não trava', (tester) async {
      await _pumpSheet(tester, reduce: false);
      expect(find.text('Corda'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('item-filter-Arma')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Corda'), findsOneWidget, reason: 'a lista atual ainda está saindo');
      final leaving = tester.widget<FractionalTranslation>(find.ancestor(of: find.text('Corda'), matching: find.byType(FractionalTranslation)).first);
      expect(leaving.translation.dx, lessThan(0), reason: 'Arma fica à direita de Todos: sai para a esquerda');
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Corda'), findsNothing, reason: 'a nova lista entrou');
      // Toque no meio da entrada: corta e começa outra troca.
      await tester.tap(find.byKey(const ValueKey('item-filter-Todos')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Corda'), findsOneWidget);
      expect(find.text('Espada'), findsOneWidget);
      final rest = tester.widget<FractionalTranslation>(find.ancestor(of: find.text('Corda'), matching: find.byType(FractionalTranslation)).first);
      expect(rest.translation, Offset.zero);
      await _finish(tester);
    });

    testWidgets('com "reduzir movimento", a troca é imediata', (tester) async {
      await _pumpSheet(tester, reduce: true);
      await tester.tap(find.byKey(const ValueKey('item-filter-Arma')));
      await tester.pump();
      expect(find.text('Corda'), findsNothing);
      expect(find.text('Espada'), findsOneWidget);
      await _finish(tester);
    });

    test('só no toque do filtro: o PageView da ficha não mudou', () {
      final src = File('lib/screens/character/character_items_tab.dart').readAsStringSync();
      expect(src, contains('_swap.change('));
      expect(src, isNot(contains('GestureDetector(')));
    });
  });

  test('versão 2.17.0+238 nos 4 arquivos', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: 2.17.0+238'));
    expect(File('lib/core/app_version.dart').readAsStringSync(), allOf(contains("appVersion = '2.17.0'"), contains('appBuildNumber = 238')));
    expect(File('web/version.json').readAsStringSync(), allOf(contains('"version": "2.17.0"'), contains('"build": 238'), contains('"fullVersion": "2.17.0+238"')));
    expect(File('web/rpg_service_worker.js').readAsStringSync(), contains("const VERSION='2.17.0+238';"));
  });
}
