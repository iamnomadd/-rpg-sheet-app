// 2.0.0 — monitoramento de erros (public.rpg_app_errors): POST com os
// headers certos e só as colunas permitidas, sem conteúdo da pessoa, com
// limites (cortes, deduplicação, 10 por abertura), sem exceção em falhas e
// com o interruptor de Configurações.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/core/app_version.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/settings/sync_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/error_reporter.dart';
import 'package:rpg_sheet_app/services/safe_items.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _url = 'https://exemplo.supabase.test';
const _anon = 'chave-anon-de-teste';

final _requests = <http.Request>[];

/// Liga o envio com um MockClient. [respond] decide a resposta.
void _install({String? token, Future<http.Response> Function(http.Request)? respond, String url = _url, String anon = _anon}) {
  _requests.clear();
  ErrorReporter.reset();
  ErrorReporter.install(
    url: url,
    anonKey: anon,
    accessToken: () async => token,
    client: MockClient((request) async {
      _requests.add(request);
      return respond == null ? http.Response('', 201) : respond(request);
    }),
  );
}

Map<String, dynamic> _row(int i) => Map<String, dynamic>.from(jsonDecode(_requests[i].body) as Map);

/// Deixa os envios (assíncronos) terminarem.
Future<void> _flush() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'auto_sync': false});
  });
  tearDown(ErrorReporter.reset);

  group('envio', () {
    test('POST em /rest/v1/rpg_app_errors com os headers certos e só as colunas permitidas (sem user_id)', () async {
      _install(token: 'token-da-sessao');
      ErrorReporter.currentScreen = 'systems';
      ErrorReporter.report('flutter', StateError('quebrou'), StackTrace.fromString('#0 main (file.dart:1)\n#1 outro'));
      await _flush();

      expect(_requests, hasLength(1));
      final r = _requests.single;
      expect(r.method, 'POST');
      expect(r.url.toString(), '$_url/rest/v1/rpg_app_errors');
      expect(r.headers['apikey'], _anon);
      expect(r.headers['Authorization'], 'Bearer token-da-sessao');
      expect(r.headers['Content-Type'], startsWith('application/json'));
      expect(r.headers['Prefer'], 'return=minimal');

      final row = _row(0);
      expect(row.keys.toSet(), {'session_id', 'app_version', 'kind', 'screen', 'message', 'stack', 'platform'});
      expect(row, isNot(contains('user_id')));
      expect(row, isNot(contains('created_at')));
      expect(row['kind'], 'flutter');
      expect(row['screen'], 'systems');
      expect(row['message'], contains('quebrou'));
      expect(row['stack'], startsWith('#0 main'));
      expect(row['app_version'], appVersionWithBuild);
      expect(row['app_version'], matches(RegExp(r'^\d+\.\d+\.\d+\+\d+$')));
      expect((row['session_id'] as String).length, inInclusiveRange(1, 64));
      expect(row['platform'], isNot(isEmpty));
      expect((row['platform'] as String).length, lessThanOrEqualTo(160));
    });

    test('sem sessão, Authorization usa a chave anon; sessão vencida (401) tenta uma vez como anônimo', () async {
      _install();
      ErrorReporter.report('manual', 'falha', null);
      await _flush();
      expect(_requests.single.headers['Authorization'], 'Bearer $_anon');

      _install(token: 'vencido', respond: (r) async => http.Response('', r.headers['Authorization'] == 'Bearer vencido' ? 401 : 201));
      ErrorReporter.report('manual', 'outra falha', null);
      await _flush();
      expect(_requests.map((r) => r.headers['Authorization']), ['Bearer vencido', 'Bearer $_anon']);
    });

    test('session_id é o mesmo na abertura inteira', () async {
      _install();
      ErrorReporter.report('manual', 'a', null);
      ErrorReporter.report('manual', 'b', null);
      await _flush();
      expect(_row(0)['session_id'], _row(1)['session_id']);
    });
  });

  group('conteúdo', () {
    test('e-mails viram "[email]" e tokens viram "[token]" (mensagem e stack)', () async {
      _install();
      ErrorReporter.report(
        'platform',
        Exception('falhou para ana.souza+rpg@exemplo.com.br com Bearer abc.def e eyJhbGciOi.eyJzdWIiOi.assinatura'),
        StackTrace.fromString('#0 login (contato@site.io)'),
      );
      await _flush();
      final row = _row(0);
      expect(row['message'], contains('[email]'));
      expect(row['message'], isNot(contains('@')));
      expect(row['message'], isNot(contains('abc.def')));
      expect(row['message'], isNot(contains('eyJ')));
      expect(row['stack'], '#0 login ([email])');
    });

    test('message cortada em 2000, stack em 4000 e screen em 100', () async {
      _install();
      ErrorReporter.report('flutter', 'x' * 5000, StackTrace.fromString('y' * 9000), screen: 's' * 300);
      await _flush();
      final row = _row(0);
      expect((row['message'] as String).length, 2000);
      expect((row['stack'] as String).length, 4000);
      expect((row['screen'] as String).length, 100);
    });

    test('mensagem vazia vira um texto genérico (o banco exige 1 caractere)', () async {
      _install();
      ErrorReporter.report('manual', '', null);
      await _flush();
      expect(_row(0)['message'], isNotEmpty);
      expect(_row(0), isNot(contains('stack')));
    });

    test('kind fora da lista vira manual', () async {
      _install();
      ErrorReporter.report('outro', 'x', null);
      await _flush();
      expect(_row(0)['kind'], 'manual');
    });

    test('itens ilegíveis no carregamento: só quantidade e tipo', () {
      final warning = LoadWarning(skipped: {'characters': 2}, unreadableLists: {'campaigns'}, errors: ['FormatException: Ana Souza']);
      final text = loadWarningReport(warning);
      expect(text, contains('characters: 2 ilegíveis'));
      expect(text, contains('campaigns: lista ilegível'));
      expect(text, contains('erros inesperados: 1'));
      expect(text, isNot(contains('Ana')));
    });
  });

  group('limites', () {
    test('o mesmo erro (kind + message + 1ª linha do stack) vai uma vez por abertura', () async {
      _install();
      final stack = StackTrace.fromString('#0 a\n#1 b');
      for (var i = 0; i < 5; i++) {
        ErrorReporter.report('flutter', 'igual', stack);
      }
      ErrorReporter.report('platform', 'igual', stack);
      ErrorReporter.report('flutter', 'igual', StackTrace.fromString('#0 outro lugar'));
      await _flush();
      expect(_requests, hasLength(3));
    });

    test('no máximo 10 envios por abertura', () async {
      _install();
      for (var i = 0; i < 25; i++) {
        ErrorReporter.report('manual', 'erro $i', null);
      }
      await _flush();
      expect(_requests, hasLength(10));
    });
  });

  group('falhas do envio', () {
    test('erro de rede não lança (descarta)', () async {
      _install(respond: (_) async => throw http.ClientException('sem internet'));
      expect(() => ErrorReporter.report('manual', 'x', null), returnsNormally);
      await _flush();
      expect(_requests, hasLength(1));
    });

    test('resposta de erro do servidor não lança', () async {
      _install(respond: (_) async => http.Response('{"message":"recusado"}', 400));
      ErrorReporter.report('manual', 'x', null);
      await _flush();
      expect(_requests, hasLength(1));
    });

    testWidgets('servidor que não responde: desiste em 5 s, sem exceção', (tester) async {
      final never = Completer<http.Response>();
      _install(respond: (_) => never.future);
      ErrorReporter.report('manual', 'x', null);
      await tester.pump(const Duration(seconds: 6));
      expect(tester.takeException(), isNull);
      expect(_requests, hasLength(1));
    });
  });

  group('desligado', () {
    test('interruptor desligado: nenhum envio; a escolha fica salva', () async {
      _install();
      await ErrorReporter.setEnabled(false);
      ErrorReporter.report('manual', 'x', null);
      await _flush();
      expect(_requests, isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(ErrorReporter.enabledPrefsKey), isFalse);
    });

    test('sem URL ou sem chave: nenhum envio', () async {
      _install(url: '');
      ErrorReporter.report('manual', 'x', null);
      _install(anon: '  ');
      ErrorReporter.report('manual', 'x', null);
      await _flush();
      expect(_requests, isEmpty);
    });

    test('sem install (testes e modo de desenvolvimento): nenhum envio', () async {
      ErrorReporter.reset();
      expect(ErrorReporter.configured, isFalse);
      expect(() => ErrorReporter.report('manual', 'x', null), returnsNormally);
    });

    test('a preferência salva desligada é lida no install', () async {
      SharedPreferences.setMockInitialValues({ErrorReporter.enabledPrefsKey: false});
      _install();
      await _flush();
      expect(ErrorReporter.enabled.value, isFalse);
    });
  });

  group('interface', () {
    testWidgets('Configurações > Dados e sincronização: "Enviar relatórios de erro" ligado por padrão; desligar salva', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = AppState();
      await state.load();
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('classic', false), home: const SyncScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Enviar relatórios de erro'), findsOneWidget);
      expect(find.text('Ajuda a encontrar falhas. Não envia suas fichas.'), findsOneWidget);
      final tile = find.byKey(const ValueKey('error-reports-switch'));
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      await tester.tap(tile);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(ErrorReporter.enabledPrefsKey), isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('currentScreen segue a aba principal', (tester) async {
      final state = AppState();
      await state.setMasterToolsEnabled(true);
      final controller = PageController();
      final index = ValueNotifier<int>(0);
      addTearDown(controller.dispose);
      addTearDown(index.dispose);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: buildAppTheme('classic', false),
          home: MainTabsShell(controller: controller, index: index, pageBuilder: (role) => Center(child: Text('Página $role'))),
        ),
      ));
      await tester.pumpAndSettle();
      expect(ErrorReporter.currentScreen, 'characters');
      for (final (label, role) in const [('Sistemas', 'systems'), ('Mestre', 'campaigns'), ('Config.', 'settings'), ('Fichas', 'characters')]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(ErrorReporter.currentScreen, role);
      }
    });

    testWidgets('currentScreen na ficha é "ficha/<id da aba>" (sem nome) e volta ao fechar', (tester) async {
      final state = AppState();
      await state.load();
      state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força'], resources: ['Vida']));
      state.characters.add(Character(id: 'p1', name: 'Ana Souza', systemId: 'sys', resourceValues: {'Vida': 10}, resourceMaxValues: {'Vida': 10}));
      ErrorReporter.currentScreen = 'characters';
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(navigatorKey: navigator, theme: buildAppTheme('classic', false), home: const Scaffold(body: Text('Início'))),
      ));
      navigator.currentState!.push(MaterialPageRoute(builder: (_) => const CharacterScreen(characterId: 'p1')));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(ErrorReporter.currentScreen, 'ficha/general');
      await tester.tap(find.text('Inventário').first);
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(ErrorReporter.currentScreen, 'ficha/inventory');
      expect(ErrorReporter.currentScreen, isNot(contains('Ana')));
      navigator.currentState!.pop();
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(ErrorReporter.currentScreen, 'characters');
    });
  });
}
