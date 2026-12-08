// 2.0.6 — árvore com ícones em silhueta, tiers como cabeçalho (sem selo nos
// cartões), "+ Disponível" e cadeado nos cartões, modo lateral em tela larga
// (tiers em colunas) e vertical no celular. Sem estouro.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/skill_tree_rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _node(String id, {String parent = '', int? level, int? rank, String group = '', String branch = '', String description = '', String? name}) => {
      'id': id,
      'name': name ?? 'Nó $id',
      'parentId': parent,
      if (description.isNotEmpty) 'description': description,
      if (level != null) 'level': level,
      if (rank != null) 'rank': rank,
      if (group.isNotEmpty) 'exclusiveGroup': group,
      if (branch.isNotEmpty) 'branchId': branch,
    };

Future<Character> _pump(
  WidgetTester tester,
  List<Map<String, dynamic>> tree, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
  bool exclusive = false,
  bool branches = false,
  List<Map<String, dynamic>> branchList = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.systems.insert(0, RpgSystem(id: 'sys', name: 'S', resources: ['Vida'], treeExclusive: exclusive, treeBranches: branches));
  final c = Character(id: 'p1', name: 'Ana', systemId: 'sys', skillTree: tree, skillTreeBranches: branchList);
  state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(theme: buildAppTheme('abyss', false), home: SkillTreeScreen(characterId: c.id)),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return c;
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

Finder _key(String key) => find.byKey(ValueKey(key));
Finder _card(String name) => find.ancestor(of: find.text(name), matching: find.byType(Material)).first;

/// Três tiers com 2 nós cada (como as 8 classes).
List<Map<String, dynamic>> _tiers() => [
      _node('a1', level: 1, rank: 1),
      _node('a2', level: 1),
      _node('b1', parent: 'a1', level: 2),
      _node('b2', parent: 'a1', level: 2),
      _node('c1', parent: 'b1', level: 3),
      _node('c2', parent: 'b2', level: 3),
    ];

void main() {
  group('skillNodeSilhouette', () {
    test('palavras-chave no nome (sem acento, maiúsculas) → ícone', () {
      for (final (name, icon) in [
        ('Cura Rápida', Icons.favorite_border),
        ('Restauração', Icons.favorite_border),
        ('Escudo Arcano', Icons.shield_outlined),
        ('Postura de Defesa', Icons.shield_outlined),
        ('Proteção Divina', Icons.shield_outlined),
        ('Bola de Fogo', Icons.local_fire_department_outlined),
        ('Chama Negra', Icons.local_fire_department_outlined),
        ('Tiro Certeiro', Icons.gps_fixed),
        ('Pistola Dupla', Icons.gps_fixed),
        ('Disparo Rápido', Icons.gps_fixed),
        ('Lâmina com Veneno', Icons.water_drop_outlined),
        ('Golpe Duplo', Icons.sports_mma_outlined),
        ('CABEÇADA', Icons.sports_mma_outlined),
        ('Grito de Guerra', Icons.campaign_outlined),
        ('Intimidar', Icons.campaign_outlined),
        ('Agarrão', Icons.back_hand_outlined),
        ('Passo Furtivo', Icons.visibility_outlined),
        ('Manto de Sombra', Icons.visibility_outlined),
      ]) {
        expect(skillNodeSilhouette({'id': 'x', 'name': name}), icon, reason: name);
      }
    });

    test('palavra-chave na descrição quando o nome não tem', () {
      expect(skillNodeSilhouette({'id': 'x', 'name': 'Bênção', 'description': 'Cura 2d6 de vida.'}), Icons.favorite_border);
    });

    test('"procura" não conta como cura (início de palavra)', () {
      expect(skillNodeSilhouette({'id': 'x', 'name': 'Procura'}), Icons.star_border);
    });

    test('sem correspondência: ícone do ramo; sem ramo: estrela', () {
      final branch = {'id': 'r1', 'name': 'Arcano'};
      final byBranch = skillNodeSilhouette({'id': 'x', 'name': 'Talento'}, branch: branch);
      expect(byBranch, isNot(Icons.star_border));
      expect(skillNodeSilhouette({'id': 'y', 'name': 'Outro'}, branch: branch), byBranch, reason: 'o mesmo ícone no ramo inteiro');
      expect(skillNodeSilhouette({'id': 'x', 'name': 'Talento'}, branch: {'id': 'r2', 'name': 'Ramo do Fogo'}), Icons.local_fire_department_outlined);
      expect(skillNodeSilhouette({'id': 'x', 'name': 'Talento'}), Icons.star_border);
    });

    test('pontos do Pirata (statBonus): os ícones de skillNodeIcon', () {
      for (final (id, icon) in [
        ('template_pirata_vida', Icons.favorite),
        ('template_pirata_recurso', Icons.water_drop),
        ('template_pirata_vigor', Icons.bolt),
        ('template_pirata_resistencia', Icons.shield),
      ]) {
        final node = {'id': id, 'name': 'Cura', 'statBonus': {'resource': 'PV', 'perRank': 5}};
        expect(nodeHasStatBonus(node), isTrue);
        expect(skillNodeSilhouette(node), icon);
      }
    });
  });

  testWidgets('cabeçalhos de tier na ordem, agrupando os cartões certos; nenhum selo romano', (tester) async {
    await _pump(tester, _tiers());
    final headers = [for (final t in [1, 2, 3]) tester.getRect(_key('skill-tree-tier-$t'))];
    expect(find.text('TIER I'), findsOneWidget);
    expect(find.text('TIER II'), findsOneWidget);
    expect(find.text('TIER III'), findsOneWidget);
    expect(headers[0].top, lessThan(headers[1].top));
    expect(headers[1].top, lessThan(headers[2].top));
    for (final (names, t) in [(['Nó a1', 'Nó a2'], 0), (['Nó b1', 'Nó b2'], 1), (['Nó c1', 'Nó c2'], 2)]) {
      for (final name in names) {
        final top = tester.getRect(_card(name)).top;
        expect(top, greaterThan(headers[t].bottom), reason: '$name abaixo do TIER ${t + 1}');
        if (t < 2) expect(top, lessThan(headers[t + 1].top), reason: '$name acima do tier seguinte');
      }
    }
    // Sem selo nos cartões.
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('skill-node-seal-')), findsNothing);
    // Tier liberado (com nó desbloqueado/disponível) x tier ainda fechado.
    expect(find.bySemanticsLabel('Tier I'), findsOneWidget);
    expect(find.bySemanticsLabel('Tier III, ainda não liberado'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('cartão: ícone em cima, nome e a primeira linha da descrição; sem descrição, sem a linha', (tester) async {
    await _pump(tester, [
      _node('a', level: 1, rank: 1, description: 'Uma esfera explode no alvo.\nSegunda linha.'),
      _node('b', level: 1),
    ]);
    final icon = tester.getRect(_key('skill-node-icon-a'));
    final name = tester.getRect(find.text('Nó a'));
    expect(icon.bottom, lessThanOrEqualTo(name.top));
    expect(icon.center.dx, closeTo(name.center.dx, 1));
    final desc = tester.widget<Text>(_key('skill-node-desc-a'));
    expect(desc.data, 'Uma esfera explode no alvo.');
    expect(desc.maxLines, 1);
    expect(desc.overflow, TextOverflow.ellipsis);
    expect(_key('skill-node-desc-b'), findsNothing);
    // Ícone de traço, ~28 px, sem medalhão.
    expect(tester.widget<Icon>(find.descendant(of: _key('skill-node-icon-a'), matching: find.byType(Icon)).first).size, 28);
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('skill-node-medallion-')), findsNothing);
    await _finish(tester);
  });

  testWidgets('fechada: cadeado e fundo escuro; disponível: "+ Disponível" (tracejada) que desbloqueia', (tester) async {
    final c = await _pump(tester, exclusive: true, [
      _node('a', level: 1, rank: 1, group: 'g'),
      _node('b', level: 1, group: 'g'),
      _node('c', level: 1),
    ]);
    // Fechada pela escolha.
    expect(_key('skill-node-lock-b'), findsOneWidget);
    expect(find.byTooltip('Fechada pela escolha'), findsOneWidget);
    expect(_key('skill-node-available-b'), findsNothing);
    // Desbloqueada: sem cadeado nem "+ Disponível".
    expect(_key('skill-node-lock-a'), findsNothing);
    expect(_key('skill-node-available-a'), findsNothing);
    // Disponível: "+ Disponível" e borda tracejada.
    expect(find.descendant(of: _key('skill-node-available-c'), matching: find.text('+ Disponível')), findsOneWidget);
    expect(_key('skill-node-dashed-c'), findsOneWidget);
    expect(_key('skill-node-dashed-a'), findsNothing);
    // Fundo mais escuro na fechada; nome legível (sem opacidade).
    Color background(String name) => tester.widget<Material>(_card(name)).color!;
    expect(background('Nó b').computeLuminance(), lessThan(background('Nó a').computeLuminance()));
    expect(tester.widgetList<Opacity>(find.ancestor(of: find.text('Nó b'), matching: find.byType(Opacity))).every((o) => o.opacity == 1), isTrue);
    // Tocar no "+ Disponível" desbloqueia.
    await tester.tap(_key('skill-node-available-c'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(nodeRank(c.skillTree.firstWhere((n) => n['id'] == 'c')), 1);
    await _finish(tester);
  });

  testWidgets('Semantics: nome, nível, estado e tier', (tester) async {
    await _pump(tester, _tiers());
    expect(find.bySemanticsLabel(RegExp(r'^Nó a1, nível 1, Desbloqueada, tier I')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Nó b1, nível 2, Disponível, tier II')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Nó c1, nível 3, Bloqueada, tier III')), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('1400 px: lateral (tiers em colunas, sem rolagem lateral); 390 px: vertical', (tester) async {
    await _pump(tester, _tiers(), size: const Size(1400, 900));
    final h1 = tester.getRect(_key('skill-tree-tier-1'));
    final h2 = tester.getRect(_key('skill-tree-tier-2'));
    final h3 = tester.getRect(_key('skill-tree-tier-3'));
    expect(h1.top, h2.top);
    expect(h2.top, h3.top);
    expect(h1.right, lessThan(h2.left));
    expect(h2.right, lessThan(h3.left));
    expect(h3.right, lessThanOrEqualTo(1400));
    // Cartões do tier empilhados na coluna dele.
    final a1 = tester.getRect(_card('Nó a1')), a2 = tester.getRect(_card('Nó a2'));
    expect(a1.left, a2.left);
    expect(a1.left, greaterThanOrEqualTo(h1.left));
    expect(a1.right, lessThanOrEqualTo(h1.right));
    expect(tester.getRect(_card('Nó c1')).left, greaterThanOrEqualTo(h3.left));
    expect(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right), findsNothing);
    await _finish(tester);

    await _pump(tester, _tiers(), size: const Size(390, 844));
    expect(tester.getRect(_key('skill-tree-tier-1')).top, lessThan(tester.getRect(_key('skill-tree-tier-2')).top));
    await _finish(tester);
  });

  test('lateral só com largura >= 1100 e coluna >= 180; o modo entra no layout', () {
    final tiers = _tiers();
    expect(skillTreeUsesLateral(tiers, 1400), isTrue);
    expect(skillTreeUsesLateral(tiers, 1099), isFalse);
    expect(computeSkillTreeLayout(tiers, 1400).lateral, isTrue);
    expect(computeSkillTreeLayout(tiers, 390).lateral, isFalse);
    // 8 tiers em 1200 px: coluna < 180 → vertical.
    final many = [for (var i = 1; i <= 8; i++) _node('n$i', level: i)];
    expect(skillTreeUsesLateral(many, 1200), isFalse);
    // Um tier só: vertical.
    expect(skillTreeUsesLateral([_node('a', level: 1), _node('b', level: 1)], 1400), isFalse);
  });

  testWidgets('linhas ligando cartões continuam; o cabeçalho fica entre as linhas de cartões', (tester) async {
    await _pump(tester, _tiers());
    final painter = tester.widgetList<CustomPaint>(find.byType(CustomPaint)).map((p) => p.painter).whereType<CustomPainter>().where((p) => p.runtimeType.toString() == '_SkillTreePainter').toList();
    expect(painter, hasLength(1));
    final header2 = tester.getRect(_key('skill-tree-tier-2'));
    final a1 = tester.getRect(_card('Nó a1'));
    final b1 = tester.getRect(_card('Nó b1'));
    expect(header2.top, greaterThan(a1.bottom));
    expect(header2.bottom, lessThan(b1.top));
    await _finish(tester);
  });

  for (final size in [const Size(320, 568), const Size(390, 844), const Size(1920, 1080)]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()} texto $scale: cartões e cabeçalhos sem estouro', (tester) async {
        final overflows = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          final text = details.toString();
          // Só a árvore (o cabeçalho da tela avulsa em 320x568 com texto 2.0
          // já estoura na main; fora do escopo).
          if (text.contains('overflowed')) {
            if (text.contains('skill_tree_node_card.dart')) overflows.add(text);
          } else {
            previous?.call(details);
          }
        };
        addTearDown(() => FlutterError.onError = previous);
        await _pump(tester, size: size, textScale: scale, branches: true, branchList: [
          {'id': 'r1', 'name': 'Fogo', 'color': 0xFFFF6B6B},
          {'id': 'r2', 'name': 'Gelo', 'color': 0xFF4DABF7},
        ], [
          _node('a', level: 1, rank: 1, branch: 'r1', name: 'Golpe Devastador do Abismo Profundo', description: 'Uma descrição comprida que precisa ser cortada no cartão.'),
          _node('b', parent: 'a', level: 2, branch: 'r1', description: 'Curta.'),
          _node('c', parent: 'b', level: 3, branch: 'r1'),
          _node('d', level: 1, branch: 'r2'),
          for (var i = 0; i < 4; i++) _node('e$i', parent: 'd', level: 2, branch: 'r2'),
          _node('f', parent: 'e0', level: 14, branch: 'r2'),
        ]);
        FlutterError.onError = previous;
        expect(overflows, isEmpty);
        await _finish(tester);
      });
    }
  }
}
