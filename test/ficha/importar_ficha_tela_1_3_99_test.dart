// 1.3.99 — botão "Importar ficha" na tela inicial (bloco de criação e tela
// vazia) e ação na AppBar; avisos de sucesso e de erro.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/rpg_file_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePicker extends FilePicker {
  final List<int> bytes;
  int calls = 0;
  Completer<void>? gate;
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
  }) async {
    calls++;
    if (gate != null) await gate!.future;
    return FilePickerResult([PlatformFile(name: 'ficha.rpg', size: bytes.length, bytes: Uint8List.fromList(bytes))]);
  }
}

Map<String, dynamic> _envelope(String type, Map<String, dynamic> data) => {
      'format': RpgFileService.format,
      'formatVersion': RpgFileService.formatVersion,
      'type': type,
      'exportedAt': '2026-01-01T00:00:00Z',
      'data': data,
    };

final _characterFile = _envelope('character', {
  'system': RpgSystem(id: 'sys-orig', name: 'Sistema da Lyra').toJson(),
  'character': Character(id: 'orig', name: 'Lyra').toJson(),
});

late AppState _state;

Future<void> _pump(WidgetTester tester, {List<String> names = const [], double width = 600, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 1800);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false});
  _state = AppState();
  await _state.load();
  for (final (i, name) in names.indexed) {
    _state.characters.add(Character(id: 'c$i', name: name));
  }
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const HomeScreen()),
  ));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

Finder _button(String label) => find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)).first;

void main() {
  for (final (label, names, create, example) in [
    ('tela vazia', const <String>[], 'Criar primeira ficha', 'Criar ficha de exemplo'),
    ('"Sua aventura continua"', const ['Ana'], 'Criar uma nova ficha', 'Criar uma nova ficha de exemplo'),
  ]) {
    testWidgets('$label: "Importar ficha" (leve) abaixo dos outros dois, com a mesma largura', (tester) async {
      await _pump(tester, names: names);
      final import = find.widgetWithText(OutlinedButton, 'Importar ficha');
      expect(import, findsOneWidget);
      final createRect = tester.getRect(_button(create));
      final exampleRect = tester.getRect(_button(example));
      final importRect = tester.getRect(import);
      expect(importRect.width, closeTo(createRect.width, .5));
      expect(importRect.width, closeTo(exampleRect.width, .5));
      expect(importRect.top, greaterThan(exampleRect.bottom), reason: 'abaixo dos outros dois');
      expect(importRect.center.dx, closeTo(createRect.center.dx, .5));
      await _finish(tester);
    });
  }

  testWidgets('ação "Importar ficha" na AppBar', (tester) async {
    await _pump(tester, names: const ['Ana']);
    expect(find.descendant(of: find.byType(AppBar), matching: find.byTooltip('Importar ficha')), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.file_open_outlined)), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('sucesso: "Ficha importada: Lyra." e a ficha aparece na lista (sem abrir)', (tester) async {
    FilePicker.platform = _FakePicker(utf8.encode(jsonEncode(_characterFile)));
    await _pump(tester, names: const ['Ana']);
    await tester.tap(find.descendant(of: find.byType(AppBar), matching: find.byTooltip('Importar ficha')));
    await _settle(tester);
    expect(find.text('Ficha importada: Lyra.'), findsOneWidget);
    expect(find.text('Lyra'), findsOneWidget);
    expect(_state.characters.map((c) => c.name), ['Ana', 'Lyra']);
    expect(find.byType(HomeScreen), findsOneWidget, reason: 'não abre a ficha sozinha');
    await _finish(tester);
  });

  testWidgets('erro: arquivo de sistema mostra a mensagem da exceção; nada importado', (tester) async {
    FilePicker.platform = _FakePicker(utf8.encode(jsonEncode(_envelope('system', RpgSystem(id: 's', name: 'Meu').toJson()))));
    await _pump(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Importar ficha'));
    await _settle(tester);
    expect(find.text('Este arquivo é de um sistema. Importe pela tela Sistemas.'), findsOneWidget);
    expect(_state.characters, isEmpty);
    await _finish(tester);
  });

  testWidgets('erro: arquivo inválido mostra a mensagem genérica', (tester) async {
    FilePicker.platform = _FakePicker(utf8.encode('isto não é uma ficha'));
    await _pump(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Importar ficha'));
    await _settle(tester);
    expect(find.text('Arquivo inválido. Escolha uma ficha .rpg exportada pelo Grimório.'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('toque duplo enquanto importa: um seletor só e os botões desligados', (tester) async {
    final picker = _FakePicker(utf8.encode(jsonEncode(_characterFile)))..gate = Completer<void>();
    FilePicker.platform = picker;
    await _pump(tester, names: const ['Ana']);
    final appBarImport = find.descendant(of: find.byType(AppBar), matching: find.byTooltip('Importar ficha'));
    await tester.tap(appBarImport);
    await tester.pump();
    expect(tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Importar ficha')).onPressed, isNull);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Importar ficha'), warnIfMissed: false);
    await tester.tap(appBarImport, warnIfMissed: false);
    await tester.pump();
    expect(picker.calls, 1);
    picker.gate!.complete();
    await _settle(tester);
    expect(_state.characters.where((c) => c.name == 'Lyra'), hasLength(1));
    expect(tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Importar ficha')).onPressed, isNotNull);
    await _finish(tester);
  });

  testWidgets('320 px com texto 2.0: sem estouro e os três botões dentro da tela', (tester) async {
    final overflows = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.toString().contains('overflowed')) {
        overflows.add(details.toString());
      } else {
        previous?.call(details);
      }
    };
    addTearDown(() => FlutterError.onError = previous);
    await _pump(tester, names: const ['Ana'], width: 320, textScale: 2.0);
    final import = find.widgetWithText(OutlinedButton, 'Importar ficha');
    await tester.ensureVisible(import);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getRect(import).right, lessThanOrEqualTo(320));
    await _finish(tester);
    FlutterError.onError = previous;
    expect(overflows, isEmpty);
  });
}
