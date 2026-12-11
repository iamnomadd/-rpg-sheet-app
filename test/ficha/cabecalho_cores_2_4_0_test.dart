// 2.4.0 — cabeçalho da ficha: bloco do nome tocável ("Editar dados", com um
// lápis pequeno), ações (compartilhar, solicitações de Mestre e, em tela
// larga, alternar a tela dividida) ao lado do nome, sem a barra do topo
// enquanto o cabeçalho está visível (seta de voltar nele) e barra compacta
// quando ele sai da tela. Cores novas de Clássico, Abissal, Infernal e
// Vampírico.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/theme.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abre a ficha empurrada sobre uma tela inicial (há para onde voltar).
Future<void> _pump(WidgetTester tester, Character c, {double width = 600, double height = 1000}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true});
  final state = AppState();
  await state.load();
  state.characters.add(c);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(
      theme: buildAppTheme('abyss', false),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CharacterScreen(characterId: c.id))),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('abrir'));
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

Finder get _header => find.ancestor(of: find.byKey(const ValueKey('sheet-header-name')), matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Header'));
Finder _inAppBar(Finder f) => find.descendant(of: find.byType(AppBar), matching: f);
Finder _inHeader(Finder f) => find.descendant(of: _header, matching: f);

Character _character({String name = 'Aaron'}) => Character(id: 'p1', name: name, systemId: 'generic', race: 'Elfo', className: 'Guerreiro', level: 3);

void main() {
  group('cabeçalho', () {
    testWidgets('tocar no bloco do nome abre "Dados do personagem" (Editar dados); lápis pequeno ao lado do nome', (tester) async {
      await _pump(tester, _character());
      final icon = tester.widget<Icon>(find.byKey(const ValueKey('sheet-header-edit-icon')));
      // 2.5.0: Icons.edit_outlined na cor do tema (gold), como todos os lápis.
      expect(icon.icon, Icons.edit_outlined);
      expect(icon.size, inInclusiveRange(14, 16));
      final context = tester.element(find.byKey(const ValueKey('sheet-header-edit-icon')));
      expect(icon.color, AbyssPalette.of(context).gold);
      // O lápis fica dentro da mesma área de toque.
      expect(find.descendant(of: find.byKey(const ValueKey('sheet-header-edit')), matching: find.byKey(const ValueKey('sheet-header-edit-icon'))), findsOneWidget);
      expect(find.byTooltip('Editar dados'), findsOneWidget);
      // Toque na linha do sistema (parte do bloco) abre o editor.
      await tester.tap(find.byKey(const ValueKey('sheet-header-system')));
      await _settle(tester);
      expect(find.text('Dados do personagem'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('o brasão continua abrindo "Nível"', (tester) async {
      await _pump(tester, _character());
      await tester.tap(find.byKey(const ValueKey('level-crest')));
      await _settle(tester);
      expect(find.text('Nível'), findsWidgets);
      expect(find.text('Dados do personagem'), findsNothing);
      await _finish(tester);
    });

    testWidgets('sem barra do topo com o cabeçalho visível; lápis, compartilhar e solicitações só no cabeçalho; seta de voltar nele', (tester) async {
      await _pump(tester, _character());
      expect(find.byType(AppBar), findsNothing);
      expect(_inAppBar(find.byIcon(Icons.edit_outlined)), findsNothing);
      expect(_inAppBar(find.byIcon(Icons.ios_share)), findsNothing);
      expect(_inAppBar(find.byIcon(Icons.how_to_reg_outlined)), findsNothing);
      expect(_inHeader(find.byKey(const ValueKey('sheet-header-share'))), findsOneWidget);
      expect(_inHeader(find.byIcon(Icons.ios_share)), findsOneWidget);
      expect(_inHeader(find.byKey(const ValueKey('sheet-header-master-requests'))), findsOneWidget);
      expect(_inHeader(find.byIcon(Icons.how_to_reg_outlined)), findsOneWidget);
      expect(_inHeader(find.byTooltip('Solicitações de Mestre')), findsOneWidget);
      expect(_inHeader(find.byKey(const ValueKey('sheet-header-back'))), findsOneWidget);
      // Ações à direita do nome, em coluna, na linha do nível.
      final name = tester.getRect(find.byKey(const ValueKey('sheet-header-name')));
      final share = tester.getRect(find.byKey(const ValueKey('sheet-header-share')));
      final requests = tester.getRect(find.byKey(const ValueKey('sheet-header-master-requests')));
      final crest = tester.getRect(find.byKey(const ValueKey('level-crest')));
      expect(share.left, greaterThan(name.right));
      expect(requests.top, greaterThanOrEqualTo(share.bottom - .5));
      expect((share.left - requests.left).abs(), lessThan(.5));
      expect(share.top, lessThan(crest.bottom));
      expect(requests.bottom, greaterThan(crest.top));
      // Em tela estreita não há o alternar da tela dividida.
      expect(find.byKey(const ValueKey('sheet-split-toggle')), findsNothing);
      // A seta volta para a tela anterior.
      await tester.tap(find.byKey(const ValueKey('sheet-header-back')));
      await _settle(tester);
      expect(find.text('abrir'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('o menu Compartilhar continua com as 4 opções', (tester) async {
      await _pump(tester, _character());
      await tester.tap(find.byKey(const ValueKey('sheet-header-share')));
      await _settle(tester);
      for (final title in ['Compartilhar com Mestre', 'Compartilhar ficha .rpg', 'Compartilhar resumo', 'Compartilhar como imagem']) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      await _finish(tester);
    });

    testWidgets('ao rolar o cabeçalho para fora, aparece a barra compacta com voltar e nome', (tester) async {
      await _pump(tester, _character(), height: 700);
      expect(find.byKey(const ValueKey('sheet-compact-bar')), findsNothing);
      final scroll = find.byType(NestedScrollView).first;
      await tester.drag(scroll, const Offset(0, -600));
      await _settle(tester);
      expect(find.byKey(const ValueKey('sheet-compact-bar')), findsOneWidget);
      expect(_inAppBar(find.byKey(const ValueKey('appbar-name'))), findsOneWidget);
      expect(_inAppBar(find.byType(BackButton)), findsOneWidget);
      expect(_inAppBar(find.byIcon(Icons.ios_share)), findsNothing);
      // Voltando ao topo, a barra some.
      await tester.drag(scroll, const Offset(0, 2000));
      await _settle(tester);
      expect(find.byKey(const ValueKey('sheet-compact-bar')), findsNothing);
      await _finish(tester);
    });

    testWidgets('tela larga: alternar a tela dividida no cabeçalho, não na barra', (tester) async {
      await _pump(tester, _character(), width: 1300, height: 900);
      final toggle = find.byKey(const ValueKey('sheet-split-toggle'));
      expect(toggle, findsOneWidget);
      expect(_inHeader(toggle), findsOneWidget);
      expect(_inAppBar(toggle), findsNothing);
      final before = find.byKey(const ValueKey('sheet-split')).evaluate().length;
      await tester.tap(toggle);
      await _settle(tester);
      expect(find.byKey(const ValueKey('sheet-split')).evaluate().length, isNot(before));
      await _finish(tester);
    });

    for (final width in [320.0, 360.0]) {
      testWidgets('largura $width: nada estoura; nome em até 2 linhas com reticências', (tester) async {
        await _pump(tester, _character(name: 'Aaron Valdemar de Montealto, o Último Guardião do Farol Esquecido'), width: width, height: 640);
        expect(tester.takeException(), isNull);
        final name = tester.widget<Text>(find.byKey(const ValueKey('sheet-header-name')));
        expect(name.maxLines, 2);
        expect(name.overflow, TextOverflow.ellipsis);
        final share = tester.getRect(find.byKey(const ValueKey('sheet-header-share')));
        expect(share.right, lessThanOrEqualTo(width));
        await _finish(tester);
      });
    }
  });

  group('cores dos temas', () {
    const expected = {
      'classic': (seed: 0xFF3DBE7A, gold: 0xFF3DBE7A),
      'abyss': (seed: 0xFF2A8FA8, gold: 0xFF2A8FA8),
      'infernal': (seed: 0xFFFF6A1A, gold: 0xFFFF6A1A),
      'vampire': (seed: 0xFFB70F00, gold: 0xFFE84941),
    };
    for (final entry in expected.entries) {
      test('${entry.key}: seed e gold novos', () {
        expect(themePreset(entry.key).seed, Color(entry.value.seed));
        expect(abyssPaletteFor(entry.key).gold, Color(entry.value.gold));
        expect(buildTheme(entry.key).colorScheme.primary, Color(entry.value.gold));
      });
    }

    test('Clássico: verde-esmeralda (fundos iguais)', () {
      final p = abyssPaletteFor('classic');
      expect(p.goldLight, const Color(0xFF8FE0B5));
      expect(p.goldDim, const Color(0xFF1E5A3D));
      expect(p.cream, const Color(0xFFE8F0EC));
      expect(p.creamMuted, const Color(0xFFA6B2AC));
      expect(p.smoke, const Color(0xFF2A6B4A));
      expect(p.card, const Color(0xFF17171D));
      expect(p.bar, const Color(0xFF09090C));
      expect(themePreset('classic').description, 'Verde-esmeralda discreto, preto e superfícies neutras.');
    });

    test('Abissal: azul-petróleo (fundos e cards iguais) e primaryContainer combinando', () {
      final p = AbyssPalette.abyss;
      expect(abyssPaletteFor('abyss'), same(p));
      expect(p.goldLight, const Color(0xFF7FC7D9));
      expect(p.goldDim, const Color(0xFF163F4A));
      expect(p.cream, const Color(0xFFE6EEF0));
      expect(p.creamMuted, const Color(0xFFA8B4B8));
      expect(p.smoke, const Color(0xFF1E5A6A));
      expect(p.card, AbyssColors.card);
      expect(p.backgroundTop, AbyssColors.backgroundTop);
      expect(buildTheme('abyss').colorScheme.primaryContainer, Color.alphaBlend(p.gold.withValues(alpha: .12), p.bar));
      expect(themePreset('abyss').description, 'Ardósia escura, molduras em azul-petróleo e fumaça abissal.');
    });

    test('Infernal: laranja-brasa e fundo menos saturado', () {
      final p = abyssPaletteFor('infernal');
      expect(p.goldLight, const Color(0xFFFFA266));
      expect(p.goldDim, const Color(0xFF5A260E));
      expect(p.backgroundTop, const Color(0xFF0B0807));
      expect(p.bar, const Color(0xFF090605));
      expect(p.card, const Color(0xFF1A120E));
      expect(p.raised, const Color(0xFF221811));
      expect(p.track, const Color(0xFF0C0807));
      expect(p.smoke, const Color(0xFF6A2E12));
      final preset = themePreset('infernal');
      expect(preset.background, const Color(0xFF0B0807));
      expect(preset.card, const Color(0xFF1A120E));
      expect(preset.description, 'Laranja-brasa como acento em uma base carbonizada.');
    });

    test('Vampírico: cards menos cinza, vermelho igual', () {
      final p = abyssPaletteFor('vampire');
      expect(p.goldLight, const Color(0xFFFF5C5C));
      expect(p.backgroundMiddle, const Color(0xFF050506));
      expect(p.backgroundBottom, const Color(0xFF08080A));
      expect(p.card, const Color(0xFF121214));
      expect(p.raised, const Color(0xFF19191C));
      expect(p.track, const Color(0xFF060607));
      expect(themePreset('vampire').card, const Color(0xFF121214));
    });

    test('os outros temas não mudam (seed e gold)', () {
      const others = {
        'parchment': (seed: 0xFFB08A4B, gold: 0xFFB08A4B),
        'medieval': (seed: 0xFFD9A441, gold: 0xFFD9A441),
        'arcane': (seed: 0xFF9C6CFF, gold: 0xFF9C6CFF),
        'forest': (seed: 0xFFB97945, gold: 0xFFB97945),
        'ocean': (seed: 0xFF9FB8D0, gold: 0xFF9FB8D0),
        'cyberpunk': (seed: 0xFF1755FF, gold: 0xFF4174FF),
        'ice': (seed: 0xFFD65DB1, gold: 0xFFD65DB1), // 2.13.0: Feérico
      };
      for (final entry in others.entries) {
        expect(themePreset(entry.key).seed, Color(entry.value.seed), reason: entry.key);
        expect(abyssPaletteFor(entry.key).gold, Color(entry.value.gold), reason: entry.key);
      }
    });
  });
}
