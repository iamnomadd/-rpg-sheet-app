// 1.3.99 — "Importar ficha" (RpgFileService.importCharacterOnly): só arquivo
// de ficha; sistema, campanha e backup não importam nada e explicam onde
// importar; arquivo inválido dá a mensagem genérica. importWithReport igual.
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/rpg_file_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePicker extends FilePicker {
  final List<int>? bytes;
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
      bytes == null ? null : FilePickerResult([PlatformFile(name: 'arquivo.rpg', size: bytes!.length, bytes: Uint8List.fromList(bytes!))]);
}

Map<String, dynamic> _envelope(String type, Map<String, dynamic> data) => {
      'format': RpgFileService.format,
      'formatVersion': RpgFileService.formatVersion,
      'type': type,
      'exportedAt': '2026-01-01T00:00:00Z',
      'data': data,
    };

void _pick(Object file) => FilePicker.platform = _FakePicker(utf8.encode(file is String ? file : jsonEncode(file)));

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({'auto_sync': false});
  final state = AppState();
  await state.load();
  return state;
}

Map<String, dynamic> _characterFile({String systemName = 'Sistema Padrão'}) => _envelope('character', {
      'system': RpgSystem(id: 'sys-orig', name: systemName, attributes: ['Força']).toJson(),
      'character': Character(id: 'orig', name: 'Lyra', systemId: 'sys-orig', className: 'Ladina').toJson(),
    });

/// Fichas, sistemas e campanhas (para conferir que nada mudou).
String _snapshot(AppState s) => jsonEncode([s.characters.map((c) => c.toJson()).toList(), s.systems.map((x) => x.toJson()).toList(), s.campaigns.map((c) => c.toJson()).toList()]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("arquivo 'character': importa a ficha e o sistema com ids novos e nome de sistema único", () async {
    final state = await _state();
    final systemsBefore = state.systems.length;
    _pick(_characterFile());
    final imported = await RpgFileService.importCharacterOnly(state);
    expect(imported, isNotNull);
    expect(imported!.name, 'Lyra');
    expect(imported.id, isNot('orig'));
    expect(state.characters.single.id, imported.id);
    expect(state.systems.length, systemsBefore + 1);
    final system = state.systems.firstWhere((s) => s.id == imported.systemId);
    expect(system.id, isNot('sys-orig'));
    expect(system.name, 'Sistema Padrão (2)', reason: 'já existe um "Sistema Padrão"');
    // De novo: outro id e outro nome de sistema.
    _pick(_characterFile());
    final second = await RpgFileService.importCharacterOnly(state);
    expect(second!.id, isNot(imported.id));
    expect(state.systems.firstWhere((s) => s.id == second.systemId).name, 'Sistema Padrão (3)');
  });

  for (final (type, data, message) in [
    ('system', RpgSystem(id: 's', name: 'Meu').toJson(), 'Este arquivo é de um sistema. Importe pela tela Sistemas.'),
    ('campaign', <String, dynamic>{'campaign': Campaign(id: 'c', name: 'Mesa').toJson(), 'characters': <Object>[], 'systems': <Object>[]}, 'Este arquivo é de uma campanha. Importe em Configurações → Importar/Exportar.'),
    ('backup', <String, dynamic>{'characters': <Object>[], 'systems': <Object>[], 'campaigns': <Object>[]}, 'Este arquivo é um backup completo. Restaure em Configurações → Importar/Exportar.'),
  ]) {
    test("arquivo '$type': não importa nada e explica onde importar", () async {
      final state = await _state();
      state.characters.add(Character(id: 'x', name: 'Existente'));
      final before = _snapshot(state);
      _pick(_envelope(type, data));
      await expectLater(
        RpgFileService.importCharacterOnly(state),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', message)),
      );
      expect(_snapshot(state), before);
    });
  }

  for (final (label, content) in [
    ('texto que não é JSON', 'não é json'),
    ('JSON de outro app', jsonEncode({'hello': 'world'})),
    ('ficha ilegível', jsonEncode(_envelope('character', {'system': {'id': 's', 'name': 5}, 'character': {'id': 'c', 'name': 5}}))),
    ('tipo desconhecido', jsonEncode(_envelope('outro', <String, dynamic>{}))),
  ]) {
    test('arquivo inválido ($label): mensagem genérica, nada importado', () async {
      final state = await _state();
      final before = _snapshot(state);
      _pick(content);
      await expectLater(
        RpgFileService.importCharacterOnly(state),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', 'Arquivo inválido. Escolha uma ficha .rpg exportada pelo Grimório.')),
      );
      expect(_snapshot(state), before);
    });
  }

  test('seletor cancelado: devolve null e não muda nada', () async {
    final state = await _state();
    final before = _snapshot(state);
    FilePicker.platform = _FakePicker(null);
    expect(await RpgFileService.importCharacterOnly(state), isNull);
    expect(_snapshot(state), before);
  });

  test('importWithReport continua igual (ficha, sistema e backup)', () async {
    final state = await _state();
    _pick(_characterFile(systemName: 'Outro'));
    expect(await RpgFileService.importWithReport(state), (type: 'character', skipped: 0));
    expect(state.characters.single.name, 'Lyra');
    _pick(_envelope('system', RpgSystem(id: 's', name: 'Meu').toJson()));
    expect(await RpgFileService.importWithReport(state), (type: 'system', skipped: 0));
    expect(state.systems.any((s) => s.name == 'Meu'), isTrue);
    _pick(_envelope('backup', {'characters': [Character(id: 'b', name: 'Bia').toJson()], 'systems': <Object>[], 'campaigns': <Object>[]}));
    expect(await RpgFileService.importWithReport(state), (type: 'backup', skipped: 0));
    expect(state.characters.single.name, 'Bia', reason: 'o backup continua substituindo tudo');
  });
}
