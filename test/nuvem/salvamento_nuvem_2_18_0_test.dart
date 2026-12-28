// 2.18.0+240 — Bloco 2, salvamento e nuvem mais leves: imagens do personagem
// 2D em chave própria (com a migração do formato antigo), só as listas que
// mudaram são gravadas, a tela muda antes da gravação, consulta só do
// updated_at, envio condicional (PATCH), conflito, pedido durante a
// sincronização, espera de 4 s / 20 s e publishExistingShareCodes uma vez.
// A nuvem é simulada com um MockClient (http.runWithClient).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/character_publish_queue.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _png = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
Map<String, String> _images([String tag = '']) => {'normal': '$_png$tag', 'agony': '$_png${tag}a'};

const _session = <String, Object>{
  'cloud_access_token': 'token-de-teste',
  'cloud_refresh_token': '',
  'cloud_user_id': 'u1',
  'cloud_email': '',
  'cloud_is_anonymous': true,
};

/// Nuvem falsa com o formato de data do servidor (microssegundos, +00:00).
class _Cloud {
  Map<String, dynamic>? payload;
  String? stamp;
  int tick = 0;
  final requests = <String>[];
  int fullGets = 0, lightGets = 0, patches = 0, posts = 0;
  int bytesSent = 0;

  /// Chamado antes de responder um PATCH (simula outro aparelho no meio).
  void Function()? beforePatch;

  /// Segura a resposta do GET completo até completar.
  Completer<void>? holdFullGet;

  String _nextStamp() => '2026-12-01T12:00:${(++tick).toString().padLeft(2, '0')}.123456+00:00';

  void otherDeviceUploads(Map<String, dynamic> data) {
    payload = data;
    stamp = _nextStamp();
  }

  MockClient client() => MockClient((request) async {
        const json = {'content-type': 'application/json; charset=utf-8'};
        requests.add('${request.method} ${request.url.query}');
        bytesSent += request.bodyBytes.length;
        if (!request.url.path.endsWith('/rest/v1/rpg_cloud_backups')) {
          if (request.url.path.endsWith('/rpc/set_rpg_master_patch')) return http.Response('false', 200, headers: json);
          return http.Response(jsonEncode({'message': 'inesperado'}), 500, headers: json);
        }
        final select = request.url.queryParameters['select'] ?? '';
        if (request.method == 'GET') {
          if (select == 'updated_at') {
            lightGets++;
            return http.Response(jsonEncode(payload == null ? [] : [{'updated_at': stamp}]), 200, headers: json);
          }
          fullGets++;
          final hold = holdFullGet;
          if (hold != null) await hold.future;
          return http.Response(jsonEncode(payload == null ? [] : [{'payload': payload, 'updated_at': stamp}]), 200, headers: json);
        }
        if (request.method == 'PATCH') {
          patches++;
          beforePatch?.call();
          if (payload == null || request.url.queryParameters['updated_at'] != 'eq.$stamp') return http.Response('[]', 200, headers: json);
          payload = Map<String, dynamic>.from((jsonDecode(request.body) as Map)['payload'] as Map);
          stamp = _nextStamp();
          return http.Response(jsonEncode([{'updated_at': stamp}]), 200, headers: json);
        }
        if (request.method == 'POST') {
          posts++;
          payload = Map<String, dynamic>.from((jsonDecode(request.body) as Map)['payload'] as Map);
          stamp = _nextStamp();
          return http.Response(jsonEncode([{'updated_at': stamp}]), 201, headers: json);
        }
        return http.Response('{}', 500, headers: json);
      });
}

Map<String, dynamic> _sheet(String id, String name, {Map<String, String>? images, bool withField = true}) {
  final json = Character(id: id, name: name, systemId: 'generic', resourceValues: {'Vida': 10}, resourceMaxValues: {'Vida': 10}, customSpriteImages: images, customSpriteEnabled: images != null).toJson();
  if (!withField) json.remove('customSpriteImages');
  return json;
}

Future<AppState> _open(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, ...prefs});
  final state = AppState();
  await state.load();
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('imagens do personagem 2D em chave própria', () {
    test('formato antigo (campo no JSON): abre com as imagens e migra na próxima gravação', () async {
      final state = await _open({'characters': jsonEncode([_sheet('p1', 'Ana', images: _images())])});
      expect(state.characters.single.customSpriteImages, _images());
      await state.updateCharacter(state.characters.single);
      final prefs = await SharedPreferences.getInstance();
      final list = jsonDecode(prefs.getString('characters')!) as List;
      expect((list.single as Map).containsKey('customSpriteImages'), isFalse, reason: 'a lista local não leva o campo');
      expect(jsonDecode(prefs.getString(characterImagesKey('p1'))!), _images());
      final reopened = AppState();
      await reopened.load();
      expect(reopened.characters.single.customSpriteImages, _images());
    });

    test('formato novo: as imagens vêm da chave própria', () async {
      final state = await _open({
        'characters': jsonEncode([_sheet('p1', 'Ana', images: _images(), withField: false)]),
        characterImagesKey('p1'): jsonEncode(_images()),
      });
      expect(state.characters.single.customSpriteImages, _images());
    });

    test('campo presente e vazio: o formato antigo vale (a chave não é lida)', () async {
      final state = await _open({
        'characters': jsonEncode([_sheet('p1', 'Ana', images: {})]),
        characterImagesKey('p1'): jsonEncode(_images()),
      });
      expect(state.characters.single.customSpriteImages, isEmpty);
    });

    // Rodada 1 da revisão: a imagem que não cabe na chave própria vai dentro
    // da lista, e a lista é gravada mesmo assim (antes, a lista antiga ficava
    // e a mudança não era salva).
    test('espaço acabando na chave: as imagens novas vão dentro da lista e nada se perde', () async {
      final state = await _open({'characters': jsonEncode([_sheet('p1', 'Ana', images: _images())])});
      state.characters.single.customSpriteImages = _images('novo');
      state.characters.single.resourceValues['Vida'] = 4;
      state.writeStringOverride = (key, value) async {
        if (key.startsWith(characterImagesKeyPrefix)) throw Exception('QuotaExceededError');
        final prefs = await SharedPreferences.getInstance();
        return prefs.setString(key, value);
      };
      await state.updateCharacter(state.characters.single);
      expect(state.lastSaveFailed, isFalse, reason: 'a lista foi gravada: nada se perdeu');
      final prefs = await SharedPreferences.getInstance();
      final list = jsonDecode(prefs.getString('characters')!) as List;
      expect((list.single as Map)['customSpriteImages'], _images('novo'), reason: 'as imagens vão dentro da lista');
      expect(prefs.containsKey(characterImagesKey('p1')), isFalse);
      state.writeStringOverride = null;
      final reopened = AppState();
      await reopened.load();
      expect(reopened.characters.single.customSpriteImages, _images('novo'));
      expect(reopened.characters.single.resourceValues['Vida'], 4);
    });

    test('chave ilegível: abre com o personagem do tema e a chave não é apagada', () async {
      final state = await _open({
        'characters': jsonEncode([_sheet('p1', 'Ana', withField: false)]),
        characterImagesKey('p1'): '{isto não é json',
      });
      expect(state.characters.single.customSpriteImages, isEmpty);
      await state.updateCharacter(state.characters.single);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(characterImagesKey('p1')), '{isto não é json');
    });

    test('chave ilegível não apaga as imagens da nuvem', () async {
      final cloud = _Cloud()..otherDeviceUploads({
        'backupSchema': 5,
        'characters': [_sheet('p1', 'Ana', images: _images())..['updatedAt'] = '2026-01-01T00:00:00.000Z'],
        'systems': <Object>[],
        'campaigns': <Object>[],
        'deletedItems': <Object>[],
      });
      await http.runWithClient(() async {
        final state = await _open({
          ..._session,
          'characters': jsonEncode([_sheet('p1', 'Ana nova', withField: false)..['updatedAt'] = DateTime.now().toUtc().toIso8601String()]),
          characterImagesKey('p1'): '{ilegível',
        });
        await state.syncNow(silent: true);
        final inCloud = (cloud.payload!['characters'] as List).single as Map;
        expect(inCloud['name'], 'Ana nova', reason: 'a edição local mais nova vai');
        expect(inCloud['customSpriteImages'], _images(), reason: 'as imagens da nuvem ficam');
      }, cloud.client);
    });

    test('apagar a ficha e "Apagar todos os dados" removem a chave; o espaço conta as chaves novas', () async {
      final state = await _open({
        'characters': jsonEncode([_sheet('p1', 'Ana', images: _images(), withField: false), _sheet('p2', 'Bia', images: _images('b'), withField: false)]),
        characterImagesKey('p1'): jsonEncode(_images()),
        characterImagesKey('p2'): jsonEncode(_images('b')),
      });
      final prefs = await SharedPreferences.getInstance();
      final withImages = await state.projectedStorageUsage();
      expect(state.storageUsage, greaterThan(jsonEncode(_images()).length * 2));
      await state.deleteCharacter('p1');
      expect(prefs.containsKey(characterImagesKey('p1')), isFalse);
      expect(prefs.containsKey(characterImagesKey('p2')), isTrue);
      expect(await state.projectedStorageUsage(), lessThan(withImages));
      await state.clearAll();
      expect(prefs.getKeys().where((k) => k.startsWith(characterImagesKeyPrefix)), isEmpty);
    });

    test('o limite de imagens conta as chaves novas (projectedStorageUsage)', () async {
      final state = await _open({'characters': jsonEncode([_sheet('p1', 'Ana', withField: false)])});
      final before = await state.projectedStorageUsage();
      state.characters.single.customSpriteImages = {'normal': '$_png${'A' * 50000}'};
      expect(await state.projectedStorageUsage(), greaterThan(before + 50000));
    });

    test('.rpg, backup da nuvem e ficha compartilhada continuam com as imagens', () async {
      final state = await _open({'characters': jsonEncode([_sheet('p1', 'Ana', images: _images())])});
      final c = state.characters.single;
      expect(c.toJson()['customSpriteImages'], _images());
      expect(((state.cloudPayload()['characters'] as List).single as Map)['customSpriteImages'], _images());
      expect(sharedSnapshotFor(c.toJson())['customSpriteImages'], _images());
    });
  });

  group('gravação mais leve', () {
    test('grava só as listas que mudaram e as imagens só quando mudam', () async {
      final state = await _open({'characters': jsonEncode([_sheet('p1', 'Ana', images: _images(), withField: false)]), characterImagesKey('p1'): jsonEncode(_images())});
      await state.save();
      final written = <String>[];
      state.writeStringOverride = (key, value) async {
        written.add(key);
        return (await SharedPreferences.getInstance()).setString(key, value);
      };
      state.characters.single.resourceValues['Vida'] = 4;
      await state.updateCharacter(state.characters.single);
      expect(written, ['characters'], reason: 'sem sistemas, campanhas, exclusões nem imagens');
      written.clear();
      state.characters.single.customSpriteImages = _images('novo');
      await state.updateCharacter(state.characters.single);
      expect(written, [characterImagesKey('p1'), 'characters'], reason: 'imagens primeiro, depois a lista');
    });

    test('updateCharacter e updateCampaign avisam a tela antes de a gravação terminar', () async {
      final state = await _open({'characters': jsonEncode([_sheet('p1', 'Ana')])});
      final gate = Completer<void>();
      state.writeStringOverride = (key, value) async {
        await gate.future;
        return (await SharedPreferences.getInstance()).setString(key, value);
      };
      var notified = 0;
      state.addListener(() => notified++);
      state.characters.single.resourceValues['Vida'] = 3;
      final saving = state.updateCharacter(state.characters.single);
      await Future<void>.delayed(Duration.zero);
      expect(notified, greaterThan(0), reason: 'a tela já mudou');
      gate.complete();
      await saving;
      expect(state.lastSaveFailed, isFalse);
    });
  });

  group('sincronização leve', () {
    test('sem mudança na nuvem: só o updated_at, sem baixar; com alteração local: PATCH condicional', () async {
      final cloud = _Cloud();
      await http.runWithClient(() async {
        final state = await _open({..._session, 'characters': jsonEncode([_sheet('p1', 'Ana')])});
        expect(await state.syncNow(silent: true), 'Enviado para a nuvem');
        cloud.requests.clear();
        cloud.fullGets = 0;

        expect(await state.syncNow(silent: true), 'Tudo sincronizado');
        expect(cloud.fullGets, 0, reason: 'nada baixado');
        expect(cloud.lightGets, 1);
        expect(cloud.patches, 0);

        state.characters.single.resourceValues['Vida'] = 7;
        await state.updateCharacter(state.characters.single);
        final stamp = cloud.stamp;
        expect(await state.syncNow(silent: true), 'Alterações enviadas');
        expect(cloud.fullGets, 0);
        expect(cloud.patches, 1);
        final patch = cloud.requests.lastWhere((r) => r.startsWith('PATCH'));
        expect(Uri.splitQueryString(patch.substring(6))['updated_at'], 'eq.$stamp', reason: 'texto exato do updated_at');
        expect((((cloud.payload!['characters'] as List).single as Map)['resourceValues'] as Map)['Vida'], 7);

        // Uma nova abertura do app usa o mesmo updated_at guardado.
        cloud.requests.clear();
        final reopened = AppState();
        await reopened.load();
        expect(await reopened.syncNow(silent: true), 'Tudo sincronizado');
        expect(cloud.requests, hasLength(1));
      }, cloud.client);
    });

    test('outro aparelho mudou a nuvem: baixa e junta (caminho completo)', () async {
      final cloud = _Cloud();
      await http.runWithClient(() async {
        final state = await _open({..._session, 'characters': jsonEncode([_sheet('p1', 'Ana')])});
        await state.syncNow(silent: true);
        final other = Map<String, dynamic>.from(cloud.payload!);
        other['characters'] = [...other['characters'] as List, _sheet('p2', 'Bia')..['updatedAt'] = DateTime.now().toUtc().toIso8601String()];
        cloud.otherDeviceUploads(other);
        cloud.fullGets = 0;
        expect(await state.syncNow(silent: true), 'Atualizado pela nuvem');
        expect(cloud.fullGets, 1);
        expect(state.characters.map((c) => c.name), containsAll(['Ana', 'Bia']));
      }, cloud.client);
    });

    test('conflito no PATCH (a nuvem mudou no meio): refaz o ciclo completo uma vez e não perde nada', () async {
      final cloud = _Cloud();
      await http.runWithClient(() async {
        final state = await _open({..._session, 'characters': jsonEncode([_sheet('p1', 'Ana')])});
        await state.syncNow(silent: true);
        var once = false;
        cloud.beforePatch = () {
          if (once) return;
          once = true;
          final other = Map<String, dynamic>.from(cloud.payload!);
          other['characters'] = [...other['characters'] as List, _sheet('p2', 'Bia')..['updatedAt'] = DateTime.now().toUtc().toIso8601String()];
          cloud.otherDeviceUploads(other);
        };
        state.characters.single.level = 4;
        await state.updateCharacter(state.characters.single);
        cloud.fullGets = 0;
        expect(await state.syncNow(silent: true), 'Alterações enviadas');
        expect(cloud.fullGets, 1, reason: 'segunda tentativa baixa tudo');
        final names = [for (final c in cloud.payload!['characters'] as List) (c as Map)['name']];
        expect(names, containsAll(['Ana', 'Bia']));
        expect(((cloud.payload!['characters'] as List).firstWhere((c) => (c as Map)['id'] == 'p1') as Map)['level'], 4);
      }, cloud.client);
    });

    test('caminho completo quando não há valor guardado, sem backup, restauração pendente ou aparelho vazio', () async {
      final cloud = _Cloud();
      await http.runWithClient(() async {
        // Sem valor guardado: baixa (e, sem backup, envia).
        final state = await _open({..._session, 'characters': jsonEncode([_sheet('p1', 'Ana')])});
        await state.syncNow(silent: true);
        expect(cloud.fullGets, 1);
        expect(cloud.lightGets, 0);
        // Restauração pendente ("Apagar todos os dados"): sempre o completo.
        cloud.fullGets = 0;
        await state.clearAll();
        await state.syncNow(silent: true);
        expect(cloud.fullGets, 1);
        expect(state.characters.single.name, 'Ana', reason: 'a nuvem voltou');
      }, cloud.client);
    });

    test('alteração feita durante a sincronização: roda mais uma vez no fim, com o estado mais novo', () async {
      final cloud = _Cloud();
      await http.runWithClient(() async {
        final state = await _open({..._session, 'characters': jsonEncode([_sheet('p1', 'Ana')])});
        cloud.holdFullGet = Completer<void>();
        final first = state.syncNow(silent: true);
        await Future<void>.delayed(const Duration(milliseconds: 5));
        state.characters.single.level = 9;
        await state.updateCharacter(state.characters.single);
        // O pedido no meio não se perde.
        await state.syncNow(silent: true);
        cloud.holdFullGet!.complete();
        cloud.holdFullGet = null;
        await first;
        expect(((cloud.payload!['characters'] as List).single as Map)['level'], 9);
      }, cloud.client);
    });

    test('falha: não tenta de novo na hora; tenta ao voltar para o app', () async {
      var calls = 0;
      final failing = MockClient((request) async {
        calls++;
        return http.Response(jsonEncode({'message': 'fora do ar'}), 503, headers: {'content-type': 'application/json'});
      });
      await http.runWithClient(() async {
        final state = await _open({..._session, 'characters': jsonEncode([_sheet('p1', 'Ana')])});
        expect(await state.syncNow(silent: true), 'Falha na sincronização');
        final afterFailure = calls;
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(calls, afterFailure, reason: 'nenhuma nova tentativa sozinha');
        state.autoSync = true;
        state.retrySyncAfterFailure();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(calls, greaterThan(afterFailure));
      }, () => failing);
    });

    testWidgets('espera de 4 s sem alterações, no máximo 20 s; segundo plano envia na hora', (tester) async {
      final cloud = _Cloud();
      await http.runWithClient(() async {
        SharedPreferences.setMockInitialValues({..._session, 'auto_sync': true, 'characters': jsonEncode([_sheet('p1', 'Ana')])});
        final state = AppState();
        await state.load();
        Future<void> elapse(int ms) async {
          for (var left = ms; left > 0; left -= 100) {
            await tester.pump(Duration(milliseconds: left < 100 ? left : 100));
          }
        }

        await elapse(2000); // sincronização da abertura
        final start = cloud.requests.length;
        state.characters.single.level = 2;
        await state.updateCharacter(state.characters.single);
        await elapse(3900);
        expect(cloud.requests.length, start, reason: 'ainda esperando os 4 s');
        await elapse(200);
        expect(cloud.requests.length, greaterThan(start));

        // Alterações a cada 3 s: sai no máximo 20 s depois da primeira.
        await elapse(1000);
        final mid = cloud.requests.length;
        for (var i = 0; i < 6; i++) {
          state.characters.single.level = 10 + i;
          await state.updateCharacter(state.characters.single);
          await elapse(3000);
        }
        expect(cloud.requests.length, mid, reason: '18 s: ainda dentro dos 20 s');
        state.characters.single.level = 30;
        await state.updateCharacter(state.characters.single);
        await elapse(2100);
        expect(cloud.requests.length, greaterThan(mid), reason: '20 s depois da primeira');

        // Segundo plano: o que está esperando vai na hora.
        await elapse(1000);
        final bg = cloud.requests.length;
        state.characters.single.level = 40;
        await state.updateCharacter(state.characters.single);
        await state.flushPendingSync();
        await elapse(100);
        expect(cloud.requests.length, greaterThan(bg));
        await elapse(30000);
      }, cloud.client);
    });

    test('publishExistingShareCodes respeita o limite da ficha compartilhada e roda uma vez por abertura', () async {
      final big = {'normal': '$_png${'A' * (sharedSnapshotMaxBytes + 10)}'};
      final state = await _open({'characters': jsonEncode([_sheet('p1', 'Ana', images: big)..['shareCode'] = 'ABC123'])});
      final sent = <Map<String, dynamic>>[];
      state.sharedCharacterPublisherOverride = (snapshot, code) async => sent.add(snapshot);
      await state.publishExistingShareCodes();
      await state.publishExistingShareCodes();
      expect(sent, hasLength(1));
      expect(sent.single.containsKey('customSpriteImages'), isFalse, reason: 'acima do limite vai sem as imagens');
    });
  });

  // Rodada 1 da revisão (ALTO 1): espaço total limitado, como o localStorage.
  group('migração com espaço limitado', () {
    Map<String, String> big(String tag, int chars) => {
          for (final pose in ['normal', 'agony', 'critical', 'incapacitated']) pose: 'data:image/png;base64,$tag${'A' * (chars ~/ 4)}',
        };

    /// Grava respeitando um limite total (soma dos textos guardados).
    Future<bool> Function(String, String) limited(int limit, {List<String>? writes}) => (key, value) async {
          final prefs = await SharedPreferences.getInstance();
          var used = 0;
          for (final k in prefs.getKeys()) {
            if (k == key) continue;
            final v = prefs.get(k);
            used += k.length + (v is String ? v.length : 8);
          }
          if (used + key.length + value.length > limit) throw Exception('QuotaExceededError');
          writes?.add(key);
          return prefs.setString(key, value);
        };

    int usage(SharedPreferences prefs) => prefs.getKeys().fold(0, (sum, k) {
          final v = prefs.get(k);
          return sum + k.length + (v is String ? v.length : 8);
        });

    test('4 fichas de 650 KB no formato antigo: migram ficha a ficha e a mudança de vida fica salva', () async {
      final sheets = [for (var i = 1; i <= 4; i++) _sheet('p$i', 'Ficha $i', images: big('$i', 650000))];
      final state = await _open({'characters': jsonEncode(sheets)});
      final prefs = await SharedPreferences.getInstance();
      // Cabe o formato antigo mais o espaço de UMA ficha (não o de todas).
      final limit = usage(prefs) + 700000;
      final writes = <String>[];
      state.writeStringOverride = limited(limit, writes: writes);
      state.characters.first.resourceValues['Vida'] = 3;
      await state.updateCharacter(state.characters.first);
      expect(state.lastSaveFailed, isFalse);
      // Uma chave por vez, com a lista regravada entre elas.
      final keys = writes.where((k) => k.startsWith(characterImagesKeyPrefix)).toList();
      expect(keys, [for (var i = 1; i <= 4; i++) characterImagesKey('p$i')]);
      for (var i = 1; i < 4; i++) {
        final between = writes.sublist(writes.indexOf(keys[i - 1]) + 1, writes.indexOf(keys[i]));
        expect(between, contains('characters'), reason: 'a lista sai das imagens antes da próxima ficha');
      }
      expect(usage(prefs), lessThanOrEqualTo(limit));
      state.writeStringOverride = null;
      final reopened = AppState();
      await reopened.load();
      expect(reopened.characters.first.resourceValues['Vida'], 3);
      for (var i = 0; i < 4; i++) {
        expect(reopened.characters[i].customSpriteImages, big('${i + 1}', 650000));
      }
      final list = jsonDecode(prefs.getString('characters')!) as List;
      expect(list.every((c) => !(c as Map).containsKey('customSpriteImages')), isTrue, reason: 'todas migraram');
    });

    test('3 fichas de 1.200 KB e espaço para nenhuma chave: a lista é gravada com as imagens dentro', () async {
      final sheets = [for (var i = 1; i <= 3; i++) _sheet('p$i', 'Ficha $i', images: big('$i', 1200000))];
      final state = await _open({'characters': jsonEncode(sheets)});
      final prefs = await SharedPreferences.getInstance();
      final limit = usage(prefs) + 50000;
      state.writeStringOverride = limited(limit);
      state.characters[1].resourceValues['Vida'] = 7;
      await state.updateCharacter(state.characters[1]);
      expect(state.lastSaveFailed, isFalse, reason: 'a lista foi gravada');
      expect(prefs.getKeys().where((k) => k.startsWith(characterImagesKeyPrefix)), isEmpty, reason: 'nenhuma chave parcial fica');
      // Próxima gravação não tenta de novo as mesmas imagens.
      final writes = <String>[];
      state.writeStringOverride = limited(limit, writes: writes);
      state.characters[1].resourceValues['Vida'] = 6;
      await state.updateCharacter(state.characters[1]);
      expect(writes.where((k) => k.startsWith(characterImagesKeyPrefix)), isEmpty);
      expect(writes, contains('characters'));
      state.writeStringOverride = null;
      final reopened = AppState();
      await reopened.load();
      expect(reopened.characters[1].resourceValues['Vida'], 6);
      for (var i = 0; i < 3; i++) {
        expect(reopened.characters[i].customSpriteImages, big('${i + 1}', 1200000));
      }
    });

    // 2.18.1: a marca de "não coube" não pode fazer a imagem sumir.
    test('imagem que não coube, removida e escolhida de novo: continua lá depois de reabrir', () async {
      final state = await _open({'characters': jsonEncode([_sheet('p1', 'Ana', withField: false)])});
      final prefs = await SharedPreferences.getInstance();
      final chosen = big('x', 200000);
      // A chave própria não cabe; a lista (com a imagem dentro) cabe.
      state.writeStringOverride = (key, value) async {
        if (key.startsWith(characterImagesKeyPrefix)) throw Exception('QuotaExceededError');
        return prefs.setString(key, value);
      };
      state.characters.single.customSpriteImages = Map.of(chosen);
      await state.updateCharacter(state.characters.single);
      state.characters.single.customSpriteImages = {};
      await state.updateCharacter(state.characters.single);
      state.characters.single.customSpriteImages = Map.of(chosen);
      await state.updateCharacter(state.characters.single);
      expect(state.lastSaveFailed, isFalse);
      state.writeStringOverride = null;
      final reopened = AppState();
      await reopened.load();
      expect(reopened.characters.single.customSpriteImages, chosen);
    });

    test('sem mudança nas imagens, gravar de novo não regrava a chave nem monta o JSON das imagens', () async {
      final state = await _open({
        'characters': jsonEncode([_sheet('p1', 'Ana', images: _images(), withField: false)]),
        characterImagesKey('p1'): jsonEncode(_images()),
      });
      final writes = <String>[];
      state.writeStringOverride = (key, value) async {
        writes.add(key);
        return (await SharedPreferences.getInstance()).setString(key, value);
      };
      // Mapa novo com os mesmos textos (como depois de uma cópia da ficha).
      state.characters.single.customSpriteImages = Map.of(_images());
      state.characters.single.resourceValues['Vida'] = 2;
      await state.updateCharacter(state.characters.single);
      expect(writes.where((k) => k.startsWith(characterImagesKeyPrefix)), isEmpty);
      expect(writes, contains('characters'));
      final src = File('lib/services/app_state_images.dart').readAsStringSync();
      final writer = src.substring(src.indexOf('_writeCharacters('), src.indexOf('_restoreUnreadableImagesFromCloud('));
      expect(RegExp(r'jsonEncode\(').allMatches(writer).length, 1, reason: 'só ao gravar uma chave');
    });
  });

  // Rodada 1 da revisão (BAIXO 2 e 3).
  group('ajustes da revisão', () {
    test('chave ilegível e imagens na nuvem: as imagens voltam para o aparelho e a próxima sincronização é leve', () async {
      final cloud = _Cloud()..otherDeviceUploads({
        'backupSchema': 5,
        'characters': [_sheet('p1', 'Ana', images: _images())..['updatedAt'] = '2026-01-01T00:00:00.000Z'],
        'systems': <Object>[],
        'campaigns': <Object>[],
        'deletedItems': <Object>[],
      });
      await http.runWithClient(() async {
        final state = await _open({
          ..._session,
          'characters': jsonEncode([_sheet('p1', 'Ana', withField: false)..['updatedAt'] = '2026-01-01T00:00:00.000Z']),
          characterImagesKey('p1'): '{ilegível',
        });
        await state.syncNow(silent: true);
        expect(state.characters.single.customSpriteImages, _images());
        final prefs = await SharedPreferences.getInstance();
        expect(jsonDecode(prefs.getString(characterImagesKey('p1'))!), _images(), reason: 'gravadas no aparelho');
        final fullBefore = cloud.fullGets;
        await state.syncNow(silent: true);
        expect(cloud.fullGets, fullBefore, reason: 'sem chave ilegível: caminho leve');
        expect(cloud.lightGets, greaterThan(0));
        final reopened = AppState();
        await reopened.load();
        expect(reopened.characters.single.customSpriteImages, _images());
      }, cloud.client);
    });

    test('publishExistingShareCodes: falha de rede tenta de novo na próxima chamada; depois de dar certo, não repete', () async {
      final state = await _open({'characters': jsonEncode([_sheet('p1', 'Ana')..['shareCode'] = 'ABC123'])});
      var calls = 0;
      var fail = true;
      state.sharedCharacterPublisherOverride = (snapshot, code) async {
        calls++;
        if (fail) throw http.ClientException('sem rede');
      };
      await state.publishExistingShareCodes();
      fail = false;
      await state.publishExistingShareCodes();
      await state.publishExistingShareCodes();
      expect(calls, 2);
    });
  });
}
