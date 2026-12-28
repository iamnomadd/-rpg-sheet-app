// 1.3.96 — item da nuvem que este aparelho não lê: cópia guardada, lista na
// Sincronização, "Manter na nuvem" não envia, "Enviar mesmo assim" (com
// confirmação) envia sem ele; a automática nunca envia sem ele; sem cópia
// guardada, não envia. A nuvem é simulada com MockClient (nada sai daqui).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/settings/sync_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ficha que o fromJson recusa (atributos num formato inesperado), com nome.
final _unreadable = <String, dynamic>{'id': 'c-123456789', 'name': 'Aaron', 'attributes': 'abc'};

class _FakeCloud {
  Map<String, dynamic>? payload;
  DateTime? updatedAt = DateTime.utc(2026, 11, 1, 12);
  final uploaded = <Map<String, dynamic>>[];

  _FakeCloud(this.payload);

  MockClient client() => MockClient((request) async {
        const json = {'content-type': 'application/json; charset=utf-8'};
        if (request.url.path.endsWith('/rest/v1/rpg_cloud_backups')) {
          if (request.method == 'GET') {
            final body = payload == null ? <Object>[] : [{'payload': payload, 'updated_at': updatedAt?.toIso8601String()}];
            return http.Response(jsonEncode(body), 200, headers: json);
          }
          // 2.18.0: envio condicional (PATCH com user_id e updated_at iguais ao
          // esperado). Sem a linha igual, nenhuma linha muda (conflito).
          if (request.method == 'PATCH') {
            const headers = {'content-type': 'application/json; charset=utf-8'};
            if (payload == null || request.url.queryParameters['updated_at'] != 'eq.${updatedAt?.toIso8601String()}') {
              return http.Response('[]', 200, headers: headers);
            }
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            payload = Map<String, dynamic>.from(body['payload'] as Map);
            uploaded.add(payload!);
            updatedAt = DateTime.parse(body['updated_at'] as String);
            return http.Response(jsonEncode([{'updated_at': updatedAt!.toIso8601String()}]), 200, headers: headers);
          }
          if (request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            payload = Map<String, dynamic>.from(body['payload'] as Map);
            uploaded.add(payload!);
            updatedAt = DateTime.parse(body['updated_at'] as String);
            return http.Response('', 201);
          }
        }
        if (request.url.path.endsWith('/rpc/set_rpg_master_patch')) return http.Response('false', 200, headers: json);
        return http.Response(jsonEncode({'message': 'chamada inesperada ${request.method} ${request.url}'}), 500, headers: json);
      });
}

const _session = <String, Object>{
  'cloud_access_token': 'token-de-teste',
  'cloud_refresh_token': '',
  'cloud_user_id': 'u1',
  'cloud_email': '',
  'cloud_is_anonymous': true,
};

_FakeCloud _cloud() => _FakeCloud({
      'backupSchema': 5,
      'characters': [Character(id: 'a', name: 'Ana').toJson(), _unreadable],
      'systems': <Object>[],
      'campaigns': <Object>[],
      'preferences': {'themeId': 'classic'},
      'deletedItems': <Object>[],
      'localChangedAt': '2026-11-01T12:00:00.000Z',
    });

/// Aparelho com uma ficha nova ('b'): a nuvem precisa recebê-la.
Future<AppState> _device() async {
  SharedPreferences.setMockInitialValues({..._session, 'auto_sync': false, 'characters': jsonEncode([Character(id: 'a', name: 'Ana').toJson(), Character(id: 'b', name: 'Bia').toJson()])});
  final state = AppState();
  await state.load();
  return state;
}

List<Object?> _cloudIds(_FakeCloud cloud) => [for (final c in cloud.payload!['characters'] as List) (c as Map)['id']];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a cópia do item é guardada, a lista tem o nome, nada é enviado e o status aponta a Sincronização', () async {
    final cloud = _cloud();
    await http.runWithClient(() async {
      final state = await _device();
      final status = await state.syncNow(silent: true);
      expect(status, 'Nada enviado: 1 item da nuvem não pôde ser lido. Veja em Sincronização.');
      expect(cloud.uploaded, isEmpty);
      expect(state.cloudUnreadableItems, ['Ficha: Aaron']);
      expect(state.cloudUnreadableCopied, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('characters_unreadable_backup')!), [_unreadable]);
      expect(state.unreadableCopies, contains('characters_unreadable_backup'));
    }, cloud.client);
  });

  test('a sincronização automática nunca envia sem o item', () async {
    final cloud = _cloud();
    await http.runWithClient(() async {
      final state = await _device();
      for (var i = 0; i < 3; i++) {
        await state.syncNow(silent: true, automatic: true);
      }
      expect(cloud.uploaded, isEmpty);
      expect(_cloudIds(cloud), contains('c-123456789'));
    }, cloud.client);
  });

  test('"Enviar mesmo assim" envia sem o item (com a cópia guardada); depois a lista some', () async {
    final cloud = _cloud();
    await http.runWithClient(() async {
      final state = await _device();
      await state.syncNow(silent: true);
      final message = await state.sendWithoutUnreadable();
      expect(cloud.uploaded, hasLength(1));
      expect(_cloudIds(cloud), unorderedEquals(['a', 'b']));
      expect(message, 'Alterações enviadas');
      expect(state.cloudUnreadableItems, isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('characters_unreadable_backup')!), [_unreadable], reason: 'a cópia continua');
    }, cloud.client);
  });

  test('sem conseguir guardar a cópia, "Enviar mesmo assim" não envia e avisa', () async {
    final cloud = _cloud();
    await http.runWithClient(() async {
      final state = await _device();
      state.writeStringOverride = (key, value) async => !key.contains('unreadable');
      await state.syncNow(silent: true);
      expect(state.cloudUnreadableCopied, isFalse);
      final message = await state.sendWithoutUnreadable();
      expect(message, 'Não foi possível guardar a cópia neste aparelho. Nada foi enviado.');
      expect(cloud.uploaded, isEmpty);
      expect(_cloudIds(cloud), contains('c-123456789'));
    }, cloud.client);
  });

  test('rótulos: com nome, sem nome (id curto) e de cada tipo', () {
    expect(AppState.unreadableItemLabel('characters', {'id': 'x', 'name': 'Aaron'}), 'Ficha: Aaron');
    expect(AppState.unreadableItemLabel('systems', {'id': 'a1b2c3d4e5', 'name': 5}), 'Sistema: Sem nome (a1b2c3)');
    expect(AppState.unreadableItemLabel('campaigns', 'texto'), 'Campanha: Sem nome');
    expect(AppState.unreadableStatus(2), 'Nada enviado: 2 itens da nuvem não puderam ser lidos. Veja em Sincronização.');
  });

  group('tela de Sincronização', () {
    Future<AppState> pumpSync(WidgetTester tester, _FakeCloud cloud) async {
      tester.view.physicalSize = const Size(600, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _device();
      await state.syncNow(silent: true);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(value: state, child: const MaterialApp(home: SyncScreen())));
      await tester.pumpAndSettle();
      return state;
    }

    testWidgets('o aviso lista o item; "Manter na nuvem" não envia', (tester) async {
      final cloud = _cloud();
      await http.runWithClient(() async {
        final state = await pumpSync(tester, cloud);
        final warning = find.byKey(const ValueKey('cloud-unreadable-warning'));
        expect(warning, findsOneWidget);
        expect(find.descendant(of: warning, matching: find.text('Estes itens da nuvem não puderam ser lidos neste aparelho:')), findsOneWidget);
        expect(find.descendant(of: warning, matching: find.text('• Ficha: Aaron')), findsOneWidget);
        expect(find.descendant(of: warning, matching: find.text('Uma cópia foi guardada neste aparelho e vai junto no backup exportado.')), findsOneWidget);
        expect(find.descendant(of: warning, matching: find.widgetWithText(OutlinedButton, 'Manter na nuvem')), findsOneWidget);
        expect(find.descendant(of: warning, matching: find.widgetWithText(FilledButton, 'Enviar mesmo assim')), findsOneWidget);
        await tester.tap(find.widgetWithText(OutlinedButton, 'Manter na nuvem'));
        await tester.pumpAndSettle();
        expect(cloud.uploaded, isEmpty);
        expect(_cloudIds(cloud), contains('c-123456789'));
        expect(warning, findsNothing);
        expect(state.syncStatus, 'Nada enviado: 1 item da nuvem não pôde ser lido. Veja em Sincronização.');
      }, cloud.client);
    });

    testWidgets('"Enviar mesmo assim" pede confirmação; cancelar não envia; confirmar envia sem o item', (tester) async {
      final cloud = _cloud();
      await http.runWithClient(() async {
        await pumpSync(tester, cloud);
        await tester.tap(find.widgetWithText(FilledButton, 'Enviar mesmo assim'));
        await tester.pumpAndSettle();
        expect(find.text('Estes itens serão removidos da nuvem. Uma cópia continua guardada neste aparelho.'), findsOneWidget);
        await tester.tap(find.widgetWithText(OutlinedButton, 'Cancelar'));
        await tester.pumpAndSettle();
        expect(cloud.uploaded, isEmpty);
        await tester.tap(find.widgetWithText(FilledButton, 'Enviar mesmo assim'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Enviar'));
        await tester.pumpAndSettle();
        expect(cloud.uploaded, hasLength(1));
        expect(_cloudIds(cloud), unorderedEquals(['a', 'b']));
        expect(find.byKey(const ValueKey('cloud-unreadable-warning')), findsNothing);
      }, cloud.client);
    });
  });
}
