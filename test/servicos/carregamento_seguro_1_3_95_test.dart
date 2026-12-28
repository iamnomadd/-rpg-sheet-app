// 1.3.95 — abertura segura dos dados salvos: item com problema é pulado (e
// guardado à parte), texto inválido não vira lista vazia gravada por cima,
// erro inesperado não prende a tela; restauração/merge da nuvem e importação
// leem item por item; a sincronização não sobe um backup menor por isso.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/rpg_file_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Item que o fromJson das três listas recusa (nome não é texto).
Map<String, dynamic> _bad(String id) => {'id': id, 'name': 5};

Map<String, dynamic> _item(String list, String id) => switch (list) {
      'characters' => Character(id: id, name: 'Ficha $id').toJson(),
      'systems' => RpgSystem(id: id, name: 'Sistema $id').toJson(),
      _ => Campaign(id: id, name: 'Campanha $id').toJson(),
    };

List<String> _ids(AppState state, String list) => switch (list) {
      'characters' => state.characters.map((c) => c.id).toList(),
      'systems' => state.systems.map((s) => s.id).where((id) => id.startsWith('meu')).toList(),
      _ => state.campaigns.map((c) => c.id).toList(),
    };

Future<AppState> _load(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, ...prefs});
  final state = AppState();
  await state.load();
  return state;
}

class _FakePicker extends FilePicker {
  final List<int> bytes;
  _FakePicker(this.bytes);

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async =>
      FilePickerResult([PlatformFile(name: 'arquivo.rpg', size: bytes.length, bytes: Uint8List.fromList(bytes))]);
}

/// Nuvem simulada (MockClient do pacote http): nada sai para o Supabase.
class _FakeCloud {
  Map<String, dynamic>? payload;
  DateTime? updatedAt;
  final uploaded = <Map<String, dynamic>>[];

  _FakeCloud(this.payload) : updatedAt = DateTime.utc(2026, 11, 1, 12);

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final list in ['characters', 'systems', 'campaigns']) {
    group(list, () {
      test('1 item com campo inválido entre 2 válidos: carrega os 2, avisa e guarda só o pulado', () async {
        final good = list == 'systems' ? ['meu1', 'meu2'] : ['a', 'b'];
        final state = await _load({list: jsonEncode([_item(list, good[0]), _bad('x'), _item(list, good[1])])});
        expect(state.loaded, isTrue);
        expect(_ids(state, list), good);
        expect(state.loadWarning, isNotNull);
        expect(state.loadWarning!.skipped[list], 1);
        final prefs = await SharedPreferences.getInstance();
        expect(jsonDecode(prefs.getString('${list}_unreadable_backup')!), [_bad('x')]);
        expect(state.unreadableCopies.keys, contains('${list}_unreadable_backup'));
        // Salvar grava os bons e não mexe na cópia.
        await state.save();
        expect(prefs.getString('${list}_unreadable_backup'), jsonEncode([_bad('x')]));
        expect(state.loadWarning!.detailLines.first, contains('1 item pulado'));
      });

      test('JSON inválido: lista vazia, loaded, aviso e cópia do texto original; o próximo save não apaga a cópia', () async {
        const broken = '[{"id": "a", "name": "Ana"';
        final state = await _load({list: broken});
        expect(state.loaded, isTrue);
        expect(_ids(state, list), isEmpty);
        expect(state.loadWarning!.unreadableLists, contains(list));
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('${list}_unreadable_backup'), broken);
        await state.save();
        expect(prefs.getString('${list}_unreadable_backup'), broken, reason: 'a cópia continua');
        expect(prefs.getString(list), isNot(broken));
        // Abrir de novo (já sem o problema) não apaga nem duplica a cópia.
        final again = AppState();
        await again.load();
        expect(again.loadWarning, isNull);
        expect(prefs.getString('${list}_unreadable_backup'), broken);
        expect(prefs.getKeys().where((k) => k.startsWith('${list}_unreadable_backup')), hasLength(1));
      });
    });
  }

  test('cópia diferente da existente não grava por cima: ganha um sufixo com a data', () async {
    final state = await _load({'characters': '{quebrado', 'characters_unreadable_backup': 'cópia antiga'});
    expect(state.loaded, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('characters_unreadable_backup'), 'cópia antiga');
    final extra = prefs.getKeys().where((k) => k.startsWith('characters_unreadable_backup_')).toList();
    expect(extra, hasLength(1));
    expect(prefs.getString(extra.single), '{quebrado');
  });

  test('sem conseguir guardar a cópia, a lista não é gravada (o original fica)', () async {
    SharedPreferences.setMockInitialValues({'auto_sync': false, 'characters': '{quebrado'});
    final state = AppState()..writeStringOverride = (key, value) async => !key.contains('unreadable');
    await state.load();
    expect(state.loadWarning!.saveBlocked, contains('characters'));
    state.writeStringOverride = null;
    await state.addCharacter(name: 'Nova');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('characters'), '{quebrado');
  });

  test('erro inesperado no load (preferência com tipo errado) libera a tela e carrega as fichas', () async {
    final state = await _load({'theme_id': 5, 'characters': jsonEncode([_item('characters', 'a')])});
    expect(state.loaded, isTrue);
    expect(state.characters.single.id, 'a');
    expect(state.loadWarning!.errors, isNotEmpty);
    expect(state.systems.any((s) => s.id == 'generic'), isTrue);
  });

  testWidgets('erro inesperado no load: a tela inicial sai do "carregando" e mostra o aviso', (tester) async {
    late AppState state;
    await tester.runAsync(() async => state = await _load({'theme_id': 5}));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(value: state, child: const MaterialApp(home: HomeScreen())));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const ValueKey('load-warning-banner')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('backup antigo e chaves locais com histórico de dados: carrega sem erro e as chaves somem ao salvar', () async {
    final state = await _load({
      'dice_history': jsonEncode([{'result': 20}]),
      'saved_rolls': jsonEncode([{'id': 'r', 'name': 'Ataque'}]),
      'characters': jsonEncode([_item('characters', 'a')]),
    });
    expect(state.loadWarning, isNull);
    await state.save();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('dice_history'), isFalse);
    expect(prefs.containsKey('saved_rolls'), isFalse);
    final skipped = await state.replaceFromBackup({
      ...state.cloudPayload(),
      'savedRolls': [{'id': 'r'}],
      'diceHistory': [{'result': 3}],
    });
    expect(skipped, 0);
    expect(state.characters.single.id, 'a');
  });

  group('restauração e merge da nuvem item por item', () {
    test('replaceFromBackup e restoreBackupSections pulam o item inválido e dizem quantos', () async {
      final state = await _load({});
      final data = {'characters': [_item('characters', 'a'), _bad('x')], 'systems': <Object>[], 'campaigns': [_item('campaigns', 'k')]};
      expect(await state.replaceFromBackup(data), 1);
      expect(state.characters.single.id, 'a');
      expect(state.campaigns.single.id, 'k');
      expect(await state.restoreBackupSections(data, restoreGameData: true, restorePreferences: false), 1);
      expect(state.characters.single.id, 'a');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('characters_unreadable_backup'), jsonEncode([_bad('x')]));
    });

    test('item da nuvem que este aparelho não lê: a sincronização não sobe um backup sem ele', () async {
      final cloud = _FakeCloud({
        'backupSchema': 5,
        'characters': [_item('characters', 'a'), _bad('c')],
        'systems': <Object>[],
        'campaigns': <Object>[],
        'preferences': {'themeId': 'classic'},
        'deletedItems': <Object>[],
        'localChangedAt': '2026-11-01T12:00:00.000Z',
      });
      await http.runWithClient(() async {
        final state = await _load({..._session, 'characters': jsonEncode([_item('characters', 'a'), _item('characters', 'b')])});
        final status = await state.syncNow(silent: true);
        expect(state.characters.map((c) => c.id), containsAll(['a', 'b']));
        // Nada que tire o 'c' da nuvem foi enviado.
        for (final payload in cloud.uploaded) {
          expect((payload['characters'] as List).map((c) => (c as Map)['id']), contains('c'));
        }
        expect(cloud.uploaded, isEmpty);
        // 1.3.96: o status diz quantos e aponta a tela de Sincronização.
        expect(status, 'Nada enviado: 1 item da nuvem não pôde ser lido. Veja em Sincronização.');
        expect((cloud.payload!['characters'] as List), hasLength(2));
      }, cloud.client);
    });

    test('item salvo ilegível neste aparelho que a nuvem tem: volta da nuvem e o envio não fica menor', () async {
      final cloud = _FakeCloud({
        'backupSchema': 5,
        'characters': [_item('characters', 'a'), _item('characters', 'c')],
        'systems': <Object>[],
        'campaigns': <Object>[],
        'preferences': {'themeId': 'classic'},
        'deletedItems': <Object>[],
        'localChangedAt': '2026-11-01T12:00:00.000Z',
      });
      await http.runWithClient(() async {
        final state = await _load({..._session, 'characters': jsonEncode([_item('characters', 'a'), _bad('c'), _item('characters', 'd')])});
        expect(state.characters.map((c) => c.id), ['a', 'd']);
        await state.syncNow(silent: true);
        expect(state.characters.map((c) => c.id), containsAll(['a', 'c', 'd']));
        for (final payload in cloud.uploaded) {
          expect((payload['characters'] as List).map((c) => (c as Map)['id']), containsAll(['a', 'c', 'd']));
        }
        expect((cloud.payload!['characters'] as List), hasLength(3));
      }, cloud.client);
    });

    test('cloudItemsMissingFrom: exclusão de propósito não conta; item sumido conta', () {
      final cloud = {'characters': [{'id': 'a'}, {'id': 'b'}], 'campaigns': [{'id': 'k'}]};
      final upload = {'characters': [{'id': 'a'}], 'campaigns': [{'id': 'k'}]};
      expect(AppState.cloudItemsMissingFrom(cloud, upload, const []), 1);
      expect(AppState.cloudItemsMissingFrom(cloud, upload, [{'kind': 'character', 'id': 'b'}]), 0);
      // Itens antigos sem id: compara as quantidades (no aparelho ficam com id '').
      expect(AppState.cloudItemsMissingFrom({'characters': [{'name': 'Sem id'}]}, {'characters': [{'id': '', 'name': 'Sem id'}]}, const []), 0);
      expect(AppState.cloudItemsMissingFrom({'characters': [{'name': 'Sem id'}]}, {'characters': <Object>[]}, const []), 1);
      // Algo que nem é um item conta (enviar o apagaria).
      expect(AppState.cloudItemsMissingFrom({'characters': ['texto']}, {'characters': <Object>[]}, const []), 1);
    });
  });

  group('importação manual', () {
    test('pacote de campanha com 1 ficha inválida importa a válida e informa 1 ignorado', () async {
      final state = await _load({});
      final file = {
        'format': RpgFileService.format,
        'formatVersion': RpgFileService.formatVersion,
        'type': 'campaign',
        'exportedAt': '2026-01-01T00:00:00Z',
        'data': {
          'campaign': {'id': 'c1', 'name': 'Mesa', 'characterIds': ['a']},
          'characters': [_item('characters', 'a'), _bad('x')],
          'systems': <Object>[],
        },
      };
      FilePicker.platform = _FakePicker(utf8.encode(jsonEncode(file)));
      final report = await RpgFileService.importWithReport(state);
      expect(report.type, 'campaign');
      expect(report.skipped, 1);
      expect(state.characters.map((c) => c.name), ['Ficha a']);
      expect(state.campaigns.single.name, 'Mesa');
      expect(ignoredItemsMessage(report.skipped), '1 item com problema foi ignorado.');
    });

    test('backup .rpg com 1 item inválido restaura os válidos e informa 1 ignorado; as cópias vão no backup', () async {
      final state = await _load({'characters': jsonEncode([_item('characters', 'a'), _bad('x')])});
      expect(state.unreadableCopies, isNotEmpty);
      final file = {
        'format': RpgFileService.format,
        'formatVersion': RpgFileService.formatVersion,
        'type': 'backup',
        'exportedAt': '2026-01-01T00:00:00Z',
        'data': {
          'characters': [_item('characters', 'b'), _bad('y')],
          'systems': <Object>[],
          'campaigns': <Object>[],
          'unreadableBackups': {'characters_unreadable_backup': 'de outro aparelho'},
        },
      };
      FilePicker.platform = _FakePicker(utf8.encode(jsonEncode(file)));
      final report = await RpgFileService.importWithReport(state);
      expect(report.type, 'backup');
      expect(report.skipped, 1);
      expect(state.characters.map((c) => c.id), ['b']);
      final prefs = await SharedPreferences.getInstance();
      final copies = prefs.getKeys().where(AppState.isUnreadableCopyKey).map(prefs.getString).toList();
      expect(copies, containsAll([jsonEncode([_bad('x')]), jsonEncode([_bad('y')]), 'de outro aparelho']));
    });

    test('o backup exportado leva as cópias guardadas', () {
      final source = File('lib/services/rpg_file_service.dart').readAsStringSync();
      final backup = source.substring(source.indexOf('static Future<void> exportBackup('), source.indexOf('static Future<Map<String, dynamic>?> pickBackupForRestore('));
      expect(backup, contains("'unreadableBackups'"));
    });
  });
}
