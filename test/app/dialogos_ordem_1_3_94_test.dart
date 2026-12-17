// 1.3.94 — quando as ações de um diálogo empilham (texto grande ou tela
// estreita), o botão principal fica em cima do "Cancelar"; na mesma linha,
// continua à direita.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/home/home_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:rpg_sheet_app/services/skill_tree_templates.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Roboto e Material Icons do próprio SDK (a fonte padrão dos testes tem
/// letras largas demais para medir se as ações cabem numa linha).
Future<void> _loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) fail('Fontes do SDK não encontradas em ${dir.path}.');
  for (final (family, files) in [
    ('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']),
    ('MaterialIcons', ['MaterialIcons-Regular.otf']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('${dir.path}/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

Future<AppState> _pump(WidgetTester tester, Widget home, {void Function(AppState)? setup}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  setup?.call(state);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: home),
  ));
  await _settle(tester);
  return state;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Com o diálogo aberto: em 400 px e texto 1.0, mesma linha e principal à
/// direita; em 320 px e texto 2.0, empilhados e principal em cima. 2.8.0:
/// com a largura mínima de 130 px nos botões, os dois só cabem numa linha a
/// partir de ~396 px (antes, 360 px); em 360 px eles empilham.
/// [rowWidth]: largura em que as duas ações cabem na mesma linha (os rótulos
/// longos "Manter a atual" / "Trocar árvore" só cabem a partir de ~412 px; 2.8.0: ~440 px).
/// 2.9.0: mínima de 112 px e margem de 24 px no celular: os botões curtos
/// ficam lado a lado a partir de ~330 px (o padrão passa a ser 360 px); os
/// rótulos longos continuam empilhando em 360 px.
Future<void> _expectOrder(WidgetTester tester, String primary, String cancel, {double rowWidth = 360}) async {
  Finder button(String label) => find.descendant(of: find.byType(AlertDialog), matching: find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton))).first;

  tester.view.physicalSize = Size(rowWidth, 800);
  tester.platformDispatcher.textScaleFactorTestValue = 1.0;
  await _settle(tester);
  var p = tester.getRect(button(primary));
  var c = tester.getRect(button(cancel));
  expect(p.center.dy, closeTo(c.center.dy, 1), reason: '$primary: mesma linha em $rowWidth px');
  expect(p.left, greaterThan(c.right), reason: '$primary à direita');
  if (rowWidth > 360) {
    // Rótulos longos em 360 px e texto 1.0 empilham: principal em cima.
    tester.view.physicalSize = const Size(360, 800);
    await _settle(tester);
    expect(tester.getRect(button(primary)).bottom, lessThanOrEqualTo(tester.getRect(button(cancel)).top), reason: '$primary em cima em 360 px');
  }

  // Estouros do conteúdo do diálogo com texto 2.0 não são o assunto aqui.
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (!details.toString().contains('overflowed')) previous?.call(details);
  };
  tester.view.physicalSize = const Size(320, 800);
  tester.platformDispatcher.textScaleFactorTestValue = 2.0;
  await _settle(tester);
  p = tester.getRect(button(primary));
  c = tester.getRect(button(cancel));
  FlutterError.onError = previous;
  expect(p.bottom, lessThanOrEqualTo(c.top), reason: '$primary empilhado em cima de $cancel');
}

void main() {
  setUpAll(_loadRealFonts);

  testWidgets('Nova ficha', (tester) async {
    await _pump(tester, const HomeScreen());
    await tester.tap(find.byTooltip('Nova ficha'));
    await _settle(tester);
    await _expectOrder(tester, 'Criar', 'Cancelar');
    await _finish(tester);
  });

  testWidgets('Excluir ficha?', (tester) async {
    await _pump(tester, const HomeScreen(), setup: (s) => s.characters.add(Character(id: 'p1', name: 'Ana')));
    await tester.tap(find.byTooltip('Excluir ficha'));
    await _settle(tester);
    expect(find.text('Excluir ficha?'), findsOneWidget);
    await _expectOrder(tester, 'Excluir', 'Cancelar');
    await _finish(tester);
  });

  testWidgets('Editar atributo', (tester) async {
    await _pump(tester, const CharacterScreen(characterId: 'p1'), setup: (s) {
      s.systems.insert(0, RpgSystem(id: 'sys', name: 'S', attributes: ['Força'], resources: ['Vida']));
      s.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', attributes: {'Força': 3}));
    });
    final tab = find.text('Status').first;
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('attribute-card-Força')));
    await _settle(tester);
    expect(find.text('Editar Força'), findsOneWidget);
    await _expectOrder(tester, 'Salvar', 'Cancelar');
    await _finish(tester);
  });

  testWidgets('Trocar a árvore de habilidades?', (tester) async {
    final generated = SkillTreeTemplates.generate('Paladino', resources: const ['PV', 'PM']);
    final c = Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'tormenta20',
      className: 'Paladino',
      resourceValues: {'PV': 20, 'PM': 4},
      resourceMaxValues: {'PV': 20, 'PM': 6},
      skillTree: generated.nodes,
      skillTreeBranches: generated.branches,
    );
    setNodeRank(c.skillTree.first, 1);
    await _pump(tester, const CharacterScreen(characterId: 'p1'), setup: (s) => s.characters.add(c));
    await tester.tap(find.byTooltip('Editar dados'));
    await _settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Classe'), 'Pirata');
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await _settle(tester);
    expect(find.text('Trocar a árvore de habilidades?'), findsOneWidget);
    // 2.8.0: com a largura mínima de 130 px, cabem numa linha a partir de ~440 px (antes, 412).
    await _expectOrder(tester, 'Trocar árvore', 'Manter a atual', rowWidth: 440);
    await _finish(tester);
  });

  test('todos os AlertDialog do app empilham com o principal em cima', () {
    final missing = <String>[];
    var total = 0;
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final source = file.readAsStringSync();
      for (final match in RegExp(r'\bAlertDialog\(').allMatches(source)) {
        total++;
        final after = source.substring(match.end, (match.end + 80).clamp(0, source.length));
        if (!after.trimLeft().startsWith('actionsOverflowDirection: VerticalDirection.up')) {
          missing.add('${file.path}:${'\n'.allMatches(source.substring(0, match.start)).length + 1}');
        }
      }
    }
    expect(total, greaterThanOrEqualTo(45)); // 2.13.0: 7 saíram com as telas antigas de campanha; 2.15.0: as telas de NPC e de sessão foram apagadas
    expect(missing, isEmpty);
  });
}
