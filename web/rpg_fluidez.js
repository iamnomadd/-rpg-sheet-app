// 2.18.0 — Fluidez nativa: no Chrome do Android, o app desenha na taxa da
// tela (90 ou 120 Hz) com o flutter_shim.js (cópia de terceiro, não se
// edita). Sempre ligado, sem opção para o usuário. Este arquivo protege a
// abertura e vigia o script:
//
// - Baixa o flutter_shim.js como texto, com limite de 2 s. Se falhar ou
//   atrasar, descarta e abre o app normal. Nada aqui impede o app de abrir.
// - Roda o script e a vigia antes de o Flutter pedir o primeiro quadro.
// - Vigia: embrulha o requestAnimationFrame já trocado pelo script e
//   acompanha os quadros pedidos. Se nenhum sair por 3 s, com a página
//   visível e o navegador desenhando, grava a falha (com a data) no
//   localStorage e recarrega uma única vez. Sem conseguir gravar, não
//   recarrega. Tela bloqueada, volta do segundo plano e aparelho ocupado não
//   contam como falha.
// - Com a marca de falha, o app abre sem o script por 7 dias e depois tenta
//   de novo.
// - Sem o caminho webkit e sem o anyPlatform: no iPhone e no PC, tudo como
//   antes (o script não se ativa fora do Chrome do Android).
//
// Estado para o app (tela "Verificação de integridade") em window.rpgFluidez:
//   { state: 'active' | 'default' | 'off', fps, failedAt }
(function () {
  'use strict';
  var FAIL_KEY = 'rpg_fluidez_falha';
  var REPORTED_KEY = 'rpg_fluidez_falha_registrada';
  var OFF_MS = 7 * 24 * 60 * 60 * 1000;
  var FETCH_LIMIT_MS = 2000;
  var STALL_MS = 3000;
  var CHECK_MS = 1000;

  var status = { state: 'default', fps: 0, failedAt: null };
  window.rpgFluidez = status;

  function readFailure() {
    try {
      var raw = localStorage.getItem(FAIL_KEY);
      if (!raw) return null;
      var time = Date.parse(raw);
      return isNaN(time) ? null : { raw: raw, time: time };
    } catch (_) {
      return null;
    }
  }

  // Marca de falha com menos de 7 dias: o app abre sem o script.
  function recentFailure(now) {
    var failure = readFailure();
    return failure && now - failure.time >= 0 && now - failure.time < OFF_MS ? failure : null;
  }

  // Grava a falha e confere a leitura. Sem gravar, não recarrega.
  function writeFailure(date) {
    try {
      var value = date.toISOString();
      localStorage.setItem(FAIL_KEY, value);
      return localStorage.getItem(FAIL_KEY) === value;
    } catch (_) {
      return false;
    }
  }

  // Falha ainda não registrada pelo app (ErrorReporter, uma vez por falha).
  window.rpgFluidezPendingReport = function () {
    var failure = readFailure();
    if (!failure) return false;
    try {
      return localStorage.getItem(REPORTED_KEY) !== failure.raw;
    } catch (_) {
      return false;
    }
  };
  window.rpgFluidezMarkReported = function () {
    var failure = readFailure();
    if (!failure) return;
    try {
      localStorage.setItem(REPORTED_KEY, failure.raw);
    } catch (_) {}
  };

  // Quadros por segundo do script ativo (do window.flutterShim).
  window.rpgFluidezStatus = function () {
    var shim = window.flutterShim;
    if (status.state === 'active' && shim) {
      if (shim.error) status.state = 'default';
      status.fps = Math.round(shim.fps || 0);
    }
    return status;
  };

  function fetchText(url, limitMs) {
    if (typeof fetch !== 'function' || typeof AbortController !== 'function') return Promise.resolve(null);
    var controller = new AbortController();
    var timer = setTimeout(function () { controller.abort(); }, limitMs);
    return fetch(url, { signal: controller.signal, cache: 'no-cache' })
      .then(function (response) { return response && response.ok ? response.text() : null; })
      .then(function (text) { clearTimeout(timer); return text; })
      .catch(function () { clearTimeout(timer); return null; });
  }

  // Vigia: acompanha os quadros pedidos ao requestAnimationFrame do script.
  function watch(nativeRaf) {
    var shimRaf = window.requestAnimationFrame;
    var shimCaf = window.cancelAnimationFrame;
    var pending = new Map(); // id -> quando foi pedido
    var lastCheck = performance.now();
    var stopped = false;

    window.requestAnimationFrame = function (callback) {
      var id;
      var asked = performance.now();
      id = shimRaf.call(window, function (time) {
        pending.delete(id);
        callback(time);
      });
      pending.set(id, asked);
      return id;
    };
    window.cancelAnimationFrame = function (id) {
      pending.delete(id);
      return shimCaf.call(window, id);
    };

    // Ao voltar a ficar visível, os pedidos contam de novo do zero.
    function restart() {
      var now = performance.now();
      pending.forEach(function (_, id) { pending.set(id, now); });
      lastCheck = now;
    }
    document.addEventListener('visibilitychange', restart);
    window.addEventListener('pageshow', restart);

    // O navegador está desenhando: dois quadros nativos em seguida, sem
    // atraso grande entre eles (aparelho ocupado não conta).
    function browserDrawing(done) {
      var first = null;
      nativeRaf(function (a) {
        first = a;
        nativeRaf(function (b) { done(b - first < 250); });
      });
    }

    function oldest() {
      var min = Infinity;
      pending.forEach(function (asked) { if (asked < min) min = asked; });
      return min;
    }

    function fail() {
      if (stopped) return;
      stopped = true;
      clearInterval(timer);
      var now = new Date();
      if (!writeFailure(now)) return; // sem a marca, não recarrega
      status.state = 'off';
      status.failedAt = now.toISOString();
      location.reload();
    }

    var timer = setInterval(function () {
      var now = performance.now();
      var late = now - lastCheck > CHECK_MS * 2; // timer atrasado: aparelho ocupado
      lastCheck = now;
      if (document.visibilityState !== 'visible') return;
      if (late) { restart(); return; }
      if (!pending.size || now - oldest() < STALL_MS) return;
      browserDrawing(function (drawing) {
        if (!drawing || document.visibilityState !== 'visible') { restart(); return; }
        if (pending.size && performance.now() - oldest() >= STALL_MS) fail();
      });
    }, CHECK_MS);
  }

  // Abre o Flutter: com o script (Chrome do Android, sem falha recente) ou
  // sem ele. [load] é a chamada ao _flutter.loader.
  window.rpgFluidezStart = function (load) {
    var started = false;
    function go() {
      if (started) return;
      started = true;
      load();
    }
    try {
      var failure = recentFailure(Date.now());
      if (failure) {
        status.state = 'off';
        status.failedAt = failure.raw;
        go();
        return;
      }
      var nativeRaf = window.requestAnimationFrame.bind(window);
      fetchText('flutter_shim.js', FETCH_LIMIT_MS).then(function (text) {
        try {
          if (text && !started) {
            // Roda o script como ele é (não se edita), antes do Flutter.
            (0, eval)(text + '\n//# sourceURL=flutter_shim.js');
            if (window.flutterShim && !window.flutterShim.error) {
              status.state = 'active';
              watch(nativeRaf);
            }
          }
        } catch (_) {
          status.state = 'default';
        }
        go();
      }, go);
    } catch (_) {
      go();
    }
  };
})();
