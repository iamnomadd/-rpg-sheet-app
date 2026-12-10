// 2.0.7 — árvore organizada por tier: cada tier tem o cabeçalho e, abaixo,
// as habilidades de todos os ramos (um cartão por linha, na largura toda),
// com o filete e o rótulo do ramo; sem linhas entre os nós; tiers em colunas
// na tela larga; modo compacto com cartões de uma linha.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fire = 0xFFFF6B6B;
const _ice = 0xFF4DABF7;

Map<String, dynamic> _node(String id, {String parent = '', int? level, String branch = '', bool unlocked = false, String description = '', String group = '', bool classTree = false}) => {
      'id': id,
      'name': 'Nó $id',
      'parentId': parent,
      if (level != null) 'level': level,
      if (branch.isNotEmpty) 'branchId': branch,
      if (unlocked) ...{'unlocked': true, 'rank': 1},
      if (description.isNotEmpty) 'description': description,
      if (group.isNotEmpty) 'exclusiveGroup': group,
      if (classTree) 'classTree': true,
    };

const _branchList = [
  {'id': 'r1', 'name': 'Fogo', 'color': _fire},
  {'id': 'r2', 'name': 'Gelo', 'color': _ice},
];

/// Dois ramos, cada um com um nó em cada tier (ordem na lista: Gelo antes
/// de Fogo nos nós, mas os ramos da árvore são Fogo, depois Gelo).
List<Map<String, dynamic>> _twoBranches() => [
      _node('g1', level: 1, branch: 'r2', unlocked: true),
      _node('f1', level: 1, branch: 'r1', unlocked: true, description: 'Queima tudo.\nSegunda linha.'),
      _node('g2', parent: 'g1', level: 2, branch: 'r2'),
      _node('f2', parent: 'f1', level: 2, branch: 'r1'),
      _node('f3', parent: 'f2', level: 3, branch: 'r1'),
    ];

Future<void> _pump(
  WidgetTester tester,
  List<Map<String, dynamic>> tree, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
  bool branches = true,
  bool exclusive = false,
  bool compact = false,
  int level = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'compact_mode': compact});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', resources: ['Vida'], treeBranches: branches, treeExclusive: exclusive));
  state.characters.add(Character(id: 'p1', name: 'Ana', systemId: 'sys', level: level, skillTree: tree, skillTreeBranches: branches ? [for (final b in _branchList) Map<String, dynamic>.of(b)] : []));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SkillTreeScreen(characterId: 'p1')),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Finder _key(String key) => find.byKey(ValueKey(key));
Finder _card(String id) => _key('skill-node-stripe-$id');

/// 2.6.0: o filete perto da cor de alerta leva contorno (cor na decoração).
Color? _stripeColor(Container c) => c.color ?? (c.decoration as BoxDecoration?)?.color;

Rect _rect(WidgetTester tester, String id) => tester.getRect(find.ancestor(of: _card(id), matching: find.byType(Material)).first);

void main() {
  testWidgets('agrupado por tier: ramos diferentes no mesmo tier, na ordem dos ramos e na largura toda', (tester) async {
    await _pump(tester, _twoBranches());
    final t1 = tester.getRect(_key('skill-tree-tier-1'));
    final t2 = tester.getRect(_key('skill-tree-tier-2'));
    final t3 = tester.getRect(_key('skill-tree-tier-3'));
    double top(String id) => _rect(tester, id).top;
    // Tier I: Fogo (f1) e depois Gelo (g1); Tier II: f2 e g2; Tier III: f3.
    expect(t1.bottom, lessThan(top('f1')));
    expect(top('f1'), lessThan(top('g1')));
    expect(top('g1'), lessThan(t2.top));
    expect(t2.bottom, lessThan(top('f2')));
    expect(top('f2'), lessThan(top('g2')));
    expect(top('g2'), lessThan(t3.top));
    expect(t3.bottom, lessThan(top('f3')));
    // Um por linha, na largura toda (margem 16).
    for (final id in ['f1', 'g1', 'f2', 'g2', 'f3']) {
      final r = _rect(tester, id);
      expect(r.left, closeTo(16, 1), reason: id);
      expect(r.right, closeTo(390 - 16, 1), reason: id);
    }
    // Sem as linhas entre os nós.
    expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_SkillTreePainter'), findsNothing);
    expect(find.text('Fogo'), findsNothing, reason: 'sem os títulos de ramo da 2.0.5');
    await _finish(tester);
  });

  testWidgets('cartão: filete de 4 px e rótulo na cor do ramo; ícone; nome peso 500; descrição de uma linha', (tester) async {
    await _pump(tester, _twoBranches());
    final stripe = tester.widget<Container>(_card('f1'));
    expect(tester.getSize(_card('f1')).width, 4);
    expect(_stripeColor(stripe), const Color(_fire));
    expect(_stripeColor(tester.widget<Container>(_card('g1'))), const Color(_ice));
    final label = tester.widget<Text>(_key('skill-node-branch-f1'));
    expect(label.data, 'FOGO');
    expect(label.style?.color, const Color(_fire));
    expect(tester.widget<Text>(_key('skill-node-branch-g1')).data, 'GELO');
    final name = tester.widget<Text>(find.text('Nó f1'));
    expect(name.style?.fontWeight, FontWeight.w500);
    final desc = tester.widget<Text>(_key('skill-node-desc-f1'));
    expect(desc.data, 'Queima tudo.');
    expect(desc.maxLines, 1);
    expect(desc.overflow, TextOverflow.ellipsis);
    // O rótulo fica acima do nome e o ícone à esquerda dos textos.
    expect(tester.getRect(_key('skill-node-branch-f1')).bottom, lessThanOrEqualTo(tester.getRect(find.text('Nó f1')).top));
    expect(tester.getRect(_key('skill-node-icon-f1')).right, lessThan(tester.getRect(find.text('Nó f1')).left));
    await _finish(tester);
  });

  testWidgets('sem ramos: sem rótulo e filete na cor padrão do tema', (tester) async {
    await _pump(tester, branches: false, [_node('a', level: 1, unlocked: true), _node('b', parent: 'a', level: 2)]);
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('skill-node-branch-')), findsNothing);
    final context = tester.element(_card('a'));
    expect(_stripeColor(tester.widget<Container>(_card('a'))), Theme.of(context).colorScheme.primary);
    expect(_key('skill-tree-tier-1'), findsOneWidget);
    expect(_key('skill-tree-tier-2'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('estados: fechada com cadeado à direita e filete apagado; disponível com "+ Disponível" e tracejado; desbloqueada sem nada', (tester) async {
    await _pump(tester, exclusive: true, [
      _node('r', level: 1, branch: 'r1', unlocked: true),
      _node('x', parent: 'r', level: 2, branch: 'r1', group: 'g', unlocked: true),
      _node('y', parent: 'r', level: 2, branch: 'r1', group: 'g'),
      _node('z', parent: 'r', level: 2, branch: 'r2'),
    ]);
    // Fechada (pela escolha): cadeado à direita do nome e filete apagado (ainda sólido).
    expect(_key('skill-node-lock-y'), findsOneWidget);
    expect(tester.getRect(_key('skill-node-lock-y')).left, greaterThan(tester.getRect(find.text('Nó y')).right));
    final stripe = _stripeColor(tester.widget<Container>(_card('y')))!;
    expect(stripe.a, lessThan(1));
    expect(stripe.withValues(alpha: 1), const Color(_fire));
    expect(_key('skill-node-available-y'), findsNothing);
    // Disponível: "+ Disponível" à direita e borda tracejada.
    expect(find.text('+ Disponível'), findsOneWidget);
    expect(tester.getRect(_key('skill-node-available-z')).left, greaterThan(tester.getRect(find.text('Nó z')).right));
    expect(_key('skill-node-dashed-z'), findsOneWidget);
    expect(_key('skill-node-lock-z'), findsNothing);
    // Desbloqueada: nada à direita.
    expect(_key('skill-node-lock-x'), findsNothing);
    expect(_key('skill-node-available-x'), findsNothing);
    // Tocar no "+ Disponível" desbloqueia.
    await tester.tap(_key('skill-node-available-z'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_key('skill-node-available-z'), findsNothing);
    await _finish(tester);
  });

  testWidgets('nome da fechada legível: contraste ≥ 4.5:1 com o fundo do cartão', (tester) async {
    await _pump(tester, exclusive: true, [
      _node('r', level: 1, unlocked: true),
      _node('x', parent: 'r', level: 2, group: 'g', unlocked: true),
      _node('y', parent: 'r', level: 2, group: 'g'),
    ]);
    final material = tester.widget<Material>(find.ancestor(of: _card('y'), matching: find.byType(Material)).first);
    final name = tester.widget<Text>(find.text('Nó y'));
    double lum(Color c) => c.computeLuminance();
    final a = lum(name.style!.color!), b = lum(material.color!);
    final ratio = (a > b ? a + .05 : b + .05) / (a > b ? b + .05 : a + .05);
    expect(ratio, greaterThanOrEqualTo(4.5));
    await _finish(tester);
  });

  testWidgets('tier inteiro bloqueado pelo nível: cabeçalho apagado e cartões borrados com "Libera no nível N"', (tester) async {
    await _pump(tester, level: 1, [
      {..._node('a', level: 1, classTree: true, unlocked: true), 'startUnlocked': true},
      _node('b', parent: 'a', level: 2, group: 'tier2', classTree: true),
      _node('c', parent: 'a', level: 2, group: 'tier2', classTree: true),
    ]);
    expect(_key('skill-node-blur-b'), findsOneWidget);
    expect(_key('skill-node-blur-c'), findsOneWidget);
    expect(find.text('Libera no nível 2'), findsNWidgets(2));
    expect(find.bySemanticsLabel('Tier II, ainda não liberado'), findsOneWidget);
    expect(find.bySemanticsLabel('Tier I'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('1400 px: tiers em colunas lado a lado; 390 px: vertical', (tester) async {
    await _pump(tester, _twoBranches(), size: const Size(1400, 900));
    final t1 = tester.getRect(_key('skill-tree-tier-1'));
    final t2 = tester.getRect(_key('skill-tree-tier-2'));
    final t3 = tester.getRect(_key('skill-tree-tier-3'));
    expect(t1.top, t2.top);
    expect(t2.top, t3.top);
    expect(t1.right, lessThan(t2.left));
    expect(t2.right, lessThan(t3.left));
    // Os cartões ficam em lista dentro da coluna do tier.
    for (final (id, tier) in [('f1', t1), ('g1', t1), ('f2', t2), ('g2', t2), ('f3', t3)]) {
      final r = _rect(tester, id);
      expect(r.left, closeTo(tier.left, 1), reason: id);
      expect(r.right, closeTo(tier.right, 1), reason: id);
    }
    expect(_rect(tester, 'f1').top, lessThan(_rect(tester, 'g1').top));
    await _finish(tester);

    await _pump(tester, _twoBranches(), size: const Size(390, 844));
    expect(tester.getRect(_key('skill-tree-tier-1')).top, lessThan(tester.getRect(_key('skill-tree-tier-2')).top));
    expect(tester.getRect(_key('skill-tree-tier-1')).left, tester.getRect(_key('skill-tree-tier-2')).left);
    await _finish(tester);
  });

  test('colunas só com 1100 px ou mais e coluna ≥ 220; senão, vertical', () {
    final four = [for (var i = 1; i <= 4; i++) _node('n$i', level: i)];
    expect(skillTreeUsesLateral(four, 1400), isTrue);
    expect(skillTreeUsesLateral(four, 1099), isFalse);
    // 6 tiers em 1200 px: (1168 - 5 * 24) / 6 < 220.
    final six = [for (var i = 1; i <= 6; i++) _node('n$i', level: i)];
    expect(skillTreeUsesLateral(six, 1200), isFalse);
    expect(skillTreeUsesLateral(six, 1600), isTrue);
    expect(skillTreeUsesLateral([_node('a', level: 1)], 1400), isFalse);
    expect(skillTreeLateralMinColumn, 220);
  });

  testWidgets('modo compacto: mesma organização por tier, cartão de uma linha (ícone + nome)', (tester) async {
    await _pump(tester, _twoBranches(), compact: true);
    expect(_key('skill-tree-tier-1'), findsOneWidget);
    expect(_key('skill-tree-tier-2'), findsOneWidget);
    expect(_key('skill-node-desc-f1'), findsNothing);
    expect(_key('skill-node-branch-f1'), findsNothing);
    expect(tester.widget<Text>(find.text('Nó f1')).maxLines, 1);
    final icon = tester.getRect(_key('skill-node-icon-f1'));
    final name = tester.getRect(find.text('Nó f1'));
    expect((icon.center.dy - name.center.dy).abs(), lessThan(2));
    expect(_rect(tester, 'f1').height, lessThan(_rect(tester, 'f1').width / 4));
    expect(_rect(tester, 'f1').top, lessThan(_rect(tester, 'g1').top));
    await _finish(tester);
  });

  for (final (size, scale) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(390, 844), 1.0),
    (const Size(390, 844), 2.0),
    (const Size(1920, 1080), 1.0),
    (const Size(1920, 1080), 2.0),
  ]) {
    testWidgets('${size.width.toInt()}x${size.height.toInt()} texto $scale: cartões sem estouro (normal e compacto)', (tester) async {
      final overflows = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        // Só os cartões e os cabeçalhos dos tiers (o cabeçalho da tela avulsa
        // em 320x568 com texto 2.0 já estoura na main).
        if (details.toString().contains('overflowed')) {
          if (details.toString().contains('skill_tree_node_card.dart')) overflows.add(details.toString());
        } else {
          previous?.call(details);
        }
      };
      addTearDown(() => FlutterError.onError = previous);
      final tree = [
        ..._twoBranches(),
        {..._node('l', level: 3, branch: 'r2', description: 'Uma descrição bem comprida que não cabe numa linha só do cartão'), 'name': 'Golpe Devastador do Abismo Profundo'},
      ];
      for (final compact in [false, true]) {
        await _pump(tester, tree, size: size, textScale: scale, compact: compact);
        if (overflows.isNotEmpty) {
          FlutterError.onError = previous;
          fail(overflows.first);
        }
        await _finish(tester);
      }
      FlutterError.onError = previous;
    });
  }
}
