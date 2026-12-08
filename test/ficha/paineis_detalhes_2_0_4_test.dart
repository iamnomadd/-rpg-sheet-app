// 2.0.4 — novo visual dos painéis de detalhes (só a apresentação muda):
// item/habilidade/magia com medalhão, Cinzel, card de status e bloco da
// descrição; nó da árvore com trilha dos níveis e "Agora"/"Próximo nível".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

late AppState _state;

Character _character({List<Map<String, dynamic>> tree = const []}) => Character(
      id: 'p1',
      name: 'Ana',
      systemId: 'sys',
      resourceValues: {'PM': 10},
      resourceMaxValues: {'PM': 10},
      abilities: ['Bola de Fogo', 'Fúria'],
      abilityDescriptions: {'Bola de Fogo': 'Explode em área.\nQueima tudo.'},
      abilityDetails: {
        'Bola de Fogo': {'category': 'Magia', 'damage': '8d6', 'cost': 3, 'resource': 'PM', 'durationType': 'turns', 'turns': '2'},
        'Fúria': {'category': 'Habilidade', 'durationType': 'instant'},
      },
      inventory: ['Espada longa'],
      inventoryDetails: {'Espada longa': {'category': 'Arma', 'damage': '1d8'}},
      skillTree: tree,
    );

Future<void> _pump(WidgetTester tester, Widget home, {Size size = const Size(390, 844), String theme = 'abyss', Character? character}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'theme_id': theme});
  _state = AppState();
  await _state.load();
  _state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', attributes: ['Força'], resources: ['PM'], treeRanks: true));
  _state.characters.add(character ?? _character());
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

/// Abre o painel de [name] por um botão (o painel precisa de um contexto).
Widget _opener(String name, {required bool ability}) => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showItemDetails(context, context.read<AppState>().characters.single, name, ability: ability),
            child: const Text('abrir'),
          ),
        ),
      ),
    );

Future<void> _openItem(WidgetTester tester, String name, {required bool ability, Size size = const Size(390, 844), String theme = 'abyss'}) async {
  await _pump(tester, _opener(name, ability: ability), size: size, theme: theme);
  await tester.tap(find.text('abrir'));
  await _settle(tester);
}

Finder _row(String kind) => find.byKey(ValueKey('item-details-row-$kind'));

String _rowText(WidgetTester tester, String kind) =>
    tester.widgetList<Text>(find.descendant(of: _row(kind), matching: find.byType(Text))).map((t) => t.data).join(' | ');

final _rankedTree = [
  {'id': 'a', 'name': 'Golpe Firme', 'parentId': '', 'level': 1, 'rank': 1, 'unlocked': true, 'rankTexts': ['Dano 1d6', 'Dano 2d6', 'Dano 3d6'], 'description': 'Um golpe.'},
  {'id': 'b', 'name': 'Golpe Lendário', 'parentId': '', 'level': 1, 'rank': 3, 'unlocked': true, 'rankTexts': ['Dano 1d6', 'Dano 2d6', 'Dano 3d6']},
];

void main() {
  group('painel de item / habilidade / magia', () {
    testWidgets('magia com dano, custo e duração: as 3 linhas (ícone + rótulo, valor), medalhão, Cinzel e etiqueta', (tester) async {
      await _openItem(tester, 'Bola de Fogo', ability: true);
      expect(_rowText(tester, 'damage'), 'Dano | 8d6');
      expect(_rowText(tester, 'cost'), 'Custo | 3 PM');
      expect(_rowText(tester, 'duration'), 'Duração | 2 turnos');
      expect(find.byKey(const ValueKey('detail-medallion')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('item-details-name'))).style?.fontFamily, 'Cinzel');
      expect(tester.widget<Text>(find.byKey(const ValueKey('item-details-category'))).data, 'Magia');
      expect(tester.widget<Text>(find.byKey(const ValueKey('item-details-description'))).data, 'Explode em área.\nQueima tudo.');
      expect(find.widgetWithText(OutlinedButton, 'Fechar'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('sem custo: sem a linha de custo; instantânea na linha de duração', (tester) async {
      await _openItem(tester, 'Fúria', ability: true);
      expect(_row('cost'), findsNothing);
      expect(_row('damage'), findsNothing);
      expect(_rowText(tester, 'duration'), 'Duração | Instantânea');
      await _finish(tester);
    });

    testWidgets('item (arma) sem custo: só a linha de dano', (tester) async {
      await _openItem(tester, 'Espada longa', ability: false);
      expect(_rowText(tester, 'damage'), 'Dano | 1d8');
      expect(_row('cost'), findsNothing);
      expect(tester.widget<Text>(find.byKey(const ValueKey('item-details-description'))).data, 'Sem descrição.');
      await _finish(tester);
    });
  });

  group('painel do nó da árvore', () {
    Future<void> openNode(WidgetTester tester, String name, {bool ranks = true, Size size = const Size(390, 844), List<Map<String, dynamic>>? tree}) async {
      await _pump(tester, const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), size: size, character: _character(tree: tree ?? _rankedTree));
      if (!ranks) _state.systems.first.treeRanks = false;
      await tester.tap(find.text(name).first);
      await _settle(tester);
    }

    testWidgets('com níveis: trilha (atual marcado) e "Agora" + "Próximo nível" lado a lado', (tester) async {
      await openNode(tester, 'Golpe Firme');
      expect(find.byKey(const ValueKey('node-rank-track')), findsOneWidget);
      expect(find.byKey(const ValueKey('node-rank-step-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('node-rank-step-3')), findsOneWidget);
      expect(find.text('Agora: Dano 1d6'), findsOneWidget);
      expect(find.text('Próximo nível: Dano 2d6'), findsOneWidget);
      final now = tester.getRect(find.byKey(const ValueKey('node-now')));
      final next = tester.getRect(find.byKey(const ValueKey('node-next')));
      expect(now.top, next.top, reason: 'lado a lado');
      expect(now.right, lessThan(next.left));
      expect(find.text('Talento • próximo: Façanha'), findsOneWidget, reason: 'resumo de hoje continua');
      expect(find.widgetWithText(FilledButton, 'Aprimorar para Façanha'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('no nível máximo: só "Agora"', (tester) async {
      await openNode(tester, 'Golpe Lendário');
      expect(find.byKey(const ValueKey('node-rank-track')), findsOneWidget);
      expect(find.text('Agora: Dano 3d6'), findsOneWidget);
      expect(find.byKey(const ValueKey('node-next')), findsNothing);
      expect(find.textContaining('Próximo nível'), findsNothing);
      await _finish(tester);
    });

    testWidgets('sem níveis: sem trilha nem blocos', (tester) async {
      await openNode(tester, 'Golpe Firme', ranks: false);
      expect(find.byKey(const ValueKey('node-rank-track')), findsNothing);
      expect(find.byKey(const ValueKey('node-now')), findsNothing);
      expect(find.byKey(const ValueKey('node-next')), findsNothing);
      // 2.0.6: a descrição também aparece no cartão; aqui, só no painel.
      expect(find.descendant(of: find.byKey(const ValueKey('node-details')), matching: find.text('Um golpe.')), findsOneWidget);
      await _finish(tester);
    });
  });

  group('sem estouro', () {
    for (final size in const [Size(320, 568), Size(390, 844)]) {
      for (final theme in const ['abyss', 'classic']) {
        testWidgets('${size.width.toInt()}x${size.height.toInt()} ($theme): painel de magia e do nó', (tester) async {
          await _openItem(tester, 'Bola de Fogo', ability: true, size: size, theme: theme);
          expect(tester.takeException(), isNull);
          await _finish(tester);

          await _pump(tester, const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), size: size, theme: theme, character: _character(tree: [
            {..._rankedTree.first, 'name': 'Golpe Firme com um nome bem comprido para quebrar', 'rankTexts': ['Dano 1d6 e mais um texto longo que precisa quebrar', 'Dano 2d6 e outro texto longo', 'Dano 3d6']},
          ]));
          await tester.tap(find.textContaining('Golpe Firme').first);
          await _settle(tester);
          expect(find.byKey(const ValueKey('node-now')), findsOneWidget);
          expect(tester.takeException(), isNull);
          await _finish(tester);
        });
      }
    }
  });
}
