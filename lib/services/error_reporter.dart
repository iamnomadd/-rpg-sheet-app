// 2.0.0 — monitoramento de erros. Envia um registro curto para a tabela
// public.rpg_app_errors do Supabase (só INSERT; o app nunca lê a tabela).
//
// Privacidade: nada de ficha, nome, anotação, e-mail ou token. Só as colunas
// permitidas: session_id, app_version, kind, screen, message, stack e
// platform. user_id e created_at são preenchidos pelo banco.
//
// Proteções: tudo em try/catch (uma falha do envio é ignorada), 5 s de
// limite, nenhum await na interface, no máximo 10 envios por abertura e o
// mesmo erro (kind + message + 1ª linha do stack) uma vez por abertura. Sem
// internet, o registro é descartado.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/app_version.dart';
import 'cloud_service.dart';

class ErrorReporter {
  ErrorReporter._();

  /// Preferência do aparelho ("Enviar relatórios de erro"); padrão ligado.
  static const String enabledPrefsKey = 'error_reports_enabled';
  static const int maxReportsPerSession = 10;
  static const Duration sendTimeout = Duration(seconds: 5);
  static const int maxMessageLength = 2000;
  static const int maxStackLength = 4000;
  static const int maxScreenLength = 100;
  static const int maxPlatformLength = 160;
  static const Set<String> kinds = {'flutter', 'platform', 'zone', 'manual'};

  /// Tela atual: a aba principal (characters/systems/campaigns/settings) ou
  /// `ficha/<id da aba>`. Nunca nomes nem texto da pessoa.
  static String? currentScreen;

  /// Gerado uma vez por abertura do app; não é salvo em disco.
  static String sessionId = const Uuid().v4();

  /// Interruptor de Configurações (a interface observa).
  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);

  static String _url = '';
  static String _anonKey = '';
  static http.Client? _client;
  static Future<String?> Function() _accessToken = _sessionToken;
  static int _sent = 0;
  static final Set<String> _seen = {};

  /// Liga o envio com a URL e a chave que o [CloudService] já usa (no app,
  /// chamado pelo main.dart). Sem isso, ou sem URL/chave, nada é enviado.
  static void install({
    String url = CloudService.supabaseUrl,
    String anonKey = CloudService.supabaseAnonKey,
    http.Client? client,
    Future<String?> Function()? accessToken,
  }) {
    _url = url.trim();
    _anonKey = anonKey.trim();
    _client = client;
    _accessToken = accessToken ?? _sessionToken;
    unawaited(loadEnabled());
  }

  /// Volta ao estado de antes do [install] (testes).
  @visibleForTesting
  static void reset() {
    _url = '';
    _anonKey = '';
    _client = null;
    _accessToken = _sessionToken;
    _sent = 0;
    _seen.clear();
    currentScreen = null;
    enabled.value = true;
    sessionId = const Uuid().v4();
  }

  static bool get configured => _url.isNotEmpty && _anonKey.isNotEmpty;

  /// Lê o interruptor salvo no aparelho.
  static Future<void> loadEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(enabledPrefsKey) ?? true;
    } catch (_) {}
  }

  /// Liga/desliga e salva no aparelho.
  static Future<void> setEnabled(bool value) async {
    enabled.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(enabledPrefsKey, value);
    } catch (_) {}
  }

  /// Registra um erro. Não espera o envio e nunca lança.
  static void report(String kind, Object? error, StackTrace? stack, {String? screen}) {
    try {
      if (!configured || !enabled.value) return;
      final safeKind = kinds.contains(kind) ? kind : 'manual';
      var message = _cut(sanitize('$error'), maxMessageLength);
      if (message.trim().isEmpty) message = 'Erro sem mensagem';
      final stackText = stack == null ? '' : _cut(sanitize(stack.toString()), maxStackLength);
      final firstLine = stackText.split('\n').firstWhere((line) => line.trim().isNotEmpty, orElse: () => '');
      final key = '$safeKind\u0000$message\u0000$firstLine';
      if (_seen.contains(key) || _sent >= maxReportsPerSession) return;
      _seen.add(key);
      _sent++;
      final row = <String, Object>{
        'session_id': sessionId,
        'app_version': _cut(appVersionWithBuild, 40),
        'kind': safeKind,
        if ((screen ?? currentScreen) != null) 'screen': _cut(screen ?? currentScreen!, maxScreenLength),
        'message': message,
        if (stackText.isNotEmpty) 'stack': stackText,
        'platform': _cut(platformLabel(), maxPlatformLength),
      };
      unawaited(_send(row).catchError((Object _) {}));
    } catch (_) {}
  }

  static Future<void> _send(Map<String, Object> row) async {
    try {
      String? token;
      try {
        token = await _accessToken().timeout(sendTimeout);
      } catch (_) {
        token = null;
      }
      final hasToken = token != null && token.isNotEmpty;
      final status = await _post(row, hasToken ? token : _anonKey);
      // Sessão vencida: tenta uma vez como anônimo.
      if (hasToken && (status == 401 || status == 403)) await _post(row, _anonKey);
    } catch (_) {}
  }

  static Future<int> _post(Map<String, Object> row, String bearer) async {
    final client = _client;
    final uri = Uri.parse('$_url/rest/v1/rpg_app_errors');
    final headers = {
      'apikey': _anonKey,
      'Authorization': 'Bearer $bearer',
      'Content-Type': 'application/json',
      'Prefer': 'return=minimal',
    };
    final body = jsonEncode(row);
    final response = await (client == null ? http.post(uri, headers: headers, body: body) : client.post(uri, headers: headers, body: body)).timeout(sendTimeout);
    return response.statusCode;
  }

  static Future<String?> _sessionToken() async => (await CloudService.loadSession())?.accessToken;

  static final RegExp _email = RegExp(r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}');
  static final RegExp _jwt = RegExp(r'eyJ[A-Za-z0-9_\-]+\.[A-Za-z0-9_\-]+(\.[A-Za-z0-9_\-]*)?');
  static final RegExp _bearer = RegExp(r'Bearer\s+\S+', caseSensitive: false);

  /// Troca e-mails por "[email]" e tokens por "[token]".
  static String sanitize(String text) => text
      .replaceAll(_email, '[email]')
      .replaceAll(_bearer, 'Bearer [token]')
      .replaceAll(_jwt, '[token]');

  /// Corta em [max] caracteres (sem quebrar um caractere no meio).
  static String _cut(String text, int max) {
    final runes = text.runes;
    if (runes.length <= max) return text;
    return String.fromCharCodes(runes.take(max));
  }

  /// Texto curto que não identifica a pessoa. Ex.: "web android 412x915".
  static String platformLabel() {
    try {
      final view = PlatformDispatcher.instance.implicitView ??
          (PlatformDispatcher.instance.views.isEmpty ? null : PlatformDispatcher.instance.views.first);
      final size = view == null || view.devicePixelRatio <= 0 ? null : view.physicalSize / view.devicePixelRatio;
      final where = kIsWeb ? 'web' : 'app';
      final dims = size == null ? '' : ' ${size.width.round()}x${size.height.round()}';
      return '$where ${defaultTargetPlatform.name}$dims';
    } catch (_) {
      return kIsWeb ? 'web' : 'app';
    }
  }
}
