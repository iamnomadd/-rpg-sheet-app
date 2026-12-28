// 2.18.0+240 — Bloco 1, fluidez nativa: flutter_shim.js intacto, abertura
// protegida e vigia do rpg_fluidez.js, linha "Fluidez" da Verificação de
// integridade e o movimento contínuo do personagem a ~30 quadros por segundo.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/screens/settings/beta_check_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rpg_sheet_app/services/fluidez_service.dart';
import 'package:rpg_sheet_app/widgets/low_rate_ticker.dart';

/// SHA-256 (FIPS 180-4) em Dart puro: o pacote crypto não é dependência
/// direta do app e nenhuma dependência nova entra.
String _sha256(List<int> data) {
  const k = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];
  final h = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
  int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;
  final bitLength = data.length * 8;
  final msg = [...data, 0x80];
  while (msg.length % 64 != 56) {
    msg.add(0);
  }
  for (var i = 7; i >= 0; i--) {
    msg.add((bitLength >> (8 * i)) & 0xff);
  }
  final w = List<int>.filled(64, 0);
  for (var off = 0; off < msg.length; off += 64) {
    for (var i = 0; i < 16; i++) {
      w[i] = (msg[off + 4 * i] << 24) | (msg[off + 4 * i + 1] << 16) | (msg[off + 4 * i + 2] << 8) | msg[off + 4 * i + 3];
    }
    for (var i = 16; i < 64; i++) {
      final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7];
    for (var i = 0; i < 64; i++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final t1 = (hh + s1 + ch + k[i] + w[i]) & 0xffffffff;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & 0xffffffff;
      hh = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    final add = [a, b, c, d, e, f, g, hh];
    for (var i = 0; i < 8; i++) {
      h[i] = (h[i] + add[i]) & 0xffffffff;
    }
  }
  return h.map((x) => x.toRadixString(16).padLeft(8, '0')).join();
}

bool _hasNode() {
  try {
    return Process.runSync('node', ['--version']).exitCode == 0;
  } catch (_) {
    return false;
  }
}

/// Roda o rpg_fluidez.js no Node, com relógio virtual e um navegador falso.
/// [scenario] é JS que usa as funções do harness e escreve o resultado em
/// `out`.
Future<Map<String, dynamic>> _run(String scenario) async {
  final fluidez = File('web/rpg_fluidez.js').readAsStringSync();
  final harness = '''
let now = 0;
let timers = [];
let nextTimer = 1;
const out = { loads: 0, loadAt: null, reloads: 0, fetches: 0, evalShim: false, store: {} };
globalThis.performance = { now: () => now };
globalThis.setTimeout = (fn, ms) => { const id = nextTimer++; timers.push({ id, at: now + (ms || 0), fn }); return id; };
globalThis.clearTimeout = (id) => { timers = timers.filter((t) => t.id !== id); };
globalThis.setInterval = (fn, ms) => { const id = nextTimer++; const tick = () => { fn(); if (timers.some(t => t.id === id) || !cleared.has(id)) timers.push({ id, at: now + ms, fn: tick }); }; timers.push({ id, at: now + ms, fn: tick }); return id; };
const cleared = new Set();
globalThis.clearInterval = (id) => { cleared.add(id); timers = timers.filter((t) => t.id !== id); };
let storageWorks = true;
globalThis.localStorage = {
  getItem: (k) => (k in out.store ? out.store[k] : null),
  setItem: (k, v) => { if (!storageWorks) throw new Error('quota'); out.store[k] = String(v); },
};
const listeners = {};
globalThis.document = { visibilityState: 'visible', addEventListener: (t, f) => { (listeners[t] ||= []).push(f); } };
globalThis.window = globalThis;
globalThis.addEventListener = (t, f) => { (listeners[t] ||= []).push(f); };
globalThis.location = { reload: () => { out.reloads++; } };
// requestAnimationFrame nativo: um quadro a cada 16 ms enquanto [drawing].
let drawing = true;
let rafId = 1;
let nativeQueue = new Map();
globalThis.requestAnimationFrame = (cb) => { const id = rafId++; nativeQueue.set(id, cb); return id; };
globalThis.cancelAnimationFrame = (id) => { nativeQueue.delete(id); };
const frame = () => { if (!drawing) return; const run = nativeQueue; nativeQueue = new Map(); for (const cb of run.values()) cb(now); };
globalThis.shimStalls = false; // global: o script roda no escopo global
// O "flutter_shim.js" falso: troca o rAF; quando [shimStalls], nunca chama.
const shimText = `
  (function(){
    globalThis.__evalShim = true;
    const nat = window.requestAnimationFrame;
    const pending = new Map();
    window.requestAnimationFrame = (cb) => { const id = -(pending.size + 1000 + Math.floor(Math.random()*1e6)); if (!shimStalls) nat(cb); else pending.set(id, cb); return id; };
    window.cancelAnimationFrame = (id) => { pending.delete(id); };
    window.flutterShim = { active: true, path: 'worker', fps: 119.6, frames: 0, error: null };
  })();`;
let fetchMode = 'ok'; // ok | fail | slow | 404
globalThis.AbortController = class { constructor() { this.signal = { aborted: false, on: null }; } abort() { this.signal.aborted = true; if (this.signal.on) this.signal.on(); } };
globalThis.fetch = (url, opts) => {
  out.fetches++;
  return new Promise((resolve, reject) => {
    if (fetchMode === 'fail') { setTimeout(() => reject(new Error('net')), 10); return; }
    if (fetchMode === '404') { setTimeout(() => resolve({ ok: false, text: () => Promise.resolve('') }), 10); return; }
    const delay = fetchMode === 'slow' ? 5000 : 30;
    opts.signal.on = () => reject(new Error('abort'));
    setTimeout(() => { if (!opts.signal.aborted) resolve({ ok: true, text: () => Promise.resolve(shimText) }); }, delay);
  });
};
$fluidez
const flush = () => new Promise((r) => setImmediate(r));
const run = async (until) => {
  for (;;) {
    await flush();
    timers.sort((a, b) => a.at - b.at);
    const next = timers[0];
    const nextFrame = drawing ? Math.floor(now / 16) * 16 + 16 : Infinity;
    const at = Math.min(next ? next.at : Infinity, nextFrame);
    if (at > until) break;
    now = at;
    if (next && next.at === at) { timers.shift(); next.fn(); } else frame();
  }
  now = until;
  await flush();
};
const flutterLoad = () => { out.loads++; out.loadAt = now; };
// O "Flutter" pede quadros sem parar depois de abrir.
const flutterAsks = () => { const loop = () => window.requestAnimationFrame(loop); window.requestAnimationFrame(loop); };
(async () => {
  $scenario
  out.evalShim = !!globalThis.__evalShim;
  out.state = window.rpgFluidez.state;
  console.log(JSON.stringify(out));
})();
''';
  final dir = Directory.systemTemp.createTempSync('fluidez_');
  try {
    final file = File('${dir.path}/fluidez.js')..writeAsStringSync(harness);
    final result = await Process.run('node', [file.path]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return Map<String, dynamic>.from(jsonDecode((result.stdout as String).trim()) as Map);
  } finally {
    dir.deleteSync(recursive: true);
  }
}

void main() {
  final node = _hasNode();
  final skipNode = node ? false : 'Node não instalado';

  group('flutter_shim.js (cópia de terceiro, nunca editada)', () {
    test('SHA-256 igual ao do commit de origem', () {
      final bytes = File('web/flutter_shim.js').readAsBytesSync();
      expect(_sha256(bytes), 'daa4dd48ad0c8c4e985546e89c4c1c5ef2f4ae398c8255a32026497d77871641');
      expect(File('web/flutter_shim.LICENSE.txt').existsSync(), isTrue);
      expect(_sha256(utf8.encode('abc')), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    });
  });

  group('index.html e service worker', () {
    final html = File('web/index.html').readAsStringSync();
    final sw = File('web/rpg_service_worker.js').readAsStringSync();

    test('abre pelo rpg_fluidez.js, com skwasm em uma thread e reserva sem ele', () {
      expect(html, contains('<script src="rpg_fluidez.js"></script>'));
      expect(html, contains('_flutter.loader.load({config: {forceSingleThreadedSkwasm: true}})'));
      expect(html, contains("typeof window.rpgFluidezStart === 'function'"));
      expect(RegExp(r'_flutter\.loader\.load\(').allMatches(html).length, 1);
      expect(html.indexOf('rpg_fluidez.js'), lessThan(html.indexOf('{{flutter_js}}')));
    });

    test('sem webkit, sem anyPlatform e sem web/_headers', () {
      final fluidez = File('web/rpg_fluidez.js').readAsStringSync();
      expect(html, isNot(contains('flutterShimConfig')));
      expect(fluidez, isNot(contains('flutterShimConfig')));
      expect(File('web/_headers').existsSync(), isFalse);
    });

    test('um service worker só, com os dois arquivos no CORE', () {
      final core = RegExp(r"const CORE=\[(.*?)\];").firstMatch(sw)!.group(1)!;
      expect(core, contains("'/rpg_fluidez.js'"));
      expect(core, contains("'/flutter_shim.js'"));
      expect(html, contains("register('/rpg_service_worker.js'"));
      expect(RegExp(r'serviceWorker\.register\(').allMatches(html).length, 1);
    });
  });

  group('rpg_fluidez.js (Node, relógio virtual)', () {
    test('baixa o script, roda antes do Flutter e abre', () async {
      final r = await _run('window.rpgFluidezStart(flutterLoad); await run(500);');
      expect(r['fetches'], 1);
      expect(r['evalShim'], isTrue);
      expect(r['loads'], 1);
      expect(r['state'], 'active');
    }, skip: skipNode);

    test('sem rede ou 404: descarta e abre normal', () async {
      for (final mode in ['fail', '404']) {
        final r = await _run("fetchMode = '$mode'; window.rpgFluidezStart(flutterLoad); await run(500);");
        expect(r['loads'], 1, reason: mode);
        expect(r['evalShim'], isFalse, reason: mode);
        expect(r['state'], 'default', reason: mode);
      }
    }, skip: skipNode);

    test('rede lenta: desiste em 2 s e abre sem o script', () async {
      final r = await _run("fetchMode = 'slow'; window.rpgFluidezStart(flutterLoad); await run(8000);");
      expect(r['loads'], 1);
      expect(r['loadAt'], 2000);
      expect(r['evalShim'], isFalse);
    }, skip: skipNode);

    test('quadros travados por 3 s com a página visível: grava a falha e recarrega uma vez', () async {
      final r = await _run('''
        window.rpgFluidezStart(flutterLoad); await run(200);
        flutterAsks(); await run(1000);
        shimStalls = true; flutterAsks(); await run(10000);''');
      expect(r['reloads'], 1);
      expect((r['store'] as Map)['rpg_fluidez_falha'], isNotNull);
      expect(r['state'], 'off');
    }, skip: skipNode);

    test('sem conseguir gravar a marca, não recarrega', () async {
      final r = await _run('''
        window.rpgFluidezStart(flutterLoad); await run(200);
        storageWorks = false; shimStalls = true; flutterAsks(); await run(10000);''');
      expect(r['reloads'], 0);
    }, skip: skipNode);

    test('página escondida, tela bloqueada (sem quadros nativos) e aparelho ocupado não contam', () async {
      final hidden = await _run('''
        window.rpgFluidezStart(flutterLoad); await run(200);
        document.visibilityState = 'hidden'; shimStalls = true; flutterAsks(); await run(10000);''');
      expect(hidden['reloads'], 0);
      final locked = await _run('''
        window.rpgFluidezStart(flutterLoad); await run(200);
        drawing = false; shimStalls = true; flutterAsks(); await run(10000);''');
      expect(locked['reloads'], 0);
      // Volta do segundo plano: os pedidos antigos contam do zero.
      final back = await _run('''
        window.rpgFluidezStart(flutterLoad); await run(200);
        document.visibilityState = 'hidden'; shimStalls = true; flutterAsks(); await run(20000);
        shimStalls = false; document.visibilityState = 'visible';
        (listeners['visibilitychange'] || []).forEach((f) => f());
        flutterAsks(); await run(21500);''');
      expect(back['reloads'], 0);
    }, skip: skipNode);

    test('com a marca de falha: 7 dias sem o script; depois tenta de novo', () async {
      final recent = await _run('''
        out.store['rpg_fluidez_falha'] = new Date(Date.now() - 6 * 864e5).toISOString();
        window.rpgFluidezStart(flutterLoad); await run(500);''');
      expect(recent['fetches'], 0);
      expect(recent['loads'], 1);
      expect(recent['state'], 'off');
      final old = await _run('''
        out.store['rpg_fluidez_falha'] = new Date(Date.now() - 8 * 864e5).toISOString();
        window.rpgFluidezStart(flutterLoad); await run(500);''');
      expect(old['fetches'], 1);
      expect(old['state'], 'active');
    }, skip: skipNode);

    test('falha registrada uma vez só', () async {
      final r = await _run('''
        out.store['rpg_fluidez_falha'] = new Date().toISOString();
        out.first = window.rpgFluidezPendingReport();
        window.rpgFluidezMarkReported();
        out.second = window.rpgFluidezPendingReport();''');
      expect(r['first'], isTrue);
      expect(r['second'], isFalse);
    }, skip: skipNode);

    test('quadros por segundo do script ativo', () async {
      final r = await _run('window.rpgFluidezStart(flutterLoad); await run(500); out.fps = window.rpgFluidezStatus().fps;');
      expect(r['fps'], 120);
    }, skip: skipNode);
  });

  group('linha "Fluidez" da Verificação de integridade', () {
    test('textos', () {
      expect(fluidezLabel(const FluidezStatus(FluidezState.active, 120)), '120 quadros por segundo');
      expect(fluidezLabel(const FluidezStatus(FluidezState.browserDefault)), 'Padrão do navegador');
      expect(fluidezLabel(const FluidezStatus(FluidezState.off)), 'Desligada após uma falha');
      expect(FluidezService.status().state, FluidezState.browserDefault, reason: 'fora da web');
    });

    testWidgets('linha só de leitura na tela', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.load();
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(value: state, child: const MaterialApp(home: BetaCheckScreen())));
      await tester.pump();
      final row = find.byKey(const ValueKey('integrity-fluidez'));
      expect(row, findsOneWidget);
      expect(find.descendant(of: row, matching: find.text('Fluidez')), findsOneWidget);
      expect(find.descendant(of: row, matching: find.text('Padrão do navegador')), findsOneWidget);
      expect(tester.widget<ListTile>(row).onTap, isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  });

  group('movimento contínuo a ~30 quadros por segundo', () {
    testWidgets('o controlador pede no máximo ~30 quadros por segundo e o valor segue o tempo', (tester) async {
      late AnimationController controller;
      await tester.pumpWidget(_Host(onController: (c) => controller = c));
      var ticks = 0;
      controller.addListener(() => ticks++);
      // 1 s em quadros de 8 ms (120 Hz).
      for (var i = 0; i < 125; i++) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      expect(ticks, inInclusiveRange(25, 34));
      // O valor vem do tempo do quadro: a duração (2 s) não muda.
      expect(controller.value, closeTo(0.5, 0.03));
      controller.stop();
    });

    testWidgets('fora da tela (TickerMode desligado), o ticker fica parado', (tester) async {
      late AnimationController controller;
      await tester.pumpWidget(TickerMode(enabled: false, child: _Host(onController: (c) => controller = c)));
      var ticks = 0;
      controller.addListener(() => ticks++);
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(ticks, 0);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    });
  });
}

class _Host extends StatefulWidget {
  final void Function(AnimationController) onController;
  const _Host({required this.onController});
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with LowRateTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 2));
  @override
  void initState() {
    super.initState();
    widget.onController(_c);
    _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
