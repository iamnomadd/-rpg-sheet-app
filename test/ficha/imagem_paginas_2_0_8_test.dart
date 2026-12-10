// 2.0.8 — imagem da ficha: fontes proporcionais à largura de 360, todos os
// recursos e todas as habilidades (sem "+N"), descrição das habilidades e
// páginas: uma página de 2:3 até 9:16; acima disso, páginas de 9:16 sem
// cortar item, com "(cont.)" e "1/2" no rodapé. A tela de compartilhar
// empilha as páginas com rolagem e não estoura.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_share_image.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _resources = ['Vida', 'Energia', 'Êxtase', 'Sanidade', 'Fé', 'Fôlego'];

RpgSystem _system() => RpgSystem(id: 's', name: 'Abismo', resources: _resources, attributes: ['Força', 'Destreza', 'Vigor']);

/// Ficha com [count] habilidades manuais, cada uma com descrição longa
/// (quando [descriptions]).
Character _sheet({int count = 2, bool descriptions = true}) {
  final names = [for (var i = 1; i <= count; i++) 'Habilidade $i'];
  return Character(
    id: 'p1',
    name: 'Ana',
    systemId: 's',
    className: 'Pirata',
    level: 3,
    resourceValues: {for (final r in _resources) r: 5},
    resourceMaxValues: {for (final r in _resources) r: 10},
    attributes: {'Força': 1, 'Destreza': 2, 'Vigor': 3},
    conditions: ['Envenenado'],
    abilities: names,
    abilityDetails: {for (final n in names) n: {'category': 'Habilidade', 'cost': 1, 'resource': 'Energia'}},
    abilityDescriptions: descriptions
        ? {for (final n in names) n: 'Uma descrição comprida o bastante para ocupar duas linhas inteiras no cartão da imagem da ficha, e mais um pouco para cortar.'}
        : const {},
  );
}

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({'auto_sync': false});
  final state = AppState();
  await state.load();
  return state;
}

/// Prévia da tela de compartilhar (com as páginas) no tamanho [size].
Future<List<String>> _pumpScreen(WidgetTester tester, Character c, {Size size = const Size(800, 1400)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(details.toString());
  addTearDown(() => FlutterError.onError = previous);
  final state = await _state();
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: CharacterShareImageScreen(character: c, system: _system())),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  FlutterError.onError = previous;
  return errors;
}

/// Tamanhos das páginas calculados para [c].
Future<List<Size>> _sizes(WidgetTester tester, Character c) async {
  late List<Size> sizes;
  final state = await _state();
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(
      theme: buildAppTheme('abyss', false),
      home: Builder(builder: (context) {
        sizes = shareCardPageSizes(context, c, _system());
        return const SizedBox();
      }),
    ),
  ));
  return sizes;
}

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _page(int n) => _key(n == 1 ? 'share-card' : 'share-card-page-$n');

void main() {
  test('nome dos arquivos: uma página, o nome de hoje; mais, "-1", "-2"', () {
    expect(shareImageFileName('Ana'), 'Ana.png');
    expect(shareImageFileName('Ana', page: 1), 'Ana-1.png');
    expect(shareImageFileName('Ana', page: 2), 'Ana-2.png');
  });

  testWidgets('ficha pequena: 1 página, largura 360, entre 2:3 e 9:16, sem "1/1"', (tester) async {
    final c = _sheet(count: 1, descriptions: false);
    final sizes = await _sizes(tester, c);
    expect(sizes, hasLength(1));
    expect(sizes.single.width, shareCardWidth);
    expect(sizes.single.height, inInclusiveRange(shareCardMinHeight, shareCardMaxHeight));
    expect(shareCardMinHeight / shareCardWidth, 3 / 2);
    expect(shareCardMaxHeight / shareCardWidth, closeTo(16 / 9, 0.001));
    expect(shareImageWidth, 1080);

    final errors = await _pumpScreen(tester, c);
    expect(errors, isEmpty, reason: errors.join('\n'));
    expect(tester.getSize(_page(1)), sizes.single);
    expect(_page(2), findsNothing);
    expect(_key('share-page-number'), findsNothing);
    expect(find.descendant(of: _page(1), matching: find.text('Grimório')), findsOneWidget);
  });

  // 2.7.0: a carta de tarô limita as habilidades e mostra "+N" (uma
  // página); as páginas de 9:16 ficam só para fichas com recursos demais.
  testWidgets('ficha grande (12 habilidades): 1 carta, "+N", nenhum item cortado', (tester) async {
    final c = _sheet(count: 12);
    final sizes = await _sizes(tester, c);
    expect(sizes, hasLength(1));
    expect(sizes.single.width, shareCardWidth);
    expect(sizes.single.height, inInclusiveRange(shareCardMinHeight, shareCardMaxHeight));

    final errors = await _pumpScreen(tester, c, size: const Size(800, 3000));
    expect(errors, isEmpty, reason: errors.join('\n'));
    final page = _page(1);
    final box = tester.getRect(page);
    final shown = c.abilities.where((name) => _key('share-ability-$name').evaluate().isNotEmpty).toList();
    expect(shown, isNotEmpty);
    for (final name in shown) {
      final rect = tester.getRect(_key('share-ability-$name'));
      expect(rect.top >= box.top && rect.bottom <= box.bottom, isTrue, reason: '$name cortada');
    }
    expect(tester.widget<Text>(_key('share-abilities-more')).data, '+${c.abilities.length - shown.length}');
    expect(_key('share-page-number'), findsNothing);
    expect(_page(2), findsNothing);
  });

  testWidgets('recursos demais: páginas de 9:16, nenhum item cortado, "1/2" e "(cont.)"', (tester) async {
    final many = [for (var i = 1; i <= 30; i++) 'Recurso $i'];
    final system = RpgSystem(id: 's', name: 'Abismo', resources: many, attributes: ['Força', 'Destreza', 'Vigor']);
    final c = _sheet(count: 2)
      ..resourceValues = {for (final r in many) r: 5}
      ..resourceMaxValues = {for (final r in many) r: 10};
    late List<Size> sizes;
    final state = await _state();
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        theme: buildAppTheme('abyss', false),
        home: Builder(builder: (context) {
          sizes = shareCardPageSizes(context, c, system);
          return const SizedBox();
        }),
      ),
    ));
    expect(sizes.length, greaterThanOrEqualTo(2));
    for (final size in sizes) {
      expect(size, const Size(shareCardWidth, shareCardMaxHeight));
    }
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: CharacterShareImageScreen(character: c, system: system)),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    final pages = [for (var n = 1; n <= sizes.length; n++) _page(n)];
    for (var n = 1; n <= pages.length; n++) {
      expect(find.descendant(of: pages[n - 1], matching: find.text('$n/${pages.length}')), findsOneWidget);
    }
    for (final r in many) {
      final rect = tester.getRect(_key('share-resource-$r'));
      final inside = pages.where((page) {
        final box = tester.getRect(page);
        return rect.top >= box.top && rect.bottom <= box.bottom;
      });
      expect(inside, hasLength(1), reason: '$r cortado entre páginas');
    }
    expect(find.descendant(of: pages[1], matching: _key('share-small-name')), findsOneWidget);
    expect(find.descendant(of: pages[1], matching: _key('share-subtitle')), findsNothing);
  });

  testWidgets('todos os recursos aparecem; habilidades que não cabem viram "+N"', (tester) async {
    final c = _sheet(count: 8, descriptions: false);
    await _pumpScreen(tester, c, size: const Size(800, 3000));
    for (final r in _resources) {
      expect(_key('share-resource-$r'), findsOneWidget, reason: r);
    }
    final shown = c.abilities.where((name) => _key('share-ability-$name').evaluate().isNotEmpty).length;
    final more = _key('share-abilities-more');
    if (shown < c.abilities.length) {
      expect(tester.widget<Text>(more).data, '+${c.abilities.length - shown}');
    } else {
      expect(more, findsNothing);
    }
  });

  testWidgets('fontes: nome 20 (títulos), subtítulo 13, seção 11 dourado, conteúdo 13, sem descrição', (tester) async {
    final c = _sheet(count: 1)..conditions = [];
    c.abilities.add('Sem texto');
    c.abilityDetails['Sem texto'] = {'category': 'Passiva'};
    await _pumpScreen(tester, c);
    final card = _page(1);
    Text text(String data) => tester.widget<Text>(find.descendant(of: card, matching: find.text(data)));

    expect(text('Ana').style?.fontSize, 20);
    expect(text('Ana').style?.fontFamily, abyssTitleFontFamily);
    expect(tester.widget<Text>(_key('share-subtitle')).style?.fontSize, 13);
    final section = tester.widget<Text>(find.descendant(of: card, matching: find.text('ATRIBUTOS')));
    expect(section.style?.fontSize, 11);
    expect(section.style?.letterSpacing, greaterThan(0));
    expect(section.style?.color, text('HABILIDADES').style?.color);
    // Atributos: nome 11 (secundário) embaixo da arte e do dado.
    expect(text('Força').style?.fontSize, 11);
    // "Nenhuma condição ativa" no rodapé.
    expect(text('Nenhuma condição ativa').style?.fontSize, 11);

    // Habilidade: nome (500) + " · detalhe" (13) numa linha, sem descrição.
    final rich = tester.widget<RichText>(find.descendant(of: _key('share-ability-Habilidade 1'), matching: find.byType(RichText)).first);
    final spans = (rich.text as TextSpan).children!.first as TextSpan;
    final name = spans.children![0] as TextSpan;
    final detail = spans.children![1] as TextSpan;
    expect(name.text, 'Habilidade 1');
    expect(name.style?.fontSize, 13);
    expect(name.style?.fontWeight, FontWeight.w500);
    expect(detail.text, startsWith(' · '));
    expect(detail.style?.fontSize, 13);
    expect(rich.maxLines, 1);
    expect(_key('share-ability-description-Habilidade 1'), findsNothing);
    expect(_key('share-ability-Sem texto'), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(1920, 1080)]) {
    testWidgets('tela de compartilhar sem estouro em ${size.width.toInt()}x${size.height.toInt()} (1 e várias páginas)', (tester) async {
      for (final c in [_sheet(count: 1), _sheet(count: 12)]) {
        final errors = await _pumpScreen(tester, c, size: size);
        expect(errors, isEmpty, reason: errors.join('\n'));
        expect(find.text('Compartilhar'), findsOneWidget);
        expect(find.text('Salvar imagem'), findsOneWidget);
        // As páginas rolam até o fim sem erro.
        await tester.drag(_key('share-pages'), const Offset(0, -5000));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
    });
  }
}
