// 2.5.0 — pacote de acabamento visual: botões (normal, desativado e perigo),
// campos (altura e respiro), selos/contadores, ícones de lápis e lixeira,
// 16 cores de ramo + cor personalizada, cor do ramo nos detalhes, Codex da
// árvore em 3 caixas, "Codex" no lugar de "Códice", margem de 16 px do
// Codex, aba Seções com o Codex, Lobo Prata, barra compacta por cima do
// conteúdo e o texto do convite.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/theme.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/screens/settings/share_with_friend.dart';
import 'package:rpg_sheet_app/screens/systems/system_editor_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:rpg_sheet_app/widgets/attribute_dice.dart';
import 'package:rpg_sheet_app/widgets/codex.dart';
import 'package:rpg_sheet_app/widgets/count_badge.dart';
import 'package:rpg_sheet_app/widgets/danger_button.dart';
import 'package:rpg_sheet_app/widgets/tarot_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState _state;

void _view(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(390, 844),
  double textScale = 1,
  Character? character,
  RpgSystem? system,
  String theme = 'abyss',
  bool realFonts = false,
}) async {
  _view(tester, size, textScale: textScale);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'theme_id': theme});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, system ?? _system());
  if (character != null) _state.characters.add(character);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: realFonts ? _withRoboto(buildAppTheme(theme, false)) : buildAppTheme(theme, false), home: home),
  ));
  await _settle(tester);
}

/// Roboto e Material Icons do SDK (a fonte padrão dos testes desenha cada
/// letra como um quadrado e exagera as larguras), como na auditoria do Abissal.
Future<void> _loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) fail('Fontes do SDK não encontradas em ${dir.path}.');
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('${dir.path}/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }

  await load('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

ThemeData _withRoboto(ThemeData theme) => theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: 'Roboto'),
      appBarTheme: theme.appBarTheme.copyWith(titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(fontFamily: 'Roboto')),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

RpgSystem _system({bool branches = true, bool ranks = true}) => RpgSystem(
      id: 'sys',
      name: 'Sistema de Teste',
      attributes: ['Força', 'Destreza'],
      resources: ['Vida'],
      sections: ['História', 'Aparência'],
      treeBranches: branches,
      treeRanks: ranks,
    );

Character _character({String systemId = 'sys', List<Map<String, dynamic>> tree = const [], List<Map<String, dynamic>> branches = const []}) => Character(
      id: 'p1',
      name: 'Aaron',
      systemId: systemId,
      attributes: {'Força': 2, 'Destreza': 3},
      resourceValues: {'Vida': 10},
      resourceMaxValues: {'Vida': 10},
      inventory: ['Espada'],
      inventoryDetails: {'Espada': {'category': 'Arma', 'damage': '1d8'}},
      abilities: ['Golpe'],
      abilityDetails: {'Golpe': {'category': 'Técnica'}},
      skillTree: [for (final node in tree) {...node}],
      skillTreeBranches: [for (final branch in branches) {...branch}],
    );

const _branchTree = [
  {'id': 'a', 'name': 'Golpe Firme', 'parentId': '', 'level': 1, 'rank': 1, 'unlocked': true, 'branchId': 'r1', 'description': 'Um golpe.'},
  {'id': 'b', 'name': 'Sem Ramo', 'parentId': '', 'level': 1, 'rank': 1, 'unlocked': true, 'description': 'Geral.'},
];
const _branches = [
  {'id': 'r1', 'name': 'Ataque', 'color': 0xFFE03131},
];

/// Botões de amostra para ler o estilo resolvido pelo tema.
Widget _buttons() => Scaffold(
      body: Builder(
        builder: (context) => Column(children: [
          FilledButton(key: const ValueKey('filled'), onPressed: () {}, child: const Text('Salvar')),
          ElevatedButton(key: const ValueKey('elevated'), onPressed: () {}, child: const Text('Enviar')),
          OutlinedButton.icon(key: const ValueKey('outlined'), onPressed: () {}, icon: const Icon(Icons.add), label: const Text('Adicionar')),
          const FilledButton(key: ValueKey('disabled'), onPressed: null, child: Text('Desativado')),
          DangerButton(key: const ValueKey('danger'), label: 'Excluir', onPressed: () {}),
          const TextField(key: ValueKey('field'), decoration: InputDecoration(labelText: 'Nome')),
          DropdownButtonFormField<String>(
            key: const ValueKey('dropdown'),
            initialValue: 'a',
            style: abyssFieldValueStyle(context),
            decoration: const InputDecoration(labelText: 'Tipo'),
            items: const [DropdownMenuItem(value: 'a', child: Text('Arma'))],
            onChanged: (_) {},
          ),
          const Chip(key: ValueKey('chip'), label: Text('Selo')),
          CountBadge.number(12, key: const ValueKey('badge-12')),
          const EditIcon(key: ValueKey('edit-icon')),
          const DeleteIcon(key: ValueKey('delete-icon')),
        ]),
      ),
    );

/// Abre a aba [name] da ficha (rola a barra de abas até ela).
Future<void> _openTab(WidgetTester tester, String name) async {
  final label = find.text(name).first;
  await tester.ensureVisible(label);
  await tester.pump();
  await tester.tap(find.text(name).hitTestable().first);
  await _settle(tester);
}

ButtonStyleButton _button(WidgetTester tester, String key) =>
    tester.widget<ButtonStyleButton>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton), matchRoot: true).first);

/// Valor resolvido do estilo do botão (estilo do widget > tema do botão).
T? _resolve<T>(WidgetTester tester, String key, WidgetStateProperty<T?>? Function(ButtonStyle s) pick, {Set<WidgetState> states = const {}}) {
  final theme = Theme.of(tester.element(find.byKey(ValueKey(key))));
  final button = _button(tester, key);
  final themeStyle = switch (button) {
    FilledButton() => theme.filledButtonTheme.style,
    ElevatedButton() => theme.elevatedButtonTheme.style,
    _ => theme.outlinedButtonTheme.style,
  };
  for (final style in [button.style, themeStyle]) {
    final value = style == null ? null : pick(style)?.resolve(states);
    if (value != null) return value;
  }
  return null;
}

void main() {
  group('1) botões', () {
    testWidgets('Filled, Elevated e Outlined com o mesmo visual: dourado 10%, borda 1,5, texto goldLight, chanfro sem sombra', (tester) async {
      await _pump(tester, _buttons());
      final p = abyssPaletteFor('abyss');
      for (final key in ['filled', 'elevated', 'outlined']) {
        expect(_resolve<Color>(tester, key, (s) => s.backgroundColor), p.gold.withValues(alpha: .10), reason: key);
        expect(_resolve<Color>(tester, key, (s) => s.foregroundColor), p.goldLight, reason: key);
        final side = _resolve<BorderSide>(tester, key, (s) => s.side)!;
        expect(side.color, p.gold, reason: key);
        expect(side.width, 1.5, reason: key);
        final shape = _resolve<OutlinedBorder>(tester, key, (s) => s.shape)!;
        expect(shape, isA<AbyssFrameBorder>(), reason: key);
        final frame = shape as AbyssFrameBorder;
        expect(frame.chamfer, greaterThan(0), reason: '$key: chanfro');
        expect(frame.shadowOffset, 0, reason: '$key: sem sombra deslocada');
        expect(frame.innerWidth, 0, reason: '$key: sem contorno preto');
        expect(_resolve<double>(tester, key, (s) => s.elevation) ?? 0, 0, reason: key);
      }
      await _finish(tester);
    });

    testWidgets('desativado: sem fundo, borda e texto apagados (creamMuted)', (tester) async {
      await _pump(tester, _buttons());
      final p = abyssPaletteFor('abyss');
      const disabled = {WidgetState.disabled};
      final bg = _resolve<Color>(tester, 'disabled', (s) => s.backgroundColor, states: disabled);
      expect(bg == null || bg.a == 0, isTrue);
      final fg = _resolve<Color>(tester, 'disabled', (s) => s.foregroundColor, states: disabled)!;
      expect(fg.toARGB32() & 0xFFFFFF, p.creamMuted.toARGB32() & 0xFFFFFF);
      // 2.7.0: desativado = creamMuted a 55% (era 35%).
      expect(fg.a, closeTo(.55, .01));
      final side = _resolve<BorderSide>(tester, 'disabled', (s) => s.side, states: disabled)!;
      expect(side.color.toARGB32() & 0xFFFFFF, p.creamMuted.toARGB32() & 0xFFFFFF);
      expect(side.color.a, lessThan(.5));
      await _finish(tester);
    });

    testWidgets('perigo: mesmo esquema na cor de alerta, com a lixeira antes do texto', (tester) async {
      await _pump(tester, _buttons());
      // 2.6.0: a cor de alerta vem do tema (no Abissal, o vermelho kAlertRed)
      // e a lixeira é a TrashIcon desenhada no app.
      expect(kAlertRed, const Color(0xFFE24B4A));
      expect(_resolve<Color>(tester, 'danger', (s) => s.backgroundColor), kAlertRed.withValues(alpha: .10));
      expect(_resolve<Color>(tester, 'danger', (s) => s.foregroundColor), kAlertRed);
      final side = _resolve<BorderSide>(tester, 'danger', (s) => s.side)!;
      expect(side.color, kAlertRed);
      expect(side.width, 1.5);
      final icon = find.descendant(of: find.byKey(const ValueKey('danger')), matching: find.byType(TrashIcon));
      expect(icon, findsOneWidget);
      expect(tester.getCenter(icon).dx, lessThan(tester.getCenter(find.text('Excluir')).dx));
      await _finish(tester);
    });

    testWidgets('a confirmação de exclusão usa o botão de perigo', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), size: const Size(800, 2400), character: _character());
      await tester.tap(find.text('Inventário').first);
      await _settle(tester);
      await tester.tap(find.byTooltip('Excluir').first);
      await _settle(tester);
      expect(find.widgetWithText(DangerButton, 'Excluir'), findsOneWidget);
      await _finish(tester);
    });
  });

  group('2) campos', () {
    setUpAll(_loadRealFonts);

    testWidgets('respiro 14/12, rótulo 13,5 / 12,5 em creamMuted e altura mínima 52 (campo e lista)', (tester) async {
      await _pump(tester, _buttons());
      final theme = Theme.of(tester.element(find.byKey(const ValueKey('field'))));
      final input = theme.inputDecorationTheme;
      final padding = input.contentPadding!.resolve(TextDirection.ltr);
      expect(padding.top, 14);
      expect(padding.bottom, 12);
      expect(input.labelStyle?.fontSize, 13.5);
      expect(input.floatingLabelStyle?.fontSize, 12.5);
      final p = abyssPaletteFor('abyss');
      expect(input.labelStyle?.color, p.creamMuted);
      expect(input.floatingLabelStyle?.color, p.creamMuted);
      expect(abyssFieldMinHeight, 52);
      expect(tester.getSize(find.byKey(const ValueKey('field'))).height, greaterThanOrEqualTo(52));
      expect(tester.getSize(find.byKey(const ValueKey('dropdown'))).height, greaterThanOrEqualTo(52));
      // Valor da lista em creme, peso normal.
      final value = tester.widget<DefaultTextStyle>(find.ancestor(of: find.text('Arma'), matching: find.byType(DefaultTextStyle)).first).style;
      expect(value.color, p.cream);
      expect(value.fontWeight, FontWeight.w400);
      await _finish(tester);
    });

    for (final (name, tab, row) in [('item do inventário', 'Inventário', 'Espada'), ('Editar habilidade', 'Habilidades', 'Golpe')]) {
      testWidgets('360 px com texto 1,15: $name sem estouro', (tester) async {
        await _pump(tester, const CharacterScreen(characterId: 'p1'), size: const Size(360, 740), textScale: 1.15, character: _character(), realFonts: true);
        await _openTab(tester, tab);
        final rowText = find.text(row).hitTestable();
        if (rowText.evaluate().isEmpty) {
          await tester.drag(find.byType(NestedScrollView).first, const Offset(0, -300));
          await _settle(tester);
        }
        await tester.tap(find.text(row).hitTestable().first);
        await _settle(tester);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text(tab == 'Inventário' ? 'Editar item' : 'Editar habilidade'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _finish(tester);
      });
    }

    testWidgets('360 px com texto 1,15: editor de sistema sem estouro', (tester) async {
      await _pump(tester, SystemEditorScreen(system: _system()), size: const Size(360, 740), textScale: 1.15, realFonts: true);
      // Desce a tela inteira procurando estouro.
      for (var i = 0; i < 12; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -500));
        await _settle(tester);
        expect(tester.takeException(), isNull, reason: 'trecho $i');
      }
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });
  });

  group('3) selos e contadores', () {
    testWidgets('chip: fundo 10%, borda fina cheia e texto goldLight', (tester) async {
      await _pump(tester, _buttons());
      final p = abyssPaletteFor('abyss');
      final chip = Theme.of(tester.element(find.byKey(const ValueKey('chip')))).chipTheme;
      expect(chip.backgroundColor, p.gold.withValues(alpha: .10));
      // 2.6.0: borda e texto resolvidos por estado (não selecionado).
      final side = WidgetStateProperty.resolveAs<BorderSide?>(chip.side, const <WidgetState>{});
      expect(side?.color, p.gold);
      expect(side?.width, 1);
      // 2.7.0: a cor do texto é resolvida por estado dentro do TextStyle.
      expect(WidgetStateProperty.resolveAs<Color?>(chip.labelStyle?.color, const <WidgetState>{}), p.goldLight);
      await _finish(tester);
    });

    testWidgets('contador: número num círculo fixo, 2 dígitos sem cortar', (tester) async {
      await _pump(tester, _buttons(), textScale: 1.3);
      final badge = find.byKey(const ValueKey('badge-12'));
      final size = tester.getSize(badge);
      expect(size.width, size.height);
      final text = find.descendant(of: badge, matching: find.text('12'));
      expect(text, findsOneWidget);
      final textRect = tester.getRect(text);
      final badgeRect = tester.getRect(badge);
      expect(textRect.left, greaterThanOrEqualTo(badgeRect.left));
      expect(textRect.right, lessThanOrEqualTo(badgeRect.right));
      // 2.6.0: número fixo de 14 px; o FittedBox só a partir de 3 dígitos.
      expect(find.descendant(of: badge, matching: find.byType(FittedBox)), findsNothing);
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });

    testWidgets('_CountChip do editor de sistema com o número no círculo', (tester) async {
      final system = _system();
      system.attributes.addAll([for (var i = 0; i < 10; i++) 'Attr $i']);
      await _pump(tester, SystemEditorScreen(system: system), textScale: 1.3);
      final badge = find.byKey(const ValueKey('count-chip-Atributos'));
      expect(badge, findsOneWidget);
      expect(find.descendant(of: badge, matching: find.text('12')), findsOneWidget);
      final size = tester.getSize(badge);
      expect(size.width, size.height);
      expect(tester.takeException(), isNull);
      await _finish(tester);
    });
  });

  group('4) ícones', () {
    testWidgets('lápis: edit_outlined dourado; lixeira: delete_outline na cor de alerta', (tester) async {
      await _pump(tester, _buttons());
      final p = abyssPaletteFor('abyss');
      final edit = tester.widget<Icon>(find.descendant(of: find.byKey(const ValueKey('edit-icon')), matching: find.byType(Icon)));
      expect(edit.icon, Icons.edit_outlined);
      expect(edit.color, p.gold);
      // 2.6.0: a lixeira é a TrashIcon desenhada no app.
      final delete = tester.widget<TrashIcon>(find.descendant(of: find.byKey(const ValueKey('delete-icon')), matching: find.byType(TrashIcon)));
      expect(delete.color, kAlertRed);
      await _finish(tester);
    });

    testWidgets('na ficha, as lixeiras das listas ficam na cor de alerta, sem fundo', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), size: const Size(800, 2400), character: _character());
      await tester.tap(find.text('Inventário').first);
      await _settle(tester);
      final trash = find.descendant(of: find.byTooltip('Excluir').first, matching: find.byType(TrashIcon));
      expect(tester.widget<TrashIcon>(trash).color, kAlertRed);
      expect(find.byIcon(Icons.edit), findsNothing);
      await _finish(tester);
    });
  });

  group('5) árvore', () {
    test('16 cores: as 8 de antes nas mesmas posições e depois as 8 novas', () {
      expect(skillTreeBranchColors, hasLength(16));
      expect(skillTreeBranchColors.sublist(8).map((c) => c.toARGB32()).toList(), [
        0xFFE03131, 0xFFC8843C, 0xFFE8C872, 0xFFA9E34B, 0xFF66D9E8, 0xFF748FFC, 0xFFDA77F2, 0xFFCED4DA,
      ]);
    });

    Future<void> openBranchColor(WidgetTester tester) async {
      await _pump(tester, const SkillTreeScreen(characterId: 'p1'), size: const Size(390, 900), character: _character(tree: _branchTree, branches: _branches));
      await tester.tap(find.byTooltip('Ramos'));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('branch-color-button-r1')));
      await _settle(tester);
    }

    testWidgets('grade 4×4 e escolher uma cor salva o ARGB no ramo', (tester) async {
      await openBranchColor(tester);
      expect(find.byKey(const ValueKey('branch-color-grid')), findsOneWidget);
      for (var i = 0; i < 16; i++) {
        expect(find.byKey(ValueKey('branch-color-$i')), findsOneWidget);
      }
      final first = tester.getCenter(find.byKey(const ValueKey('branch-color-0')));
      final fifth = tester.getCenter(find.byKey(const ValueKey('branch-color-4')));
      final fourth = tester.getCenter(find.byKey(const ValueKey('branch-color-3')));
      expect(fourth.dy, first.dy, reason: '4 por linha');
      expect(fifth.dy, greaterThan(first.dy));
      await tester.tap(find.byKey(const ValueKey('branch-color-12')));
      await _settle(tester);
      expect(_state.characters.single.skillTreeBranches.single['color'], skillTreeBranchColors[12].toARGB32());
      await _finish(tester);
    });

    testWidgets('cor personalizada (matiz) salva o ARGB no ramo', (tester) async {
      await openBranchColor(tester);
      await tester.tap(find.byKey(const ValueKey('branch-color-custom')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('branch-color-hue')), findsOneWidget);
      await tester.drag(find.byKey(const ValueKey('branch-color-hue')), const Offset(60, 0));
      await _settle(tester);
      final slider = tester.widget<Slider>(find.byKey(const ValueKey('branch-color-hue')));
      await tester.tap(find.byKey(const ValueKey('branch-color-custom-apply')));
      await _settle(tester);
      final saved = _state.characters.single.skillTreeBranches.single['color'];
      expect(saved, isA<int>());
      expect(saved, skillTreeCustomColor(slider.value).toARGB32());
      await _finish(tester);
    });

    testWidgets('detalhes: círculo do estado, chip "Nível" e faixa da descrição na cor do ramo; sem ramo, na cor do tema', (tester) async {
      await _pump(tester, const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), character: _character(tree: _branchTree, branches: _branches));
      final p = abyssPaletteFor('abyss');
      const branchColor = Color(0xFFE03131);
      for (final (name, color, stripeColor) in [('Golpe Firme', branchColor, branchColor), ('Sem Ramo', p.gold, p.goldLine)]) {
        await tester.tap(find.text(name).first);
        await _settle(tester);
        final icon = tester.widget<Icon>(find.byKey(const ValueKey('node-state-icon')));
        expect(icon.color, color, reason: '$name: estado');
        // 2.6.0: o "Nível" virou o selo de categoria da carta de tarô.
        final chipBox = tester.widget<Container>(find.byKey(const ValueKey('node-level-chip')));
        final chipBorder = ((chipBox.decoration as ShapeDecoration).shape as AbyssFrameBorder).side;
        expect(chipBorder.color, color, reason: '$name: chip Nível');
        final stripe = find.descendant(of: find.byKey(const ValueKey('node-description')), matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).border is Border && ((w.decoration as BoxDecoration).border as Border).left.color == stripeColor));
        expect(stripe, findsWidgets, reason: '$name: faixa da descrição');
        // Lixeira na cor de alerta.
        expect(tester.widget<TrashIcon>(find.byType(TrashIcon).last).color, kAlertRed);
        await tester.tapAt(const Offset(5, 5));
        await _settle(tester);
        Navigator.of(tester.element(find.byType(SkillTreeScreen))).popUntil((r) => r.isFirst);
        await _settle(tester);
      }
      await _finish(tester);
    });

    testWidgets('Codex da árvore: 3 caixas, miniaturas dos estados, textos e Fechar', (tester) async {
      await _pump(tester, const SkillTreeScreen(characterId: 'p1'), size: const Size(390, 900), character: _character(tree: _branchTree, branches: _branches));
      final button = find.byKey(const ValueKey('skill-tree-codex-button'));
      expect(find.descendant(of: button, matching: find.text('Codex')), findsOneWidget);
      await tester.tap(button);
      await _settle(tester);
      for (final box in ['codex-branches', 'codex-states', 'codex-ranks']) {
        expect(find.byKey(ValueKey(box)), findsOneWidget, reason: box);
      }
      for (final (id, _, _) in skillTreeCodexStates) {
        final mini = find.byKey(ValueKey('codex-mini-$id'));
        expect(mini, findsOneWidget, reason: id);
        final size = tester.getSize(mini);
        expect(size.width, 56);
        expect(size.height, 26);
      }
      for (final text in [
        'Já é sua. Toque para ver os detalhes.',
        'Pode ser desbloqueada agora.',
        'Outra escolha ou pré-requisito pendente.',
        'Abre quando o personagem chega ao nível.',
        '1º ponto: a habilidade como foi aprendida.',
        '2º ponto: a versão aprimorada.',
        '3º ponto: o máximo da habilidade.',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.byKey(const ValueKey('codex-branch-r1')), findsOneWidget);
      // 2.6.0: o Codex é a carta de tarô (16 px de margem lateral).
      final dialog = tester.widget<Dialog>(find.descendant(of: find.byType(TarotDialog), matching: find.byType(Dialog)));
      expect(dialog.insetPadding, kTarotInsetPadding);
      expect(kTarotInsetPadding.left, 16);
      expect(kCodexInsetPadding.left, 16);
      expect(kCodexInsetPadding.right, 16);
      await tester.tap(find.byKey(const ValueKey('tarot-close')) /* 2.7.0: Fechar do TarotDialog */);
      await _settle(tester);
      expect(find.byType(TarotDialog), findsNothing);
      await _finish(tester);
    });

    testWidgets('Codex da árvore sem ramos nem aprimoramento: só Estados', (tester) async {
      await _pump(tester, const SkillTreeScreen(characterId: 'p1'), size: const Size(390, 900), system: _system(branches: false, ranks: false), character: _character(tree: _branchTree));
      await tester.tap(find.byKey(const ValueKey('skill-tree-codex-button')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('codex-branches')), findsNothing);
      expect(find.byKey(const ValueKey('codex-states')), findsOneWidget);
      expect(find.byKey(const ValueKey('codex-ranks')), findsNothing);
      await _finish(tester);
    });
  });

  group('6) Codex', () {
    testWidgets('atributos: botão "Codex" na ficha', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), size: const Size(800, 1600), character: _character());
      // Em 800 px todas as abas cabem: toca direto (sem rolar a ficha).
      await tester.tap(find.text('Status').hitTestable().first);
      await _settle(tester);
      final button = find.byKey(const ValueKey('attribute-codex'));
      expect(find.descendant(of: button, matching: find.text('Codex')), findsOneWidget);
      expect(find.textContaining('Códice'), findsNothing);
      await tester.tap(button);
      await _settle(tester);
      expect(find.descendant(of: find.byType(TarotDialog), matching: find.text('Codex')), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('atributos: janela "Codex" com margem lateral de 16 px no celular', (tester) async {
      await _pump(
        tester,
        Builder(builder: (context) => Scaffold(body: Center(child: TextButton(
          onPressed: () => showAttributeCodex(context, _system()),
          child: const Text('abrir'),
        )))),
      );
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final dialog = find.byType(TarotDialog);
      expect(find.descendant(of: dialog, matching: find.text('Codex')), findsOneWidget);
      expect(tester.widget<Dialog>(find.descendant(of: dialog, matching: find.byType(Dialog))).insetPadding, kTarotInsetPadding);
      final rect = tester.getRect(find.descendant(of: dialog, matching: find.byType(Material)).first);
      expect(rect.left, closeTo(16, .5));
      expect(rect.right, closeTo(390 - 16, .5));
      await _finish(tester);
    });
  });

  group('7) aba Seções', () {
    Future<void> openSections(WidgetTester tester, {String systemId = 'sys'}) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), size: const Size(390, 1600), character: _character(systemId: systemId));
      await _openTab(tester, 'Seções');
    }

    testWidgets('sem o chip com o nome do sistema; botão Codex com os 3 textos', (tester) async {
      await openSections(tester);
      final tab = find.byKey(const ValueKey('sections-header'));
      expect(find.descendant(of: tab, matching: find.byType(Chip)), findsNothing);
      expect(find.descendant(of: tab, matching: find.text('Sistema de Teste')), findsNothing);
      expect(find.descendant(of: tab, matching: find.byKey(const ValueKey('sections-codex'))), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sections-codex')));
      await _settle(tester);
      for (final text in [
        'Seções são campos de texto livre definidos pelo sistema, como História, Aparência ou Anotações.',
        'Toque numa seção para escrever. O texto fica salvo só nesta ficha.',
        'Para criar, renomear ou reordenar seções, edite o sistema. A mudança vale para todas as fichas dele.',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(tester.widget<Dialog>(find.descendant(of: find.byType(TarotDialog), matching: find.byType(Dialog))).insetPadding, kTarotInsetPadding);
      expect(find.text('Fechar'), findsOneWidget);
      await tester.tap(find.text('Fechar'));
      await _settle(tester);
      expect(find.byType(TarotDialog), findsNothing);
      await _finish(tester);
    });

    testWidgets('"Editar seções do sistema" abre o editor na parte de Seções', (tester) async {
      await openSections(tester);
      await tester.tap(find.byKey(const ValueKey('sections-codex')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('sections-codex-edit-system')));
      await _settle(tester);
      expect(find.byType(SystemEditorScreen), findsOneWidget);
      final title = find.text('Seções da ficha').last;
      expect(title, findsOneWidget);
      final top = tester.getRect(title).top;
      expect(top, greaterThanOrEqualTo(0));
      expect(top, lessThan(1600 * .5), reason: 'rolado até Seções');
      await _finish(tester);
    });

    testWidgets('sem o sistema da ficha (usa outro de reserva), sem o atalho', (tester) async {
      await openSections(tester, systemId: 'nao-existe');
      await tester.tap(find.byKey(const ValueKey('sections-codex')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('sections-codex-edit-system')), findsNothing);
      expect(find.text('Fechar'), findsOneWidget);
      await _finish(tester);
    });
  });

  group('8) Lobo Prata', () {
    test("'ocean' vira Lobo Prata (id e cores iguais)", () {
      final preset = themePreset('ocean');
      expect(preset.id, 'ocean');
      expect(preset.name, 'Lobo Prata');
      expect(preset.description, 'Prata lunar e cinza frio, com o instinto da matilha.');
      expect(preset.icon, Icons.pets);
      expect(preset.seed, const Color(0xFF9FB8D0));
      expect(appThemes.where((t) => t.name == 'Elemento Ar'), isEmpty);
    });

    test('ícones principais e das abas de lobo; dados e ajustes como antes', () {
      expect(themedMainIcon('ocean', 'characters'), Icons.groups_3_outlined);
      expect(themedMainIcon('ocean', 'systems'), Icons.nightlight_round);
      expect(themedMainIcon('ocean', 'tree'), Icons.forest);
      expect(themedMainIcon('ocean', 'campaigns'), Icons.pets);
      expect(themedMainIcon('ocean', 'dice'), Icons.casino_outlined);
      expect(themedMainIcon('ocean', 'settings'), Icons.tune);
      for (final role in ['general', 'attributes', 'attributesResources', 'actions', 'skills', 'resources', 'sections', 'extras', 'inventory', 'abilities', 'skillTree']) {
        final icon = themedIcon('ocean', role);
        expect(icon, isNot(Icons.air), reason: role);
        expect(icon, isNot(Icons.cloud_outlined), reason: role);
      }
      expect(themedIcon('ocean', 'general'), Icons.pets);
      // Papel sem ícone próprio continua caindo no Clássico.
      expect(themedIcon('ocean', 'combat'), themedIcon('classic', 'combat'));
    });
  });

  group('9) barra compacta', () {
    testWidgets('aparece por cima, sem mudar o tamanho nem pular o corpo; abas fixas visíveis e tocáveis', (tester) async {
      // A ficha empurrada sobre outra tela (há para onde voltar).
      await _pump(
        tester,
        Builder(builder: (context) => Scaffold(body: Center(child: TextButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CharacterScreen(characterId: 'p1'))),
          child: const Text('abrir'),
        )))),
        size: const Size(390, 800),
        character: _character(),
      );
      await tester.tap(find.text('abrir'));
      await _settle(tester);
      final scroll = find.byType(NestedScrollView).first;
      final pages = find.byType(PageView);
      final tabs = find.text('Inventário').first;
      expect(find.byKey(const ValueKey('sheet-compact-bar')), findsNothing);
      // Sem Scaffold.appBar: a barra fica por cima do conteúdo.
      expect(tester.widget<Scaffold>(find.ancestor(of: scroll, matching: find.byType(Scaffold)).first).appBar, isNull);
      var lastTop = tester.getRect(pages).top;
      var shown = false;
      for (var i = 0; i < 30 && !shown; i++) {
        await tester.drag(scroll, const Offset(0, -30));
        await _settle(tester);
        final top = tester.getRect(pages).top;
        // A rolagem anda no máximo o que foi arrastado (sem salto ao aparecer a barra).
        expect(lastTop - top, lessThanOrEqualTo(30.5), reason: 'passo $i');
        expect(top, lessThanOrEqualTo(lastTop + .5), reason: 'passo $i');
        lastTop = top;
        if (find.byKey(const ValueKey('sheet-compact-bar')).evaluate().isNotEmpty) shown = true;
      }
      expect(shown, isTrue);
      final bar = tester.getRect(find.byKey(const ValueKey('sheet-compact-bar')));
      expect(find.descendant(of: find.byKey(const ValueKey('sheet-compact-bar')), matching: find.byKey(const ValueKey('appbar-name'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('sheet-compact-bar')), matching: find.byType(BackButton)), findsOneWidget);
      final tabRect = tester.getRect(tabs);
      expect(tabRect.top, greaterThanOrEqualTo(bar.bottom - .5), reason: 'abas abaixo da barra');
      await tester.tap(tabs);
      await _settle(tester);
      expect(find.text('Espada'), findsWidgets, reason: 'aba tocável');
      await _finish(tester);
    });

    testWidgets('tela dividida: a barra cobre só o painel do cabeçalho', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), size: const Size(1300, 700), character: _character());
      final left = find.byKey(const ValueKey('sheet-split-left'));
      expect(left, findsOneWidget);
      final rightTabsBefore = tester.getRect(find.byKey(const ValueKey('sheet-split-right')));
      await tester.drag(find.descendant(of: left, matching: find.byType(NestedScrollView)), const Offset(0, -600));
      await _settle(tester);
      final bar = find.byKey(const ValueKey('sheet-compact-bar'));
      expect(bar, findsOneWidget);
      expect(tester.getRect(bar).right, lessThanOrEqualTo(tester.getRect(left).right + .5));
      expect(tester.getRect(find.byKey(const ValueKey('sheet-split-right'))), rightTabsBefore);
      await _finish(tester);
    });
  });

  group('10) convite', () {
    test('mensagem com e sem endereço', () {
      expect(friendShareMessage('https://exemplo.test'),
          '⚔️ Um novo tomo foi aberto. No Grimório, cada ficha guarda sua história. Abra o portão e instale no celular: https://exemplo.test');
      expect(friendShareMessage(''), '⚔️ Um novo tomo foi aberto. No Grimório, cada ficha guarda sua história.');
    });

    test('descrição do site e do app instalado', () {
      const description = 'Fichas de RPG com árvore de habilidades, inventário e Modo Mestre.';
      expect(File('web/index.html').readAsStringSync(), contains('<meta name="description" content="$description">'));
      expect(File('web/manifest.json').readAsStringSync(), contains('"description": "$description"'));
    });
  });
}
