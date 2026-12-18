// 2.17.0+238 — abertura só com a carta (mínimo de 3 s, sai depois do
// primeiro quadro da primeira tela real), cards da árvore de habilidades um
// pouco maiores, Home do desktop até 1200 px e as divisões de
// character_em_cena.dart e cloud_service.dart.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/startup_splash.dart';
import 'package:rpg_sheet_app/app/wide_layout.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/auth/access_gate.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester, [int steps = 6]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// O script do splash (o que define window.rpgHideSplash) do index.html.
String _splashScript(String html) {
  final scripts = RegExp(r'<script>([\s\S]*?)</script>').allMatches(html).map((m) => m.group(1)!);
  return scripts.firstWhere((s) => s.contains('window.rpgHideSplash='));
}

/// Roda o script do splash no Node com relógio virtual e devolve os eventos
/// (quando a classe "hide" entrou e quando o splash saiu do DOM).
Future<Map<String, dynamic>> _runSplash(String script, {required int hideAt, bool reduce = false, int calls = 1}) async {
  final harness = '''
let now = 0;
const timers = [];
globalThis.performance = { now: () => now };
globalThis.setTimeout = (fn, ms) => { timers.push({ at: now + (ms || 0), fn }); return timers.length; };
const events = { hideClassAt: null, removedAt: null, still: false };
const el = {
  classList: { add: (c) => { if (c === 'hide' && events.hideClassAt === null) events.hideClassAt = now; } },
  remove: () => { if (events.removedAt === null) events.removedAt = now; },
};
globalThis.document = {
  getElementById: (id) => id === 'rpg-splash' && events.removedAt === null ? el : null,
  documentElement: { style: { setProperty() {} }, classList: { add: (c) => { if (c === 'rpg-still') events.still = true; } } },
  querySelector: () => null,
};
globalThis.localStorage = { getItem: (k) => (k === 'flutter.reduce_animations' && ${reduce ? 'true' : 'false'}) ? 'true' : null };
globalThis.window = globalThis;
globalThis.addEventListener = () => {};
globalThis.MutationObserver = class { observe() {} disconnect() {} };
$script
const run = (until) => {
  for (;;) {
    timers.sort((a, b) => a.at - b.at);
    const next = timers[0];
    if (!next || next.at > until) break;
    timers.shift();
    now = next.at;
    next.fn();
  }
  now = until;
};
run($hideAt);
for (let i = 0; i < $calls; i++) window.rpgHideSplash();
run(60000);
console.log(JSON.stringify(events));
''';
  final dir = Directory.systemTemp.createTempSync('splash_');
  try {
    final file = File('${dir.path}/splash.js')..writeAsStringSync(harness);
    final result = await Process.run('node', [file.path]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return Map<String, dynamic>.from(jsonDecode((result.stdout as String).trim()) as Map);
  } finally {
    dir.deleteSync(recursive: true);
  }
}

bool _hasNode() {
  try {
    return Process.runSync('node', ['--version']).exitCode == 0;
  } catch (_) {
    return false;
  }
}

void main() {
  group('1) abertura só com a carta', () {
    final html = File('web/index.html').readAsStringSync();
    final script = _splashScript(html);
    final node = _hasNode();

    test('mínimo de 3 s desde o início (performance.now()), fade de 300 ms e segurança de 30 s', () {
      expect(script, contains('const rpgSplashStart=performance.now();'));
      expect(script, contains('const rpgSplashMinMs=3000;'));
      expect(script, contains('const rpgSplashFadeMs=300;'));
      expect(html, contains('transition:opacity .3s ease'));
      expect(script, contains('setTimeout(()=>window.rpgHideSplash(),30000)'));
    });

    test('com "reduzir movimento" (sistema ou app), carta parada', () {
      expect(html, contains('@media (prefers-reduced-motion: reduce){.rpg-tarot-card{animation:none}}'));
      expect(html, contains('html.rpg-still .rpg-tarot-card{animation:none}'));
      expect(script, contains("localStorage.getItem('flutter.reduce_animations')==='true'"));
      expect(html, isNot(contains('rpg-pulse')), reason: 'sem animação nova');
    });

    test('carregou antes de 3 s: espera completar os 3 s', () async {
      final e = await _runSplash(script, hideAt: 800);
      expect(e['hideClassAt'], 3000);
      expect(e['removedAt'], 3340);
    }, skip: node ? false : 'Node não instalado');

    test('carregou depois de 3 s: sai na hora, sem esperar mais', () async {
      final e = await _runSplash(script, hideAt: 5200);
      expect(e['hideClassAt'], 5200);
      expect(e['removedAt'], 5540);
    }, skip: node ? false : 'Node não instalado');

    test('chamar duas vezes não muda o tempo; "reduzir movimento" mantém o mínimo', () async {
      final twice = await _runSplash(script, hideAt: 1000, calls: 2);
      expect(twice['hideClassAt'], 3000);
      final reduced = await _runSplash(script, hideAt: 100, reduce: true);
      expect(reduced['still'], isTrue);
      expect(reduced['hideClassAt'], 3000);
    }, skip: node ? false : 'Node não instalado');

    testWidgets('o Flutter só tira a carta com dados E AccessGate prontos, depois do quadro seguinte', (tester) async {
      StartupSplash.reset();
      addTearDown(StartupSplash.reset);
      var hides = 0;
      StartupSplash.hide = () => hides++;
      StartupSplash.dataLoaded();
      await tester.pump();
      expect(hides, 0, reason: 'falta o AccessGate');
      StartupSplash.gateReady();
      expect(hides, 0, reason: 'só depois do quadro');
      await tester.pump();
      expect(hides, 1);
      // Uma vez por carregamento da página.
      StartupSplash.dataLoaded();
      StartupSplash.gateReady();
      await tester.pump();
      expect(hides, 1);
    });

    testWidgets('AccessGate avisa ao terminar a primeira checagem (tela de acesso pronta)', (tester) async {
      StartupSplash.reset();
      addTearDown(StartupSplash.reset);
      var hides = 0;
      StartupSplash.hide = () => hides++;
      SharedPreferences.setMockInitialValues({});
      StartupSplash.dataLoaded();
      await tester.pumpWidget(MaterialApp(theme: buildAppTheme('abyss', false), home: const AccessGate(child: Text('app'))));
      await _settle(tester);
      expect(find.text('Entre para acessar suas fichas.'), findsOneWidget);
      expect(hides, 1);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await _finish(tester);
    });

    test('sem spinner na inicialização; o app chama StartupSplash', () {
      expect(File('lib/screens/auth/access_gate.dart').readAsStringSync(), allOf(contains('StartupSplash.gateReady()'), isNot(contains('CircularProgressIndicator'))));
      expect(File('lib/app/app.dart').readAsStringSync(), allOf(contains('StartupSplash.dataLoaded()'), isNot(contains('CircularProgressIndicator'))));
      expect(File('lib/screens/home/home_screen.dart').readAsStringSync(), matches(RegExp(r'!state\.loaded\s*\?\s*const SizedBox\.shrink\(\)')));
    });
  });

  group('2) cards da árvore de habilidades', () {
    Future<void> pumpTree(WidgetTester tester, {double textScale = 1.0}) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
      final state = AppState();
      await state.load();
      state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', resources: ['Vida', 'Energia']));
      final g = SkillTreeTemplates.generate('Guardião', resources: ['Vida', 'Energia']);
      state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', className: 'Guardião', skillTree: g.nodes, skillTreeBranches: g.branches));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SkillTreeScreen(characterId: 'p1')),
      ));
      await _settle(tester);
    }

    final cards = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SkillNodeCard');
    final locked = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('skill-node-level-lock-'));

    // 2.17.1: altura 60 (compacto 43).
    test('tamanhos: altura mínima 60 (compacto 43)', () {
      expect(skillTreeCardHeight, greaterThanOrEqualTo(60));
      expect(skillTreeCardHeight, 60);
      expect(skillTreeCompactCardHeight, 43);
    });

    testWidgets('todos os cards com pelo menos 60 de altura; bloqueados com a mesma altura', (tester) async {
      await pumpTree(tester);
      final heights = [for (final e in cards.evaluate()) e.size!.height];
      expect(heights, isNotEmpty);
      expect(heights.every((h) => h >= 60), isTrue, reason: '$heights');
      expect(locked, findsWidgets, reason: 'há cards "Libera no nível"');
      for (final e in locked.evaluate()) {
        expect(e.size!.height, greaterThanOrEqualTo(skillTreeCardHeight));
      }
      final free = [for (final e in cards.evaluate()) if (find.ancestor(of: find.byElementPredicate((x) => x == e), matching: locked).evaluate().isEmpty) e.size!.height];
      expect(free, isNotEmpty);
      final lockedHeights = [for (final e in locked.evaluate()) e.size!.height];
      expect(lockedHeights.reduce((a, b) => a < b ? a : b), free.reduce((a, b) => a < b ? a : b), reason: 'mesma altura base');
      await _finish(tester);
    });

    testWidgets('altura mínima (não fixa): texto grande faz o card crescer, sem estouro', (tester) async {
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) => d.exceptionAsString().contains('overflowed') ? errors.add(d) : old?.call(d);
      addTearDown(() => FlutterError.onError = old);
      await pumpTree(tester, textScale: 2.0);
      final heights = [for (final e in cards.evaluate()) e.size!.height];
      expect(heights.any((h) => h > skillTreeCardHeight), isTrue);
      await _finish(tester);
      expect(errors, isEmpty);
    });
  });

  group('3) pendências', () {
    testWidgets('Home no desktop até 1200 px; nas outras faixas 820', (tester) async {
      expect(kHomeDesktopMaxWidth, 1200);
      expect(homeContentMaxWidth(1280), 1200);
      expect(homeContentMaxWidth(1099), kContentMaxWidth);
      expect(homeContentMaxWidth(390), kContentMaxWidth);
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
      final state = AppState();
      await state.load();
      for (final (id, name) in [('a', 'Ana'), ('b', 'Bento'), ('c', 'Clara')]) {
        state.characters.add(Character(id: id, name: name));
      }
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const HomeScreen()),
      ));
      await _settle(tester);
      final left = tester.getTopLeft(find.byKey(const ValueKey('home-card-a'))).dx;
      final right = tester.getTopRight(find.byKey(const ValueKey('home-card-c'))).dx;
      expect(right - left, greaterThan(kContentMaxWidth));
      expect(right - left, lessThanOrEqualTo(kHomeDesktopMaxWidth));
      await _finish(tester);
    });

    test('"2D + barras" em arquivo próprio; character_em_cena.dart abaixo de 600 linhas', () {
      final emCena = File('lib/screens/character/character_em_cena.dart').readAsLinesSync();
      final row = File('lib/screens/character/character_em_cena_combat_row.dart').readAsStringSync();
      expect(emCena.length, lessThan(600));
      expect(row, contains("part of 'character_screen.dart';"));
      expect(row, contains('class _EmCenaCombatRow'));
      expect(row, contains('List<String> _emCenaSideBars('));
      expect(File('lib/screens/character/character_screen.dart').readAsStringSync(), contains("part 'character_em_cena_combat_row.dart';"));
    });

    test('vínculos em arquivo próprio, com as mesmas requisições; cloud_service.dart abaixo de 600 linhas', () {
      final service = File('lib/services/cloud_service.dart').readAsStringSync();
      final links = File('lib/services/cloud_link_requests.dart').readAsStringSync();
      expect(service.split('\n').length, lessThan(600));
      expect(service, contains("part 'cloud_link_requests.dart';"));
      expect(service, isNot(contains('rest/v1/rpg_character_link_requests')));
      expect(links, contains("part of 'cloud_service.dart';"));
      expect('rest/v1/rpg_character_link_requests'.allMatches(links).length, 9);
      expect(links, contains("'Prefer': 'return=representation'"));
      for (final name in [
        'requestCharacterLink',
        'incomingLinkRequests',
        'updateLinkStatus',
        'deleteLinkRequest',
        'deleteOwnLinkRequestByCode',
        'linkRequestExists',
        'deleteLinkRequestsByShareCode',
        'approvedLinksForCampaign',
        'approvedPlayerCampaigns',
      ]) {
        expect(service, contains(' $name('), reason: name);
        expect(service, contains('_LinkRequests.$name('), reason: name);
      }
    });
  });

  test('versão 2.17.1+239 nos 4 arquivos', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: 2.17.1+239'));
    expect(File('lib/core/app_version.dart').readAsStringSync(), allOf(contains("appVersion = '2.17.1'"), contains('appBuildNumber = 239')));
    expect(File('web/version.json').readAsStringSync(), allOf(contains('"version": "2.17.1"'), contains('"build": 239'), contains('"fullVersion": "2.17.1+239"')));
    expect(File('web/rpg_service_worker.js').readAsStringSync(), contains("const VERSION='2.17.1+239';"));
  });
}
