// 2.0.7 — imagem da ficha: "Sistema · Classe · Nível N" abaixo do nome e a
// seção HABILIDADES (passivas → iniciais → demais), com no máximo 6 linhas
// ("+N habilidades"), entre ATRIBUTOS e CONDIÇÕES; sem habilidades, sem a
// seção; tudo cabe no cartão (360x540) sem estouro.
// 2.0.8: todas as habilidades aparecem (sem "+N habilidades") e a altura do
// cartão vai de 540 a 640, com páginas quando precisa (autorizado).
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

RpgSystem _system() => RpgSystem(id: 's', name: 'Abismo', resources: ['Vida', 'Energia', 'Êxtase', 'Sanidade'], attributes: ['Força', 'Destreza', 'Vigor', 'Mente', 'Presença', 'Sorte']);

/// Ficha cheia: 4 recursos, 6 atributos, 4 condições e as habilidades:
/// manual, da árvore (tier 2, ramo Fogo), passiva, inicial e outra manual.
Character _sheet({List<String>? abilities, String className = 'Pirata'}) {
  final names = abilities ?? ['Tiro Certeiro', 'Chama Viva', 'Pele Grossa', 'Primeiro Passo', 'Grito'];
  return Character(
    id: 'p1',
    name: 'Aldebaran Montenegro de Vasconcelos',
    systemId: 's',
    className: className,
    level: 7,
    resourceValues: {'Vida': 17, 'Energia': 8, 'Êxtase': 2, 'Sanidade': 40},
    resourceMaxValues: {'Vida': 24, 'Energia': 12, 'Êxtase': 3, 'Sanidade': 60},
    attributes: {'Força': 1, 'Destreza': 2, 'Vigor': 3, 'Mente': 4, 'Presença': 5, 'Sorte': 6},
    conditions: ['Envenenado', 'Atordoado', 'Amedrontado', 'Cego'],
    abilities: names,
    abilityDetails: {
      'Tiro Certeiro': {'category': 'Habilidade', 'cost': 1, 'resource': 'Êxtase'},
      'Chama Viva': {'category': 'Magia', 'fromTree': 'n2'},
      'Pele Grossa': {'category': 'Passiva'},
      'Primeiro Passo': {'category': 'Habilidade', 'fromTree': 'n1', 'cost': 2, 'resource': 'Energia'},
      'Grito': {'category': 'Habilidade'},
    },
    skillTree: [
      {'id': 'n1', 'name': 'Primeiro Passo', 'parentId': '', 'level': 1, 'startUnlocked': true, 'unlocked': true, 'rank': 1, 'branchId': 'r1'},
      {'id': 'n2', 'name': 'Chama Viva', 'parentId': 'n1', 'level': 2, 'unlocked': true, 'rank': 1, 'branchId': 'r1'},
    ],
    skillTreeBranches: [
      {'id': 'r1', 'name': 'Fogo', 'color': 0xFFFF6B6B},
    ],
  );
}

Future<List<String>> _pump(WidgetTester tester, Character c, {String theme = 'abyss'}) async {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(details.toString());
  addTearDown(() => FlutterError.onError = previous);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'theme_id': theme});
  final state = AppState();
  await state.load();
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme(theme, false), home: Scaffold(body: Center(child: CharacterShareCard(character: c, system: _system())))),
  ));
  await tester.pump();
  FlutterError.onError = previous;
  return errors;
}

Finder _key(String key) => find.byKey(ValueKey(key));

String _richText(WidgetTester tester, String name) =>
    tester.widget<RichText>(find.descendant(of: _key('share-ability-$name'), matching: find.byType(RichText)).first).text.toPlainText();

void main() {
  test('subtítulo: Sistema · Classe · Nível N; sem classe, sem ela', () {
    expect(shareCardSubtitle(_sheet(), _system()), 'Abismo · Pirata · Nível 7');
    expect(shareCardSubtitle(_sheet(className: ''), _system()), 'Abismo · Nível 7');
  });

  test('ordem: passivas, iniciais (ramo Início), depois as demais na ordem da lista', () {
    final list = shareCardAbilities(_sheet());
    expect([for (final a in list) a.name], ['Pele Grossa', 'Primeiro Passo', 'Tiro Certeiro', 'Chama Viva', 'Grito']);
    expect([for (final a in list) a.detail], ['Passiva', 'Inicial · 2 Energia', '1 Êxtase', 'Tier II', '']);
  });

  // 2.7.0 (carta de tarô): "Sistema · Raça" embaixo do nome, "Classe · Nível
  // N" no selo da arte e as condições no rodapé; a ficha é mais alta (mais
  // espaço) para caber as 5 habilidades.
  testWidgets('cartão: subtítulo, HABILIDADES depois de ATRIBUTOS e antes do rodapé, filetes e textos', (tester) async {
    final errors = await _pump(tester, _sheet());
    expect(errors, isEmpty);
    expect(tester.widget<Text>(_key('share-subtitle')).data, 'Abismo');
    expect(find.descendant(of: _key('share-category'), matching: find.text('Pirata · Nível 7')), findsOneWidget);
    final attributes = tester.getRect(find.text('ATRIBUTOS'));
    final abilities = tester.getRect(find.text('HABILIDADES'));
    final conditions = tester.getRect(_key('share-conditions'));
    expect(attributes.top, lessThan(abilities.top));
    expect(abilities.top, lessThan(conditions.top));
    final names = ['Pele Grossa', 'Primeiro Passo', 'Tiro Certeiro', 'Chama Viva', 'Grito'].where((n) => _key('share-ability-$n').evaluate().isNotEmpty).toList();
    // Ordem na tela.
    final tops = [for (final n in names) tester.getRect(_key('share-ability-$n')).top];
    for (var i = 0; i + 1 < tops.length; i++) {
      expect(tops[i], lessThan(tops[i + 1]));
    }
    expect(tops.first, greaterThan(abilities.bottom));
    expect(tops.last, lessThan(conditions.top));
    if (names.length < 5) expect(tester.widget<Text>(_key('share-abilities-more')).data, '+${5 - names.length}');
    if (names.length < 5) return;
    // Textos e filetes.
    expect(_richText(tester, 'Pele Grossa'), 'Pele Grossa · Passiva');
    expect(_richText(tester, 'Primeiro Passo'), 'Primeiro Passo · Inicial · 2 Energia');
    expect(_richText(tester, 'Chama Viva'), 'Chama Viva · Tier II');
    expect(_richText(tester, 'Grito'), 'Grito');
    final context = tester.element(_key('share-ability-Grito'));
    Color stripe(String n) => tester.widget<Container>(_key('share-ability-stripe-$n')).color!;
    expect(stripe('Pele Grossa'), AbyssPalette.of(context).gold);
    expect(stripe('Chama Viva'), const Color(0xFFFF6B6B));
    expect(stripe('Primeiro Passo'), const Color(0xFFFF6B6B));
    expect(stripe('Grito'), Theme.of(context).colorScheme.primary);
    // Nome com peso 500.
    final span = tester.widget<RichText>(find.descendant(of: _key('share-ability-Grito'), matching: find.byType(RichText)).first).text as TextSpan;
    // O Text.rich fica dentro do span do estilo padrão.
    final inner = span.children!.first as TextSpan;
    expect(inner.children!.first.style!.fontWeight, FontWeight.w500);
    // Inventário não entra.
    expect(find.text('INVENTÁRIO'), findsNothing);
    expect(tester.getSize(_key('share-card')).width, shareCardWidth);
    expect(tester.getSize(_key('share-card')).height, inInclusiveRange(shareCardMinHeight, shareCardMaxHeight));
  });

  // 2.7.0: as que não cabem viram "+N" (no lugar da última linha).
  testWidgets('mais de 6: as que cabem e "+N"; cabe sem estouro em todos os temas', (tester) async {
    final many = [for (var i = 0; i < 9; i++) 'Habilidade com um nome bem comprido número $i'];
    for (final theme in ['abyss', 'vampire', 'cyberpunk', 'parchment']) {
      final errors = await _pump(tester, _sheet(abilities: many), theme: theme);
      expect(errors, isEmpty, reason: theme);
      final shown = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('share-ability-stripe-')).evaluate().length;
      expect(shown, lessThan(9));
      expect(tester.widget<Text>(_key('share-abilities-more')).data, '+${9 - shown}', reason: theme);
      // Tudo dentro do cartão (esta prévia mostra a página 1).
      final card = tester.getRect(_key('share-card'));
      expect(tester.getRect(find.text('Grimório')).bottom, lessThanOrEqualTo(card.bottom));
    }
  });

  testWidgets('poucas: todas as linhas, sem "+N"', (tester) async {
    final two = [for (var i = 0; i < 2; i++) 'H$i'];
    await _pump(tester, _sheet(abilities: two));
    expect(_key('share-abilities-more'), findsNothing);
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('share-ability-stripe-')), findsNWidgets(2));
  });

  testWidgets('sem habilidades: a seção não aparece', (tester) async {
    final errors = await _pump(tester, _sheet(abilities: []));
    expect(errors, isEmpty);
    expect(find.text('HABILIDADES'), findsNothing);
    expect(find.text('ATRIBUTOS'), findsOneWidget);
    // 2.7.0: as condições ficam no rodapé.
    expect(_key('share-conditions'), findsOneWidget);
  });

  testWidgets('a fonte das seções não diminuiu', (tester) async {
    await _pump(tester, _sheet());
    // 2.0.8: fontes proporcionais (pedido): seções 11 (eram 10) e conteúdo
    // 13 (era 11).
    expect(tester.widget<Text>(find.text('ATRIBUTOS')).style!.fontSize, 11);
    expect(tester.widget<Text>(_key('share-subtitle')).style!.fontSize, 13);
    // 2.7.0: condições no rodapé, em 11.
    expect(tester.widget<Text>(_key('share-conditions')).style!.fontSize, 11);
  });
}
