// 1.3.87 — campo de Deslocamento da ficha (metros), com o bônus do Vigor do
// Pirata somado só na exibição.
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/rpg_file_service.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      FilePickerResult([PlatformFile(name: 'ficha.rpg', size: bytes.length, bytes: Uint8List.fromList(bytes))]);
}

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  return state;
}

/// Vigor do Pirata (sem recurso 'vigor' no sistema) no nível [rank].
List<Map<String, dynamic>> _vigorTree(int rank) {
  final nodes = SkillTreeTemplates.generate('Pirata', resources: const ['PV', 'PM']).nodes;
  final vigor = nodes.firstWhere((n) => n['name'] == 'Vigor');
  setNodeRank(vigor, rank);
  return nodes;
}

void main() {
  group('JSON', () {
    test('ida e volta com valor; sem a chave → null; sem valor não grava a chave', () {
      final c = Character(id: 'a', name: 'Ana', movement: 10.5);
      final json = c.toJson();
      expect(json['movement'], 10.5);
      expect(Character.fromJson(jsonDecode(jsonEncode(json)) as Map<String, dynamic>).movement, 10.5);
      expect(Character.fromJson({'id': 'b', 'name': 'Antiga'}).movement, isNull);
      expect(Character(id: 'c', name: 'Sem').toJson().containsKey('movement'), isFalse);
      // Inteiro no JSON também vale.
      expect(Character.fromJson({'id': 'd', 'name': 'X', 'movement': 9}).movement, 9.0);
    });

    test('entrada do diálogo e formato brasileiro', () {
      expect(parseMovementInput('9', null), 9);
      expect(parseMovementInput('9,5', null), 9.5);
      expect(parseMovementInput('9.5', null), 9.5);
      expect(parseMovementInput('  ', 7), isNull);
      expect(parseMovementInput('abc', 7), 7);
      expect(parseMovementInput('5,5,5', 7), 7);
      expect(parseMovementInput('1500', null), 999);
      expect(parseMovementInput('-3', null), 0);
      expect([formatMeters(9), formatMeters(10.5), formatMeters(1.5), formatMeters(4.5), formatMeters(12)], ['9', '10,5', '1,5', '4,5', '12']);
    });

    test('Vigor nível 2: mostra 12 m e o valor salvo continua 9', () {
      final c = Character(id: 'a', name: 'Ana', movement: 9, skillTree: _vigorTree(2));
      expect(displayedMovement(c), 12);
      expect(c.movement, 9);
      expect(c.toJson()['movement'], 9);
      // Sem deslocamento digitado: nada (o cartão mostra só o bônus).
      final none = Character(id: 'b', name: 'B', skillTree: _vigorTree(2));
      expect(displayedMovement(none), isNull);
      expect(skillTreeMovementBonus(none), 3);
    });
  });

  group('na ficha', () {
    Future<Character> pumpSheet(WidgetTester tester, Character c) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await _state();
      state.characters.add(c);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: CharacterScreen(characterId: c.id)),
      ));
      await tester.pump(const Duration(milliseconds: 500));
      return c;
    }

    Future<void> finish(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> editMovement(WidgetTester tester, String text) async {
      await tester.tap(find.byTooltip('Editar dados'));
      await tester.pump(const Duration(milliseconds: 400));
      final field = find.byKey(const ValueKey('character-movement'));
      expect(field, findsOneWidget);
      // 2.7.0: ao lado de "Nível" (na mesma linha, à direita).
      expect(tester.getTopLeft(field).dy, tester.getTopLeft(find.widgetWithText(TextField, 'Nível')).dy);
      expect(tester.getTopLeft(field).dx, greaterThan(tester.getTopLeft(find.widgetWithText(TextField, 'Nível')).dx));
      expect(find.widgetWithText(TextField, 'Deslocamento (m)'), findsOneWidget);
      await tester.enterText(field, text);
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('diálogo: "9", "9,5" e "9.5" salvam; vazio limpa; inválido mantém o anterior', (tester) async {
      final c = await pumpSheet(tester, Character(id: 'p1', name: 'Ana', systemId: 'generic'));
      await editMovement(tester, '9');
      expect(c.movement, 9);
      await editMovement(tester, '9,5');
      expect(c.movement, 9.5);
      await editMovement(tester, '9.5');
      expect(c.movement, 9.5);
      await editMovement(tester, 'abc');
      expect(c.movement, 9.5);
      await editMovement(tester, '');
      expect(c.movement, isNull);
      await finish(tester);
    });

    testWidgets('Em Cena: "Desloc. 9 m", "Desloc. 10,5 m" e nada sem valor', (tester) async {
      final c = await pumpSheet(tester, Character(id: 'p1', name: 'Ana', systemId: 'generic', className: 'Guerreiro'));
      expect(find.textContaining('Desloc.'), findsNothing);
      // 1.3.97: o nível foi para o brasão do cabeçalho; a linha mostra só o
      // que estiver preenchido.
      expect(find.text('Guerreiro'), findsOneWidget);
      await editMovement(tester, '9');
      expect(find.text('Guerreiro • Desloc. 9 m'), findsOneWidget);
      await editMovement(tester, '10,5');
      expect(find.textContaining('Desloc. 10,5 m'), findsOneWidget);
      expect(c.movement, 10.5);
      await finish(tester);
    });

    testWidgets('Em Cena com Vigor nível 2: mostra 12 m e o valor salvo continua 9', (tester) async {
      final c = await pumpSheet(tester, Character(id: 'p1', name: 'Ana', systemId: 'generic', className: 'Pirata', movement: 9, skillTree: _vigorTree(2)));
      expect(find.textContaining('Desloc. 12 m'), findsOneWidget);
      expect(c.movement, 9);
      // Reabrir o diálogo mostra o valor digitado (9), não o somado.
      await tester.tap(find.byTooltip('Editar dados'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<TextField>(find.byKey(const ValueKey('character-movement'))).controller!.text, '9');
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(c.movement, 9, reason: 'salvar de novo não soma o bônus');
      await finish(tester);
    });
  });

  group('duplicar/importar preserva o campo', () {
    test('importar uma ficha .rpg', () async {
      final state = await _state();
      final source = Character(id: 'orig', name: 'Lyra', systemId: 'generic', movement: 7.5);
      final system = state.systems.firstWhere((s) => s.id == 'generic');
      final file = {
        'format': RpgFileService.format,
        'formatVersion': RpgFileService.formatVersion,
        'type': 'character',
        'exportedAt': '2026-01-01T00:00:00Z',
        'data': {'system': system.toJson(), 'character': source.toJson()},
      };
      FilePicker.platform = _FakePicker(utf8.encode(jsonEncode(file)));
      expect(await RpgFileService.importInto(state), 'character');
      final imported = state.characters.firstWhere((c) => c.name == 'Lyra');
      expect(imported.id, isNot('orig'));
      expect(imported.movement, 7.5);
    });

    test('pacote de campanha com ficha', () async {
      final state = await _state();
      final source = Character(id: 'orig', name: 'Bruna', systemId: 'generic', movement: 12);
      final file = {
        'format': RpgFileService.format,
        'formatVersion': RpgFileService.formatVersion,
        'type': 'campaign',
        'exportedAt': '2026-01-01T00:00:00Z',
        'data': {
          'campaign': {'id': 'c1', 'name': 'Mesa', 'characterIds': ['orig']},
          'characters': [source.toJson()],
          'systems': [RpgSystem(id: 'generic', name: 'Sistema Padrão').toJson()],
        },
      };
      FilePicker.platform = _FakePicker(utf8.encode(jsonEncode(file)));
      expect(await RpgFileService.importInto(state), 'campaign');
      final imported = state.characters.where((c) => c.name == 'Bruna');
      expect(imported, isNotEmpty);
      expect(imported.first.movement, 12);
    });

    test('cópia por JSON (duplicar NPC, snapshot, backup) preserva', () {
      final c = Character(id: 'a', name: 'Ana', movement: 6);
      final copy = Character.fromJson(Map<String, dynamic>.from(jsonDecode(jsonEncode(c.toJson())) as Map));
      expect(copy.movement, 6);
    });
  });
}
