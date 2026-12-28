// 2.18.0+240 — Bloco 4, internet fraca na abertura: com sessão salva e
// acesso validado há menos de 7 dias, o AccessGate abre o app na hora e
// confirma em segundo plano (sem acesso ou sessão expirada: volta para a tela
// de acesso; falha de rede: continua no app).
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/screens/auth/access_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object> _session({Duration? validatedAgo}) => {
      'cloud_access_token': 'token-de-teste',
      'cloud_refresh_token': '',
      'cloud_user_id': 'u1',
      'cloud_email': 'a@b.c',
      'cloud_is_anonymous': false,
      if (validatedAgo != null) ...{
        'cloud_access_validated_at': DateTime.now().toUtc().subtract(validatedAgo).toIso8601String(),
        'cloud_access_validated_user': 'u1',
      },
    };

const _json = {'content-type': 'application/json; charset=utf-8'};

Future<void> _gate(WidgetTester tester) => tester.pumpWidget(MaterialApp(theme: buildAppTheme('abyss', false), home: const AccessGate(child: Text('app'))));

void main() {
  group('Bloco 4: acesso recente com internet fraca', () {
    testWidgets('rede lenta: abre na hora; a rede falha depois: continua no app', (tester) async {
      SharedPreferences.setMockInitialValues(_session(validatedAgo: const Duration(days: 2)));
      final answer = Completer<http.Response>();
      await http.runWithClient(() async {
        await _gate(tester);
        await tester.pump();
        await tester.pump();
        expect(find.text('app'), findsOneWidget, reason: 'abriu sem esperar o servidor');
        answer.completeError(http.ClientException('sem rede'));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('app'), findsOneWidget);
        await tester.pump(const Duration(seconds: 13));
      }, () => MockClient((request) => answer.future));
    });

    testWidgets('o servidor diz que não há acesso: volta para a tela de acesso', (tester) async {
      SharedPreferences.setMockInitialValues(_session(validatedAgo: const Duration(days: 2)));
      await http.runWithClient(() async {
        await _gate(tester);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('app'), findsNothing);
        expect(find.text('Entrar'), findsWidgets);
      }, () => MockClient((request) async => http.Response('false', 200, headers: _json)));
    });

    testWidgets('sessão expirada (401): volta para a tela de acesso e a sessão sai', (tester) async {
      SharedPreferences.setMockInitialValues(_session(validatedAgo: const Duration(days: 2)));
      await http.runWithClient(() async {
        await _gate(tester);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('app'), findsNothing);
        expect(find.text(sessionExpiredMessage), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('cloud_access_token'), isNull);
      }, () => MockClient((request) async => http.Response(jsonEncode({'message': 'JWT expired'}), 401, headers: _json)));
    });

    testWidgets('sem validação recente (8 dias): espera o servidor, como antes', (tester) async {
      SharedPreferences.setMockInitialValues(_session(validatedAgo: const Duration(days: 8)));
      final answer = Completer<http.Response>();
      await http.runWithClient(() async {
        await _gate(tester);
        await tester.pump();
        await tester.pump();
        expect(find.text('app'), findsNothing, reason: 'ainda conferindo');
        expect(find.byKey(const ValueKey('access-gate-loading')), findsOneWidget);
        answer.complete(http.Response('true', 200, headers: _json));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('app'), findsOneWidget);
      }, () => MockClient((request) => answer.future));
    });

    testWidgets('primeira entrada (sem sessão): tela de acesso, sem chamar o servidor', (tester) async {
      SharedPreferences.setMockInitialValues({});
      var calls = 0;
      await http.runWithClient(() async {
        await _gate(tester);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Entrar'), findsWidgets);
        expect(calls, 0);
      }, () => MockClient((request) async {
            calls++;
            return http.Response('true', 200, headers: _json);
          }));
    });
  });
}
