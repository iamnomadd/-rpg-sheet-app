// 2.8.0+228 — ações do nó numa linha, botões curtos com a largura do
// "Fechar", formulários com teclado, exportação da 2.6.0, fundo das janelas
// (overlay), "Fundo OLED", Lobo Prata (lobisomem) e reconstruções da ficha.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart' as w;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/character_share_image.dart';
import 'package:rpg_sheet_app/screens/character/character_sprites.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/screens/settings/settings_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/widgets/keyboard_form.dart';
import 'package:rpg_sheet_app/widgets/short_buttons.dart';
import 'package:rpg_sheet_app/widgets/tarot_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState _state;

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pump(WidgetTester tester, Widget home, {Size size = const Size(390, 844), Character? character, String theme = 'abyss', Map<String, Object> prefs = const {}}) async {
  _view(tester, size);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'theme_id': theme, ...prefs});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, _system());
  if (character != null) _state.characters.add(character);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme(theme, false), home: home),
  ));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

RpgSystem _system() => RpgSystem(
      id: 'sys',
      name: 'Sistema de Teste',
      attributes: ['Força', 'Destreza'],
      resources: ['Vida'],
      sections: ['História'],
      treeBranches: true,
      treeRanks: true,
    );

Character _character({List<Map<String, dynamic>> tree = const [], List<Map<String, dynamic>> branches = const []}) => Character(
      id: 'p1',
      name: 'Aaron',
      systemId: 'sys',
      race: 'Elfo',
      className: 'Guerreiro',
      level: 2,
      attributes: {'Força': 2, 'Destreza': 3},
      resourceValues: {'Vida': 10},
      resourceMaxValues: {'Vida': 10},
      inventory: ['Espada'],
      abilities: ['Golpe'],
      skillTree: [for (final node in tree) {...node}],
      skillTreeBranches: [for (final branch in branches) {...branch}],
    );

const _branches = [
  {'id': 'r1', 'name': 'Ataque', 'color': 0xFF3DBE7A},
];

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + .05) / (math.min(la, lb) + .05);
}

/// Diálogo comum de teste com as ações de [abyssDialogActions].
Widget _dialogOpener({Widget? content, bool form = true}) => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                actionsOverflowDirection: VerticalDirection.up,
                title: const Text('Teste'),
                contentPadding: content == null || !form ? null : kKeyboardFormDialogPadding,
                content: content == null ? const Text('Conteúdo') : (form ? KeyboardFormContent(child: content) : content),
                actions: abyssDialogActions([
                  OutlinedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Não')),
                  FilledButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Sim')),
                ]),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );

Finder _dialogMaterial() => find.descendant(of: find.byType(Dialog), matching: find.byType(Material)).first;

Future<void> _openBasic(WidgetTester tester, {Size size = const Size(390, 844)}) async {
  await _pump(tester, const CharacterScreen(characterId: 'p1'), size: size, character: _character());
  await tester.tap(find.byKey(const ValueKey('sheet-header-edit')).first);
  await _settle(tester);
}

void main() {
  group('1) ações do nó numa linha', () {
    Future<void> openNode(WidgetTester tester, {required Map<String, dynamic> node, Size size = const Size(390, 844)}) async {
      await _pump(tester, const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), size: size, character: _character(tree: [node], branches: _branches));
      await tester.tap(find.text(node['name'] as String).first);
      await _settle(tester);
    }

    for (final width in [320.0, 390.0, 600.0]) {
      testWidgets('lixeira | ação principal | lápis (46×46, moldura chanfrada) e "Fechar" embaixo, em $width px', (tester) async {
        await openNode(tester, size: Size(width, 900), node: {'id': 'a', 'name': 'Golpe Firme', 'parentId': '', 'level': 1, 'rank': 0, 'branchId': 'r1'});
        final delete = tester.getRect(find.byKey(const ValueKey('node-delete')));
        final primary = tester.getRect(find.byKey(const ValueKey('node-primary-action')));
        final edit = tester.getRect(find.byKey(const ValueKey('node-edit')));
        expect(delete.size, const Size(46, 46));
        expect(edit.size, const Size(46, 46));
        expect(delete.right, lessThan(primary.left));
        expect(primary.right, lessThan(edit.left));
        expect(delete.center.dy, closeTo(primary.center.dy, 1));
        expect(edit.center.dy, closeTo(primary.center.dy, 1));
        final row = tester.getRect(find.byKey(const ValueKey('node-actions-row')));
        expect(delete.left, row.left);
        expect(edit.right, row.right);
        expect(primary.width, closeTo(row.width - 2 * 46 - 2 * 8, 1), reason: 'a ação ocupa o resto');
        final close = tester.getRect(find.byKey(const ValueKey('tarot-close')));
        expect(close.top, greaterThan(primary.bottom));
        expect(close.center.dx, closeTo(tester.getRect(find.byKey(const ValueKey('tarot-card'))).center.dx, .5));
        final p = AbyssPalette.of(tester.element(find.byKey(const ValueKey('node-delete'))));
        final deleteStyle = tester.widget<OutlinedButton>(find.byKey(const ValueKey('node-delete'))).style!;
        final editStyle = tester.widget<OutlinedButton>(find.byKey(const ValueKey('node-edit'))).style!;
        expect(deleteStyle.shape!.resolve({}), isA<AbyssFrameBorder>());
        expect(deleteStyle.side!.resolve({})!.color, p.danger);
        expect(deleteStyle.backgroundColor!.resolve({}), p.danger.withValues(alpha: .10));
        expect(editStyle.side!.resolve({})!.color, p.gold);
        expect(find.descendant(of: find.byType(TarotDialog), matching: find.byType(IconButton)), findsNothing, reason: 'sem os botões soltos de antes');
        expect(tester.takeException(), isNull);
        await _finish(tester);
      });
    }

    testWidgets('com "Reduzir" (Aprimorar no meio, Reduzir ao lado), sem estouro em 320 px', (tester) async {
      await openNode(tester, size: const Size(320, 900), node: {'id': 'a', 'name': 'Golpe Firme', 'parentId': '', 'level': 1, 'rank': 1, 'unlocked': true, 'branchId': 'r1'});
      final delete = tester.getRect(find.byKey(const ValueKey('node-delete')));
      final edit = tester.getRect(find.byKey(const ValueKey('node-edit')));
      final reduce = tester.getRect(find.widgetWithText(OutlinedButton, 'Reduzir'));
      final primary = tester.getRect(find.byKey(const ValueKey('node-primary-action')));
      expect(primary.left, greaterThan(delete.right));
      expect(reduce.right, lessThan(edit.left));
      expect(reduce.left, greaterThan(delete.right));
      // Estreito: "Reduzir" embaixo da ação principal, no meio da linha.
      expect(reduce.top, greaterThan(primary.bottom));
      expect(delete.center.dy, closeTo((primary.top + reduce.bottom) / 2, 1));
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });

    testWidgets('sem ação principal: só a lixeira e o lápis, nas pontas', (tester) async {
      await _pump(tester, Scaffold(body: Center(child: SizedBox(width: 300, child: SkillNodeActionRow(onDelete: () {}, onEdit: () {})))));
      final row = tester.getRect(find.byKey(const ValueKey('node-actions-row')));
      expect(tester.getRect(find.byKey(const ValueKey('node-delete'))).left, row.left);
      expect(tester.getRect(find.byKey(const ValueKey('node-edit'))).right, row.right);
      expect(find.byType(FilledButton), findsNothing);
      await _finish(tester);
    });
  });

  group('2) botões curtos com a largura do "Fechar"', () {
    testWidgets('embaixo da carta: Cancelar/Salvar ≥ 112 (2.9.0), centralizados, 12 px entre eles', (tester) async {
      await _openBasic(tester);
      final cancel = tester.getRect(find.widgetWithText(OutlinedButton, 'Cancelar'));
      final save = tester.getRect(find.widgetWithText(FilledButton, 'Salvar'));
      expect(cancel.width, greaterThanOrEqualTo(kShortButtonMinWidth));
      expect(save.width, greaterThanOrEqualTo(kShortButtonMinWidth));
      expect(save.left - cancel.right, closeTo(12, .5));
      final card = tester.getRect(find.byKey(const ValueKey('tarot-card')));
      expect((cancel.left + save.right) / 2, closeTo(card.center.dx, .5));
      await _finish(tester);
    });

    // 2.9.0: mínima de 112 px e botões centralizados (antes, 130 e à direita).
    testWidgets('diálogo comum: ≥ 112 e centralizados (tela larga)', (tester) async {
      await _pump(tester, _dialogOpener(), size: const Size(800, 900));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final no = tester.getRect(find.widgetWithText(OutlinedButton, 'Não'));
      final yes = tester.getRect(find.widgetWithText(FilledButton, 'Sim'));
      expect(no.width, greaterThanOrEqualTo(kShortButtonMinWidth));
      expect(yes.width, greaterThanOrEqualTo(kShortButtonMinWidth));
      expect(no.center.dy, yes.center.dy);
      final dialog = tester.getRect(_dialogMaterial());
      expect((no.left + yes.right) / 2, closeTo(dialog.center.dx, 1), reason: 'centralizados');
      await _finish(tester);
    });

    testWidgets('diálogo comum em 320 px: os botões empilham centralizados (sem estouro)', (tester) async {
      await _pump(tester, _dialogOpener(), size: const Size(320, 700));
      Rect dialogRect() => tester.getRect(_dialogMaterial());
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final no = tester.getRect(find.widgetWithText(OutlinedButton, 'Não'));
      final yes = tester.getRect(find.widgetWithText(FilledButton, 'Sim'));
      expect(no.width, greaterThanOrEqualTo(kShortButtonMinWidth));
      expect(yes.top, isNot(no.top), reason: 'um em cima do outro');
      expect(yes.center.dx, closeTo(dialogRect().center.dx, 1));
      expect(no.center.dx, closeTo(dialogRect().center.dx, 1));
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });

    testWidgets('botões só de ícone e o WideButton não mudam', (tester) async {
      await _pump(tester, Scaffold(body: Center(child: ShortButtonMinWidth(child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(key: const ValueKey('icon'), onPressed: () {}, icon: const Icon(Icons.add)),
        OutlinedButton(key: const ValueKey('own'), style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)), onPressed: () {}, child: const Text('X')),
      ])))));
      expect(tester.getSize(find.byKey(const ValueKey('icon'))).width, lessThan(60));
      expect(tester.getSize(find.byKey(const ValueKey('own'))).width, lessThan(130));
      await _finish(tester);
    });
  });

  group('3) formulários com teclado', () {
    final fields = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < 8; i++) ...[
        if (i > 0) const SizedBox(height: 10),
        TextField(key: ValueKey('f$i'), decoration: InputDecoration(labelText: 'Campo $i')),
      ],
    ]);

    testWidgets('diálogo comum: rolar com o mouse dentro não tira o foco; tocar fora tira', (tester) async {
      await _pump(tester, _dialogOpener(content: fields));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('f0')));
      await tester.pump();
      final editable = find.descendant(of: find.byKey(const ValueKey('f0')), matching: find.byType(EditableText));
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      final gap = tester.getRect(find.byKey(const ValueKey('f1'))).topCenter - const Offset(0, 5);
      final drag = await tester.startGesture(gap, kind: PointerDeviceKind.mouse);
      await drag.moveBy(const Offset(0, -60));
      await drag.up();
      await tester.pump();
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      final outside = await tester.startGesture(const Offset(5, 5), kind: PointerDeviceKind.mouse);
      await outside.up();
      await tester.pump();
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isFalse);
      await _finish(tester);
    });

    testWidgets('diálogo comum: rótulo do primeiro campo inteiro (≥ 10 px de folga) e mesmo lugar sem teclado', (tester) async {
      await _pump(tester, _dialogOpener(content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(key: const ValueKey('plain'), decoration: const InputDecoration(labelText: 'Nome'))]), form: false));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final dialogBefore = tester.getRect(_dialogMaterial());
      final before = tester.getRect(find.byKey(const ValueKey('plain'))).shift(-dialogBefore.topLeft);
      await _finish(tester);

      await _pump(tester, _dialogOpener(content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(key: const ValueKey('plain'), decoration: const InputDecoration(labelText: 'Nome'))])));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final dialogAfter = tester.getRect(_dialogMaterial());
      final after = tester.getRect(find.byKey(const ValueKey('plain'))).shift(-dialogAfter.topLeft);
      expect(after, before, reason: 'sem teclado, o campo fica no mesmo lugar e do mesmo tamanho');
      expect(dialogAfter.size, dialogBefore.size);
      final scroll = tester.getRect(find.byKey(const ValueKey('keyboard-form-scroll')));
      expect(after.top + dialogAfter.top - scroll.top, greaterThanOrEqualTo(10));
      await _finish(tester);
    });

    testWidgets('diálogo comum com teclado: acima dele, botões visíveis e o campo com foco aparece', (tester) async {
      await _pump(tester, _dialogOpener(content: fields), size: const Size(390, 700));
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      await tester.showKeyboard(find.byKey(const ValueKey('f7')));
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(tester.view.resetViewInsets);
      await _settle(tester);
      const keyboardTop = 700.0 - 320;
      expect(tester.getRect(_dialogMaterial()).bottom, lessThanOrEqualTo(keyboardTop));
      expect(tester.getRect(find.widgetWithText(FilledButton, 'Sim')).bottom, lessThanOrEqualTo(keyboardTop));
      expect(tester.getRect(find.text('Teste')).top, greaterThanOrEqualTo(0));
      final scroll = tester.getRect(find.byKey(const ValueKey('keyboard-form-scroll')));
      final focused = tester.getRect(find.byKey(const ValueKey('f7')));
      expect(focused.top, greaterThanOrEqualTo(scroll.top - .5));
      expect(focused.bottom, lessThanOrEqualTo(scroll.bottom + .5));
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });

    testWidgets('"Dados do personagem": rolar não tira o foco e sem teclado nada muda', (tester) async {
      await _openBasic(tester);
      final card = tester.getRect(find.byKey(const ValueKey('tarot-card')));
      final name = tester.getRect(find.byKey(const ValueKey('character-basic-name')));
      final band = tester.getRect(find.byKey(const ValueKey('tarot-name-band')));
      expect(name.top - band.bottom, closeTo(14, .5), reason: 'os mesmos 14 px de antes');
      final scroll = tester.getRect(find.byKey(const ValueKey('keyboard-form-scroll')));
      expect(name.top - scroll.top, greaterThanOrEqualTo(10));
      await tester.tap(find.byKey(const ValueKey('character-basic-name')));
      await tester.pump();
      final editable = find.descendant(of: find.byKey(const ValueKey('character-basic-name')), matching: find.byType(EditableText));
      final drag = await tester.startGesture(name.bottomCenter + const Offset(0, 5), kind: PointerDeviceKind.mouse);
      await drag.moveBy(const Offset(0, -40));
      await drag.up();
      await tester.pump();
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      expect(tester.getRect(find.byKey(const ValueKey('tarot-card'))).size, card.size);
      await _finish(tester);
    });

    testWidgets('"Dados do personagem" com teclado: faixa do título e botões fixos acima dele, campo com foco visível', (tester) async {
      await _openBasic(tester, size: const Size(390, 700));
      await tester.showKeyboard(find.byKey(const ValueKey('character-movement')));
      tester.view.viewInsets = const FakeViewPadding(bottom: 340);
      addTearDown(tester.view.resetViewInsets);
      await _settle(tester);
      const keyboardTop = 700.0 - 340;
      final save = tester.getRect(find.widgetWithText(FilledButton, 'Salvar'));
      final cancel = tester.getRect(find.widgetWithText(OutlinedButton, 'Cancelar'));
      expect(save.bottom, lessThanOrEqualTo(keyboardTop));
      expect(cancel.bottom, lessThanOrEqualTo(keyboardTop));
      final band = tester.getRect(find.byKey(const ValueKey('tarot-name-band')));
      expect(band.top, greaterThanOrEqualTo(0));
      final scroll = tester.getRect(find.byKey(const ValueKey('keyboard-form-scroll')));
      expect(scroll.top, greaterThanOrEqualTo(band.bottom), reason: 'só os campos rolam');
      final focused = tester.getRect(find.byKey(const ValueKey('character-movement')));
      expect(focused.top, greaterThanOrEqualTo(scroll.top - .5));
      expect(focused.bottom, lessThanOrEqualTo(scroll.bottom + .5));
      final editable = find.descendant(of: find.byKey(const ValueKey('character-movement')), matching: find.byType(EditableText));
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue, reason: 'o campo não perde o foco ao abrir o teclado');
      expect(tester.takeException(), isNull);
      // Fechar o teclado volta ao layout de antes.
      tester.view.resetViewInsets();
      await _settle(tester);
      expect(find.byKey(const ValueKey('tarot-name-band')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });
  });

  group('4) exportação igual à 2.6.0', () {
    testWidgets('sem a carta de tarô: borda arredondada com gradiente do tema, sem selo nem moldura', (tester) async {
      await _pump(tester, Scaffold(body: SingleChildScrollView(child: Center(child: CharacterShareCard(character: _character(), system: _system())))), size: const Size(400, 1000));
      expect(find.byKey(const ValueKey('share-card')), findsOneWidget);
      expect(find.byKey(const ValueKey('share-seal')), findsNothing);
      expect(find.byKey(const ValueKey('share-frame')), findsNothing);
      expect(find.byKey(const ValueKey('share-name-band')), findsNothing);
      final box = tester.widget<DecoratedBox>(find.descendant(of: find.byKey(const ValueKey('share-card')), matching: find.byType(DecoratedBox)).first);
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(18));
      expect(decoration.gradient, isA<LinearGradient>());
      expect(File('lib/screens/character/character_share_image.dart').readAsStringSync(), contains('cacheHeight: characterSpriteCacheHeight('), reason: 'o cacheHeight da arte pintada continua');
      await _finish(tester);
    });
  });

  group('5) fundo das janelas (overlay)', () {
    test('card + 3% do destaque + 25% de preto; exemplos do pedido', () {
      expect(abyssPaletteFor('classic').overlay.toARGB32(), 0xFF121518);
      expect(abyssPaletteFor('vampire').overlay.toARGB32(), 0xFF120F10);
      expect(abyssPaletteFor('arcane').overlay.toARGB32(), 0xFF161220);
      for (final id in abyssPalettes.keys) {
        final p = abyssPaletteFor(id);
        final exact = Color.alphaBlend(Colors.black.withValues(alpha: .25), Color.alphaBlend(p.gold.withValues(alpha: .03), p.card));
        // Arredondado em 8 bits a cada passo: no máximo 1/255 por canal.
        for (final (a, b) in [(p.overlay.r, exact.r), (p.overlay.g, exact.g), (p.overlay.b, exact.b)]) {
          expect((a - b).abs(), lessThanOrEqualTo(1 / 255 + 1e-6), reason: id);
        }
        expect(p.overlay.a, 1);
      }
    });

    test('contraste do texto sobre o overlay ≥ 4,5 (cream e creamMuted), em todos os temas', () {
      for (final id in abyssPalettes.keys) {
        final p = abyssPaletteFor(id);
        expect(_contrast(p.cream, p.overlay), greaterThanOrEqualTo(4.5), reason: '$id cream');
        expect(_contrast(p.creamMuted, p.overlay), greaterThanOrEqualTo(4.5), reason: '$id creamMuted');
      }
    });

    test('diálogos, folhas, menus e listas suspensas no overlay; raised, cards e campos iguais', () {
      for (final id in abyssPalettes.keys) {
        final p = abyssPaletteFor(id);
        final theme = buildAppTheme(id, false);
        expect(theme.dialogTheme.backgroundColor, p.overlay, reason: id);
        expect((theme.dialogTheme.shape! as AbyssFrameBorder).background, p.overlay);
        expect(theme.bottomSheetTheme.backgroundColor, p.overlay);
        expect(theme.popupMenuTheme.color, p.overlay);
        expect((theme.popupMenuTheme.shape! as AbyssFrameBorder).background, p.overlay);
        expect(theme.canvasColor, p.overlay);
        expect(theme.dropdownMenuTheme.menuStyle!.backgroundColor!.resolve({}), p.overlay);
        expect(theme.cardTheme.color, p.card);
        expect((theme.cardTheme.shape! as AbyssFrameBorder).background, p.card);
        expect(theme.inputDecorationTheme.fillColor, p.track);
        expect(theme.floatingActionButtonTheme.backgroundColor, p.raised, reason: 'raised continua nos outros usos');
      }
    });

    testWidgets('carta de tarô: moldura e selo no overlay', (tester) async {
      await _openBasic(tester);
      final p = AbyssPalette.of(tester.element(find.byKey(const ValueKey('tarot-card'))));
      final painter = tester.widget<CustomPaint>(find.byKey(const ValueKey('tarot-frame'))).painter! as TarotFramePainter;
      expect(painter.fill, p.overlay);
      final seal = tester.widget<Container>(find.byKey(const ValueKey('tarot-seal')));
      expect((seal.decoration! as BoxDecoration).color, p.overlay);
      await _finish(tester);
    });
  });

  group('6) Fundo OLED', () {
    test('ligado: fundo, barra e trilhas em #000000, sem fumaça; destaques, cards e overlay iguais; contraste mantido', () {
      for (final id in abyssPalettes.keys) {
        final normal = abyssPaletteFor(id);
        final theme = buildAppTheme(id, false, oled: true);
        final p = theme.extension<AbyssPalette>()!;
        for (final color in [p.backgroundTop, p.backgroundMiddle, p.backgroundBottom, p.bar, p.track]) {
          expect(color, const Color(0xFF000000), reason: id);
        }
        expect(p.smoke.a, 0);
        expect(theme.appBarTheme.backgroundColor, const Color(0xFF000000));
        expect(theme.navigationBarTheme.backgroundColor, const Color(0xFF000000));
        expect(theme.inputDecorationTheme.fillColor, const Color(0xFF000000));
        expect((theme.inputDecorationTheme.enabledBorder! as AbyssInputBorder).background, const Color(0xFF000000));
        expect(p.gold, normal.gold);
        expect(p.card, normal.card);
        expect(p.overlay, normal.overlay);
        expect(theme.dialogTheme.backgroundColor, normal.overlay);
        // Texto sobre o preto e borda dos campos.
        expect(_contrast(p.cream, p.backgroundTop), greaterThanOrEqualTo(4.5), reason: '$id cream');
        expect(_contrast(p.creamMuted, p.backgroundTop), greaterThanOrEqualTo(4.5), reason: '$id creamMuted');
        final field = theme.inputDecorationTheme.fillColor!;
        final border = Color.alphaBlend((theme.inputDecorationTheme.enabledBorder! as AbyssInputBorder).borderSide.color, field);
        final normalTheme = buildAppTheme(id, false);
        final normalField = normalTheme.inputDecorationTheme.fillColor!;
        final normalBorder = Color.alphaBlend((normalTheme.inputDecorationTheme.enabledBorder! as AbyssInputBorder).borderSide.color, Color.alphaBlend(normalField, normal.card));
        expect(_contrast(border, field), greaterThanOrEqualTo(math.min(3, _contrast(normalBorder, Color.alphaBlend(normalField, normal.card))) - .05), reason: '$id borda do campo');
      }
      final off = buildAppTheme('classic', false).extension<AbyssPalette>()!;
      expect(off, abyssPaletteFor('classic'), reason: 'desligado: nada muda');
    });

    testWidgets('fundo do app: preto sólido e sem fumaça quando ligado; gradiente e fumaça quando desligado', (tester) async {
      Future<void> pumpBg(bool oled) async {
        await tester.pumpWidget(MaterialApp(theme: buildAppTheme('arcane', false, oled: oled), home: const AbyssBackground(child: SizedBox.expand())));
      }

      await pumpBg(true);
      final box = tester.widget<DecoratedBox>(find.descendant(of: find.byType(AbyssBackground), matching: find.byType(DecoratedBox)).first);
      expect((box.decoration as BoxDecoration).color, const Color(0xFF000000));
      expect((box.decoration as BoxDecoration).gradient, isNull);
      expect(find.byKey(const ValueKey('abyss-smoke')), findsNothing);
      await pumpBg(false);
      await tester.pumpAndSettle();
      final normal = tester.widget<DecoratedBox>(find.descendant(of: find.byType(AbyssBackground), matching: find.byType(DecoratedBox)).first);
      expect((normal.decoration as BoxDecoration).gradient, isA<LinearGradient>());
      expect(find.byKey(const ValueKey('abyss-smoke')), findsOneWidget);
    });

    testWidgets('Configurações: "Fundo OLED" desligado por padrão, textos de cada estado, salvo no aparelho, sem aviso', (tester) async {
      await _pump(tester, const SettingsScreen(), size: const Size(390, 2000));
      final tile = find.byKey(const ValueKey('settings-oled'));
      expect(tile, findsOneWidget);
      expect(find.descendant(of: tile, matching: find.text('Fundo OLED')), findsOneWidget);
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      expect(find.text('Deixe a escuridão prevalecer. Fundo em preto absoluto, ideal para telas OLED.'), findsOneWidget);
      // Junto do tema e do "reduzir animações" (na parte de aparência).
      expect(tester.getRect(tile).top, greaterThan(tester.getRect(find.text('Reduzir animações')).top));
      await tester.tap(tile);
      await _settle(tester);
      expect(_state.oledBackground, isTrue);
      expect(find.text('A escuridão prevalece. Desligue para voltar ao padrão, onde a luz prevalece.'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('oled_background'), isTrue);
      final reloaded = AppState();
      await reloaded.load();
      expect(reloaded.oledBackground, isTrue);
      expect(oledBackgroundDescription(false), 'Deixe a escuridão prevalecer. Fundo em preto absoluto, ideal para telas OLED.');
      await _finish(tester);
    });
  });

  group('7) Lobo Prata (lobisomem)', () {
    test('sprites werewolf_silver_*, arte pintada, no pubspec; outros temas iguais', () {
      for (final pose in ['normal', 'agony', 'critical', 'incapacitated']) {
        expect(characterSpritePath(themeId: 'ocean', pose: pose), 'assets/character2d/werewolf_silver_$pose.png');
      }
      expect(characterArtStyleFor('ocean'), CharacterArtStyle.painted);
      expect(characterSpritePath(themeId: 'forest', pose: 'normal'), 'assets/character2d/normal.png');
      expect(characterArtStyleFor('forest'), CharacterArtStyle.pixel);
      expect(characterSpritePath(themeId: 'arcane', pose: 'normal'), 'assets/character2d/arcane_normal.png');
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final pose in ['normal', 'agony', 'critical', 'incapacitated']) {
        expect(pubspec, contains('    - assets/character2d/werewolf_silver_$pose.png\n'));
        expect(File('assets/character2d/werewolf_silver_$pose.png').existsSync(), isTrue);
      }
    });

    test('canvas 736×640 cabe em 260×212 (BoxFit.contain), o mesmo nos 4 estados', () {
      for (final pose in ['normal', 'agony', 'critical', 'incapacitated']) {
        final bytes = File('assets/character2d/werewolf_silver_$pose.png').readAsBytesSync();
        final width = bytes.buffer.asByteData().getUint32(16);
        final height = bytes.buffer.asByteData().getUint32(20);
        expect((width, height), (736, 640), reason: pose);
        final fitted = applyBoxFit(BoxFit.contain, Size(width.toDouble(), height.toDouble()), const Size(characterSpriteAreaWidth, characterSpriteAreaHeight)).destination;
        expect(fitted.width, lessThanOrEqualTo(characterSpriteAreaWidth));
        expect(fitted.height, lessThanOrEqualTo(characterSpriteAreaHeight));
      }
    });
  });

  group('8) ficha: reconstruções', () {
    for (final tab in ['Ações', 'Status']) {
      testWidgets('aviso do AppState sem mudança não reconstrói a ficha ($tab)', (tester) async {
        await _pump(tester, const CharacterScreen(characterId: 'p1'), character: _character(), theme: 'arcane');
        final tabFinder = find.text(tab).hitTestable();
        if (tabFinder.evaluate().isNotEmpty) {
          await tester.tap(tabFinder.first);
          await _settle(tester);
        }
        var count = 0;
        w.debugOnRebuildDirtyWidget = (_, __) => count++;
        for (var i = 0; i < 20; i++) {
          _state.notifyListeners();
          await tester.pump();
        }
        w.debugOnRebuildDirtyWidget = null;
        // 2.7.0: Ações 1172 e Status 1557 reconstruções por aviso.
        final baseline = tab == 'Ações' ? 1172 : 1557;
        expect(count / 20, lessThan(baseline / 4), reason: '$tab: ${count / 20} por aviso');
        await _finish(tester);
      });
    }

    testWidgets('a ficha muda (no lugar) e a tela acompanha', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), character: _character());
      final c = _state.characters.single;
      c.name = 'Bruna';
      await _state.updateCharacter(c);
      await _settle(tester);
      expect(find.text('Bruna'), findsWidgets);
      await _state.setTheme('arcane');
      await _settle(tester);
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });
  });
}
