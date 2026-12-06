// 1.3.109 — o app sempre abre em Fichas: o endereço comum da página não é
// tratado como retorno de autenticação (não renova a sessão, não troca de
// aba e não mostra "E-mail confirmado...").
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _links = MethodChannel('com.llfbandit.app_links/messages');

Future<({List<String> requests, MainTabsShell shell})> _openApp(WidgetTester tester, String initialLink) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_links, (call) async => call.method == 'getInitialLink' ? initialLink : null);
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_links, null));
  SharedPreferences.setMockInitialValues({
    'auto_sync': false,
    'reduce_animations': true,
    'master_tools_enabled': true,
    'cloud_access_token': 'token-de-teste',
    'cloud_refresh_token': 'refresh-de-teste',
    'cloud_user_id': 'u1',
    'cloud_email': 'ana@exemplo.com',
    'cloud_is_anonymous': false,
  });
  final requests = <String>[];
  final client = MockClient((request) async {
    requests.add(request.url.path);
    if (request.url.path.endsWith('/rpc/has_rpg_app_access')) return http.Response('true', 200, headers: {'content-type': 'application/json'});
    return http.Response(jsonEncode({'id': 'u1', 'email': 'ana@exemplo.com', 'is_anonymous': false}), 200, headers: {'content-type': 'application/json'});
  });
  await http.runWithClient(() async {
    await tester.pumpWidget(ChangeNotifierProvider(create: (_) => AppState()..load(), child: const RpgSheetApp()));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }, () => client);
  return (requests: requests, shell: tester.widget<MainTabsShell>(find.byType(MainTabsShell)));
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('isAuthCallbackUri', () {
    test('endereço comum: não é retorno de autenticação', () {
      expect(isAuthCallbackUri(Uri.parse('https://site/')), isFalse);
      expect(isAuthCallbackUri(Uri.parse('https://site/#/')), isFalse);
      expect(isAuthCallbackUri(Uri.parse('rpgsheet://auth-callback')), isFalse);
    });

    test('com parâmetros de callback: é retorno de autenticação', () {
      expect(isAuthCallbackUri(Uri.parse('https://site/#access_token=abc&refresh_token=def&type=signup')), isTrue);
      expect(isAuthCallbackUri(Uri.parse('https://site/?code=123')), isTrue);
      expect(isAuthCallbackUri(Uri.parse('https://site/#error=access_denied&error_description=Link+expirado')), isTrue);
      expect(isAuthCallbackUri(Uri.parse('https://site/?error_description=Link+expirado')), isTrue);
      expect(isAuthCallbackUri(Uri.parse('rpgsheet://auth-callback#token_hash=x&type=email')), isTrue);
    });
  });

  testWidgets('abrir o app logado com endereço comum: fica em Fichas, sem aviso de confirmação e sem renovar a sessão', (tester) async {
    // No teste (fora do web), o endereço comum do app é o deep link sem
    // parâmetros.
    final opened = await _openApp(tester, 'rpgsheet://auth-callback');
    expect(find.text('E-mail confirmado. Sua nuvem está protegida.'), findsNothing);
    expect(find.text('Confirmação recebida. Atualizando sua conta...'), findsNothing);
    expect(opened.requests.where((p) => p.endsWith('/auth/v1/user') || p.endsWith('/auth/v1/token')), isEmpty, reason: '${opened.requests}');
    expect(opened.shell.index.value, 0, reason: 'abre em Fichas');
    expect(opened.shell.controller.page, 0);
    await _finish(tester);
  });

  testWidgets('link de confirmação de verdade: continua indo para Config.', (tester) async {
    final opened = await _openApp(tester, 'rpgsheet://auth-callback#access_token=novo&refresh_token=r2&type=signup');
    // O aviso "E-mail confirmado..." não é conferido aqui: ele já não aparece
    // na main (anotado no PR da 1.3.109); este teste só garante que o link de
    // verdade continua levando para Config.
    expect(opened.shell.index.value, mainTabIndex('settings', masterToolsEnabled: true));
    await _finish(tester);
  });
}
