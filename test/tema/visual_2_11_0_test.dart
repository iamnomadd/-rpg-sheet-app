// 2.11.0+231 — linha da busca (busca, contador e "+" centralizados na borda
// visível do campo), frase do Codex das Habilidades, service worker guardando
// os arquivos de inicialização já na instalação, share_plus 12 com um ponto
// único de compartilhamento (AppShare) e o build Web com --wasm.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_share.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/rpg_file_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeShare extends AppShare {
  final calls = <ShareParams>[];
  @override
  Future<void> share(ShareParams params) async => calls.add(params);
}

RpgSystem _system() => RpgSystem(id: 'sys', name: 'Sistema de Teste', attributes: const ['Força'], resources: const ['Vida']);

Character _character() => Character(
      id: 'p1',
      name: 'Aaron',
      systemId: 'sys',
      attributes: {'Força': 2},
      abilities: ['Golpe'],
      inventory: ['Corda'],
      resourceValues: {'Vida': 10},
      resourceMaxValues: {'Vida': 10},
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpSheet(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, _system());
  state.characters.add(_character());
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const CharacterScreen(characterId: 'p1')),
  ));
  await _settle(tester);
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('1) linha da busca', () {
    for (final size in const [Size(360, 800), Size(1280, 800)]) {
      for (final tab in ['Inventário', 'Habilidades']) {
        testWidgets('$tab em ${size.width.toInt()} px: [busca][N/M][+], centros iguais na borda visível', (tester) async {
          await _pumpSheet(tester, size);
          final label = find.text(tab).first;
          await tester.ensureVisible(label);
          await tester.pump();
          await tester.tap(find.text(tab).hitTestable().first);
          await _settle(tester);

          final row = find.byKey(const ValueKey('items-search-row'));
          final field = find.descendant(of: row, matching: find.byType(TextField));
          final counter = find.byKey(const ValueKey('items-counter'));
          final add = find.byKey(const ValueKey('items-add'));
          expect(find.descendant(of: row, matching: counter), findsOneWidget, reason: 'o contador está na linha da busca');
          expect(tester.widget<Text>(counter).data, '1/1');

          // A caixa do campo é a borda desenhada (sem a altura mínima do tema
          // embaixo da borda): o ícone da lupa fica no meio dela.
          final box = tester.getRect(field);
          final lens = tester.getRect(find.descendant(of: field, matching: find.byIcon(Icons.search)));
          final decorator = tester.getRect(find.descendant(of: field, matching: find.byType(InputDecorator)));
          expect(decorator.height, closeTo(box.height, .5));
          expect(lens.center.dy, closeTo(box.center.dy, 1));

          final c = tester.getRect(counter);
          final a = tester.getRect(add);
          expect(c.center.dy, closeTo(box.center.dy, 1));
          expect(a.center.dy, closeTo(box.center.dy, 1));
          // Ordem e espaços: 8 px entre busca e contador e entre contador e "+".
          expect(c.left - box.right, closeTo(8, .5));
          expect(a.left - c.right, closeTo(8, .5));

          // "+" como antes: AbyssTitleIconButton com Icons.add e "Adicionar".
          final button = tester.widget<IconButton>(find.descendant(of: add, matching: find.byType(IconButton), matchRoot: true));
          expect((button.icon as Icon).icon, Icons.add);
          expect(button.tooltip, 'Adicionar');

          // O título fica só com o título e o "Codex".
          final codex = find.byKey(const ValueKey('items-codex'));
          final titleRow = find.ancestor(of: codex, matching: find.byType(AbyssTitleRow)).first;
          expect(find.descendant(of: titleRow, matching: counter), findsNothing);
          expect(find.descendant(of: titleRow, matching: find.text(tab)), findsWidgets);
          await _finish(tester);
        });
      }
    }
  });

  test('2) Codex das Habilidades: a frase "Da árvore" nova, a nota igual', () {
    expect(abilitiesCodexTree.startsWith('Da árvore: ao desbloquear um nó marcado para entrar nas Habilidades, ela aparece aqui sozinha. '), isTrue);
    expect(abilitiesCodexTree, endsWith('Ela acompanha o nó: se o nó sobe de nível ou é editado, a habilidade muda junto; se ele volta a ser bloqueado, ela sai.'));
  });

  group('3) service worker: arquivos de inicialização na instalação', () {
    final sw = File('web/rpg_service_worker.js').readAsStringSync();
    final install = sw.substring(sw.indexOf("addEventListener('install'"), sw.indexOf("addEventListener('activate'"));

    test('lista tolerante: cada URL sozinha (allSettled), falha não derruba a instalação', () {
      expect(sw, contains('Promise.allSettled('));
      expect(sw, contains('if(!response||!response.ok)throw new Error(url);'));
      expect(RegExp(r'addAll\(').allMatches(sw).length, 1, reason: 'addAll só para o CORE');
      expect(install, contains('c.addAll(CORE)'));
      expect(install, contains('cacheEach(c,[...boot.common,...boot.wasm])'));
      expect(install, contains("cacheEach(c,done.includes('/main.dart.wasm')?boot.skwasm:boot.js)"));
    });

    test('arquivos do build JS e do Wasm na lista', () {
      for (final f in [
        "'/flutter.js'", "'/main.dart.js'", "'/main.dart.mjs'", "'/main.dart.wasm'",
        "'/assets/AssetManifest.bin.json'", "'/assets/FontManifest.json'", "'/assets/fonts/MaterialIcons-Regular.otf'",
        "'canvaskit.js'", "'canvaskit.wasm'", "'/canvaskit/chromium/'", "'skwasm'", "'skwasm_heavy'",
      ]) {
        expect(sw, contains(f));
      }
    });

    test('a página manda o que já baixou só na primeira visita; nunca recarrega', () {
      final html = File('web/index.html').readAsStringSync();
      expect(html, contains('const firstVisit = !navigator.serviceWorker.controller;'));
      expect(html, contains("worker.postMessage({type: 'rpg-cache-loaded', urls});"));
      expect(html, contains('if (!firstVisit || !worker) return;'));
      expect(sw, contains("data.type!=='rpg-cache-loaded'"));
      expect(sw, contains('url.origin===self.location.origin'));
      expect(RegExp(r'location\.reload').hasMatch(html.substring(html.indexOf('const firstVisit'), html.indexOf("controllerchange', () => { sendLoaded"))), isFalse);
    });

    test('atualização como antes: cache por versão, antigos apagados no activate', () {
      expect(sw, contains("const VERSION='2.12.1+233';")); // 2.12.1: versão nova
      expect(sw, contains("const CACHE='rpg-sheet-'+VERSION;"));
      expect(sw, contains("keys.filter(k=>k.startsWith('rpg-sheet-')&&k!==CACHE).map(k=>caches.delete(k))"));
    });
  });

  group('4) compartilhamentos pelo AppShare, mesmo conteúdo e nomes', () {
    late _FakeShare fake;
    setUp(() {
      fake = _FakeShare();
      AppShare.instance = fake;
    });
    tearDown(() => AppShare.instance = AppShare());

    test('ficha .rpg: um arquivo JSON e o texto de sempre com o nome', () async {
      await RpgFileService.exportCharacter(_character(), _system());
      final p = fake.calls.single;
      // Fora do Web o XFile ignora o nome; no Web ele é o "Aaron.rpg" (ver PR).
      expect(p.files!.single.mimeType, 'application/json');
      expect(p.fileNameOverrides, isNull);
      expect(p.text, 'Arquivo do Grimório: Aaron.rpg');
      expect(p.subject, isNull);
    });

    test('resumo da ficha e resumo de campanha: texto e assunto', () async {
      await RpgFileService.shareCharacterSummary(_character(), _system());
      expect(fake.calls.single.subject, 'Ficha • Aaron');
      expect(fake.calls.single.text, RpgFileService.characterSummaryText(_character(), _system()));
      expect(fake.calls.single.files, isNull);
      fake.calls.clear();

      SharedPreferences.setMockInitialValues({'auto_sync': false});
      final state = AppState();
      await state.load();
      state.characters.add(_character());
      await RpgFileService.shareCampaignSummary(Campaign(id: 'c1', name: 'Mesa', description: 'Desc', characterIds: ['p1'], locations: ['Porto']), state);
      final c = fake.calls.single;
      expect(c.subject, 'Campanha • Mesa');
      expect(c.text, startsWith('Grimório • Mesa\nDesc\n'));
      expect(c.text, contains('Personagens: Aaron'));
      expect(c.text, contains('Locais: Porto'));
    });

    test('mailto do contorno igual ao do share_plus', () {
      final url = shareMailtoUrl(ShareParams(text: 'a b&c', subject: 'Ficha • Aaron'));
      expect(url, 'mailto:?subject=${Uri.encodeComponent('Ficha • Aaron')}&body=${Uri.encodeComponent('a b&c')}');
      expect(shareMailtoUrl(ShareParams(text: 'x')), 'mailto:?body=x');
    });

    test('Web, texto com canShare: sem o mailto do share_plus 12 (igual ao 10); arquivos iguais', () {
      final text = webParams(ShareParams(text: 't', subject: 's'));
      expect((text.text, text.subject, text.mailToFallbackEnabled, text.downloadFallbackEnabled), ('t', 's', false, true));
      final file = ShareParams(files: [XFile.fromData(Uint8List(1), name: 'a.rpg')], text: 'x');
      expect(identical(webParams(file), file), isTrue);
    });

    test('todas as chamadas passam pelo AppShare (nenhum SharePlus direto nas telas)', () {
      final direct = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        if (f.path.endsWith('app_share.dart')) continue;
        final src = f.readAsStringSync();
        if (src.contains('SharePlus.instance') || src.contains('Share.share')) direct.add(f.path);
      }
      expect(direct, isEmpty);
      expect(File('pubspec.yaml').readAsStringSync(), contains('share_plus: 12.0.2'));
    });
  });

  group('5) build Web com --wasm', () {
    test('workflow: --no-web-resources-cdn --wasm, dart-defines como estavam', () {
      final yml = File('.github/workflows/main.yml').readAsStringSync();
      expect(yml, contains('flutter build web --release --no-web-resources-cdn --wasm \\\n            --dart-define=SUPABASE_URL=\${{ secrets.SUPABASE_URL }} \\\n            --dart-define=SUPABASE_ANON_KEY=\${{ secrets.SUPABASE_ANON_KEY }}'));
      // 2.12.1: o web/_headers (COOP/COEP) saiu de novo (texto embaralhado em várias threads); o workflow não muda.
      expect(File('web/_headers').existsSync(), isFalse);
    });

    test('CLAUDE.md: linha do build, fallback JS e por que não há _headers', () {
      final md = File('CLAUDE.md').readAsStringSync();
      final deploy = md.substring(md.indexOf('### Deploy'), md.indexOf('## Contexto do projeto'));
      expect(deploy, contains('`flutter build web --release --no-web-resources-cdn --wasm`'));
      expect(deploy, contains('sem WasmGC'));
      expect(deploy, contains('web/_headers'));
    });
  });
}
