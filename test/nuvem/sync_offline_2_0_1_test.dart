// 2.0.1 — achado do PR #109: falha de sincronização por falta de internet
// (sem conexão ou tempo esgotado) não gera relatório de erro; uma falha da
// nuvem (ex.: HTTP 500) continua gerando.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/cloud_service.dart';
import 'package:rpg_sheet_app/services/error_reporter.dart';
import 'package:rpg_sheet_app/utils/error_message.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _reports = <Map<String, dynamic>>[];

Future<void> _flush() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Sincroniza com a nuvem respondendo por [cloud] e devolve o status.
Future<String> _sync(Future<http.Response> Function(http.Request) cloud) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'cloud_access_token': 'abc', 'cloud_user_id': 'u1'});
  _reports.clear();
  ErrorReporter.reset();
  ErrorReporter.install(
    url: 'https://relatorios.test',
    anonKey: 'k',
    accessToken: () async => null,
    client: MockClient((request) async {
      _reports.add(Map<String, dynamic>.from(jsonDecode(request.body) as Map));
      return http.Response('', 201);
    }),
  );
  final state = AppState();
  await state.load();
  final status = await http.runWithClient(() => state.syncNow(silent: true), () => MockClient(cloud));
  await _flush();
  return status;
}

void main() {
  tearDown(ErrorReporter.reset);

  test('sem internet (ClientException): falha sem relatório', () async {
    final status = await _sync((_) async => throw http.ClientException('sem internet'));
    expect(status, 'Falha na sincronização');
    expect(_reports, isEmpty);
  });

  test('tempo esgotado (TimeoutException): falha sem relatório', () async {
    final status = await _sync((_) async => throw TimeoutException('sem resposta'));
    expect(status, 'Falha na sincronização');
    expect(_reports, isEmpty);
  });

  test('erro da nuvem (HTTP 500): falha com um relatório', () async {
    final status = await _sync((_) async => http.Response('{"message":"erro"}', 500));
    expect(status, 'Falha na sincronização');
    expect(_reports, hasLength(1));
    expect(_reports.single['kind'], 'manual');
    expect(_reports.single['message'], contains('Falha na sincronização'));
  });

  test('isConnectionError: conexão sim; erro da nuvem não', () {
    expect(CloudService.isConnectionError(http.ClientException('x')), isTrue);
    expect(CloudService.isConnectionError(TimeoutException('x')), isTrue);
    expect(CloudService.isConnectionError(AppMessageException(CloudService.offlineMessage)), isTrue);
    expect(CloudService.isConnectionError(AppMessageException(CloudService.timeoutMessage)), isTrue);
    expect(CloudService.isConnectionError(AppMessageException('Erro 500')), isFalse);
    expect(CloudService.isConnectionError(StateError('x')), isFalse);
  });
}
