// 2.10.0+230 — listas suspensas no padrão do app, app abrindo sem internet
// (CanvasKit empacotado e um só service worker), Estrutura do sistema e
// Construtor de sistemas centralizados, Codex do Inventário e das
// Habilidades e o "+" da árvore sem círculo.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:rpg_sheet_app/screens/systems/system_editor_screen.dart';
import 'package:rpg_sheet_app/screens/systems/systems_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/widgets/abyss_dropdown.dart';
import 'package:rpg_sheet_app/widgets/tarot_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Roboto e Material Icons do SDK (larguras reais).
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

const _themes = ['vampire', 'cyberpunk', 'parchment', 'arcane', 'medieval', 'infernal', 'classic', 'abyss', 'ocean', 'forest', 'ice'];

late AppState _state;

Future<void> _pump(WidgetTester tester, Widget home, {Size size = const Size(390, 844), String theme = 'abyss', bool oled = false, void Function(AppState)? setup}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false, 'reduce_animations': true, 'theme_id': theme});
  _state = AppState();
  await _state.load();
  setup?.call(_state);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: _state,
    child: MaterialApp(theme: buildAppTheme(theme, false, oled: oled), home: home),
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

Future<void> _openTab(WidgetTester tester, String name) async {
  await tester.ensureVisible(find.text(name).first);
  await tester.pump();
  await tester.tap(find.text(name).hitTestable().first);
  await _settle(tester);
}

RpgSystem _system({List<String> resources = const ['Vida', 'Mana'], bool tree = false}) => RpgSystem(
      id: 'sys',
      name: 'Sistema de Teste',
      attributes: const ['Força', 'Destreza'],
      resources: resources,
      treeBranches: tree,
    );

Character _character({List<String> resources = const ['Vida', 'Mana']}) => Character(
      id: 'p1',
      name: 'Aaron',
      systemId: 'sys',
      attributes: {'Força': 2, 'Destreza': 3},
      resourceValues: {for (final r in resources) r: 10},
      resourceMaxValues: {for (final r in resources) r: 10},
    );

/// Linha "Custo | Recurso" e, embaixo, "Duração" (como em "Editar habilidade").
class _Form extends StatefulWidget {
  final bool atBottom;
  const _Form({this.atBottom = false});
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  String resource = 'Mana';
  String duration = 'instant';
  @override
  Widget build(BuildContext context) {
    final fields = Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        const Expanded(child: TextField(key: ValueKey('cost'), decoration: InputDecoration(labelText: 'Custo'))),
        const SizedBox(width: 8),
        Expanded(
          child: AbyssDropdownField<String>(
            key: const ValueKey('resource'),
            initialValue: resource,
            decoration: const InputDecoration(labelText: 'Recurso'),
            items: [for (final r in const ['Vida', 'Mana', 'Fôlego']) DropdownMenuItem(value: r, child: Text(r))],
            onChanged: (v) => setState(() => resource = v ?? resource),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      AbyssDropdownField<String>(
        key: const ValueKey('duration'),
        value: duration,
        decoration: const InputDecoration(labelText: 'Duração'),
        items: const [
          DropdownMenuItem(value: 'instant', child: Text('Direto / instantâneo')),
          DropdownMenuItem(value: 'turns', child: Text('Por turnos')),
        ],
        onChanged: (v) => setState(() => duration = v ?? duration),
      ),
    ]);
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Align(alignment: widget.atBottom ? Alignment.bottomCenter : Alignment.topCenter, child: fields),
      ),
    );
  }
}

/// Toca no Codex da aba (a ficha pode deixar o botão sob o cabeçalho fixo
/// depois de rolar até a aba).
Future<void> _openCodex(WidgetTester tester) async {
  tester.widget<OutlinedButton>(find.byKey(const ValueKey('items-codex'))).onPressed!();
  await _settle(tester);
}

Rect _menuRect(WidgetTester tester) => tester.getRect(find.byKey(const ValueKey('abyss-dropdown-menu')));

InputDecorator _decorator(WidgetTester tester, String key) =>
    tester.widget<InputDecorator>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(InputDecorator)));

void main() {
  setUpAll(_loadRealFonts);

  group('1) listas suspensas no padrão do app', () {
    test('posição: logo abaixo e com a largura do campo; acima só sem espaço embaixo', () {
      const screen = Size(390, 844);
      final below = abyssDropdownMenuRect(field: const Rect.fromLTWH(20, 100, 200, 52), screen: screen, padding: EdgeInsets.zero, itemCount: 3);
      expect(below.below, isTrue);
      expect(below.rect, const Rect.fromLTWH(20, 156, 200, 3 * 44 + 2));
      final above = abyssDropdownMenuRect(field: const Rect.fromLTWH(20, 760, 200, 52), screen: screen, padding: EdgeInsets.zero, itemCount: 3);
      expect(above.below, isFalse);
      expect(above.rect.bottom, 756);
      expect(above.rect.width, 200);
    });

    for (final oled in [false, true]) {
      for (final theme in _themes) {
        testWidgets('$theme${oled ? ' (Fundo OLED)' : ''}: moldura, largura, abaixo sem cobrir o vizinho, marcada 16% + check, itens ≥ 44', (tester) async {
          await _pump(tester, const _Form(), theme: theme, oled: oled);
          final palette = AbyssPalette.of(tester.element(find.byKey(const ValueKey('resource'))));
          final field = tester.getRect(find.byKey(const ValueKey('resource')));
          final neighbor = tester.getRect(find.byKey(const ValueKey('cost')));
          expect(find.byKey(const ValueKey('abyss-dropdown-arrow-down')), findsNWidgets(2));

          await tester.tap(find.byKey(const ValueKey('resource')));
          await _settle(tester);

          // Moldura chanfrada fina na cor do tema e fundo overlay.
          final menu = tester.widget<Material>(find.byKey(const ValueKey('abyss-dropdown-menu')));
          expect(menu.color, palette.overlay);
          final shape = menu.shape as AbyssInputBorder;
          expect(shape.borderSide.color, palette.goldLine);
          expect(shape.borderSide.width, 1);

          // Mesma largura, logo abaixo; não cobre o campo vizinho da linha.
          final rect = _menuRect(tester);
          expect(rect.left, field.left);
          expect(rect.width, field.width);
          expect(rect.top, field.bottom + kAbyssDropdownGap);
          expect(rect.overlaps(neighbor), isFalse);

          // Opção marcada: 16% do destaque, texto cream, check goldLight.
          final selectedInk = tester.widget<Ink>(find.descendant(of: find.byKey(const ValueKey('abyss-dropdown-item-1')), matching: find.byType(Ink)));
          expect((selectedInk.decoration as BoxDecoration?)?.color, palette.gold.withValues(alpha: .16));
          final check = tester.widget<Icon>(find.byKey(const ValueKey('abyss-dropdown-check')));
          expect(check.icon, Icons.check);
          expect(check.color, palette.goldLight);
          expect(find.descendant(of: find.byKey(const ValueKey('abyss-dropdown-item-1')), matching: find.byKey(const ValueKey('abyss-dropdown-check'))), findsOneWidget);
          for (var i = 0; i < 3; i++) {
            final item = find.byKey(ValueKey('abyss-dropdown-item-$i'));
            expect(tester.getSize(item).height, greaterThanOrEqualTo(44));
            final text = find.descendant(of: item, matching: find.byType(Text));
            expect(DefaultTextStyle.of(tester.element(text)).style.color, palette.cream);
          }
          final other = tester.widget<Ink>(find.descendant(of: find.byKey(const ValueKey('abyss-dropdown-item-0')), matching: find.byType(Ink)));
          expect((other.decoration as BoxDecoration?)?.color, Colors.transparent);

          // Campo aberto: borda de 2 px e seta para cima.
          final open = _decorator(tester, 'resource');
          expect(open.isFocused, isTrue);
          expect(open.decoration.focusedBorder?.borderSide.width, 2);
          expect(find.byKey(const ValueKey('abyss-dropdown-arrow-up')), findsOneWidget);

          // Escolher fecha o menu e troca o valor.
          await tester.tap(find.byKey(const ValueKey('abyss-dropdown-item-2')));
          await _settle(tester);
          expect(find.byKey(const ValueKey('abyss-dropdown-menu')), findsNothing);
          expect(find.descendant(of: find.byKey(const ValueKey('resource')), matching: find.text('Fôlego')), findsOneWidget);
          expect(_decorator(tester, 'resource').isFocused, isFalse);
          expect(find.byKey(const ValueKey('abyss-dropdown-arrow-up')), findsNothing);
          await _finish(tester);
        });
      }
    }

    testWidgets('"Duração" abre embaixo dela, sem cobrir Custo e Recurso', (tester) async {
      await _pump(tester, const _Form());
      final cost = tester.getRect(find.byKey(const ValueKey('cost')));
      final resource = tester.getRect(find.byKey(const ValueKey('resource')));
      final duration = tester.getRect(find.byKey(const ValueKey('duration')));
      await tester.tap(find.byKey(const ValueKey('duration')));
      await _settle(tester);
      final rect = _menuRect(tester);
      expect(rect.top, duration.bottom + kAbyssDropdownGap);
      expect(rect.width, duration.width);
      expect(rect.overlaps(cost), isFalse);
      expect(rect.overlaps(resource), isFalse);
      await tester.tap(find.text('Por turnos').last);
      await _settle(tester);
      expect(find.descendant(of: find.byKey(const ValueKey('duration')), matching: find.text('Por turnos')), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('sem espaço embaixo: abre acima do campo', (tester) async {
      await _pump(tester, const _Form(atBottom: true));
      final duration = tester.getRect(find.byKey(const ValueKey('duration')));
      await tester.tap(find.byKey(const ValueKey('duration')));
      await _settle(tester);
      final rect = _menuRect(tester);
      expect(rect.bottom, duration.top - kAbyssDropdownGap);
      expect(rect.width, duration.width);
      await _finish(tester);
    });

    testWidgets('fora do menu fecha sem mudar o valor', (tester) async {
      await _pump(tester, const _Form());
      await tester.tap(find.byKey(const ValueKey('resource')));
      await _settle(tester);
      await tester.tapAt(const Offset(380, 800));
      await _settle(tester);
      expect(find.byKey(const ValueKey('abyss-dropdown-menu')), findsNothing);
      expect(find.descendant(of: find.byKey(const ValueKey('resource')), matching: find.text('Mana')), findsOneWidget);
      await _finish(tester);
    });

    test('todas as listas do app usam o AbyssDropdownField', () {
      final offenders = <String>[];
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart') && !f.path.endsWith('abyss_dropdown.dart'))) {
        final code = file.readAsLinesSync().where((l) => !l.trimLeft().startsWith('//')).join('\n');
        if (RegExp(r'DropdownButtonFormField\s*<|DropdownButton\s*<|DropdownMenu\s*<|DropdownButtonFormField\(|DropdownButton\(|DropdownMenu\(').hasMatch(code)) offenders.add(file.path);
      }
      expect(offenders, isEmpty);
    });

    testWidgets('"Editar habilidade" na ficha: Recurso abre embaixo, sem cobrir o Custo', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), setup: (s) {
        s.systems.insert(0, _system());
        s.characters.add(_character()..abilities.add('Golpe')..abilityDetails['Golpe'] = {'category': 'Habilidade', 'cost': 1, 'resource': 'Mana'});
      });
      await _openTab(tester, 'Habilidades');
      await tester.tap(find.text('Golpe').first);
      await _settle(tester);
      final costField = find.ancestor(of: find.text('Custo'), matching: find.byType(TextField));
      final cost = tester.getRect(costField);
      final resourceField = find.ancestor(of: find.text('Recurso'), matching: find.byType(AbyssDropdownField<String>));
      final resource = tester.getRect(resourceField);
      await tester.tap(resourceField);
      await _settle(tester);
      final rect = _menuRect(tester);
      expect(rect.left, resource.left);
      expect(rect.width, resource.width);
      expect(rect.top, resource.bottom + kAbyssDropdownGap);
      expect(rect.overlaps(cost), isFalse);
      await tester.tap(find.text('Vida').last);
      await _settle(tester);
      expect(find.descendant(of: resourceField, matching: find.text('Vida')), findsOneWidget);
      await _finish(tester);
    });
  });

  group('2) app abrindo sem internet', () {
    test('workflow: build web com --no-web-resources-cdn, dart-defines como estavam', () {
      final yml = File('.github/workflows/main.yml').readAsStringSync();
      expect(yml, contains('flutter build web --release --no-web-resources-cdn --wasm \\\n            --dart-define=SUPABASE_URL=\${{ secrets.SUPABASE_URL }} \\\n            --dart-define=SUPABASE_ANON_KEY=\${{ secrets.SUPABASE_ANON_KEY }}'));
    });

    test('index.html: inicia o Flutter sem o service worker dele (só o rpg_service_worker.js)', () {
      final html = File('web/index.html').readAsStringSync();
      expect(html, isNot(contains('src="flutter_bootstrap.js"')));
      expect(html, contains('{{flutter_js}}'));
      expect(html, contains('{{flutter_build_config}}'));
      // 2.18.0: a chamada leva o skwasm em uma thread (forceSingleThreadedSkwasm)
      // e passa pelo rpg_fluidez.js; continua sem serviceWorkerSettings.
      expect(RegExp(r'_flutter\.loader\.load\(\{config: \{forceSingleThreadedSkwasm: true\}\}\);').hasMatch(html), isTrue);
      expect(RegExp(r'serviceWorkerSettings\s*:').hasMatch(html), isFalse);
      expect(html, contains("navigator.serviceWorker.register('/rpg_service_worker.js'"));
    });

    test('service worker: guarda main.dart.js e os arquivos do renderizador (mesma origem), cache por versão', () {
      final sw = File('web/rpg_service_worker.js').readAsStringSync();
      final fetch = sw.substring(sw.indexOf("addEventListener('fetch'"));
      // Só três pedidos ficam de fora: não GET, outra origem e version.json.
      final skips = RegExp(r'if\(([^)]*\)?)\)return;').allMatches(fetch.substring(0, fetch.indexOf('respondWith'))).map((m) => m.group(1)).toList();
      expect(skips, ["event.request.method!=='GET'", 'url.origin!==self.location.origin', "url.pathname.endsWith('/version.json')"]);
      expect(fetch, isNot(contains('main.dart')));
      expect(fetch, isNot(contains('canvaskit')));
      // Estáticos: cache primeiro; o que vem da rede entra no cache.
      expect(fetch, contains('caches.match(event.request)'));
      expect(fetch, contains('caches.open(CACHE).then(c=>c.put(event.request,copy))'));
      // Atualização: versão nova apaga os caches antigos.
      expect(sw, contains("const CACHE='rpg-sheet-'+VERSION;"));
      expect(sw, contains("keys.filter(k=>k.startsWith('rpg-sheet-')&&k!==CACHE).map(k=>caches.delete(k))"));
      expect(sw, contains('self.clients.claim()'));
    });

    test('CLAUDE.md registra a flag no Deploy', () {
      final md = File('CLAUDE.md').readAsStringSync();
      final deploy = md.substring(md.indexOf('### Deploy'), md.indexOf('## Contexto do projeto'));
      expect(deploy, contains('--no-web-resources-cdn'));
    });
  });

  group('3) Estrutura do sistema centralizada', () {
    testWidgets('2 colunas iguais centralizadas; o 5º chip no centro; a frase centralizada', (tester) async {
      await _pump(tester, SystemEditorScreen(system: _system()));
      final grid = tester.getRect(find.byKey(const ValueKey('count-chip-grid')));
      final card = tester.getRect(find.ancestor(of: find.byKey(const ValueKey('count-chip-grid')), matching: find.byType(Card)).first);
      expect(grid.center.dx, closeTo(card.center.dx, .5));
      final column = (grid.width - 8) / 2;
      Rect chip(String label) => tester.getRect(find.ancestor(of: find.byKey(ValueKey('count-chip-$label')), matching: find.byType(Chip)));
      final left = [chip('Atributos'), chip('Recursos')];
      final right = [chip('Perícias'), chip('Seções')];
      for (final r in left) {
        expect(r.center.dx, closeTo(grid.left + column / 2, .5));
      }
      for (final r in right) {
        expect(r.center.dx, closeTo(grid.right - column / 2, .5));
      }
      expect(chip('Atributos').center.dy, closeTo(chip('Perícias').center.dy, .5));
      expect(chip('Recursos').center.dy, closeTo(chip('Seções').center.dy, .5));
      final last = chip('Dados');
      expect(last.center.dx, closeTo(grid.center.dx, .5));
      expect(last.top, greaterThan(chip('Seções').bottom));
      final total = tester.getRect(find.byKey(const ValueKey('structure-total')));
      expect(total.center.dx, closeTo(card.center.dx, .5));
      expect(total.top, greaterThan(last.bottom));
      await _finish(tester);
    });
  });

  group('4) Construtor de sistemas', () {
    testWidgets('"Modelos" e "Importar .rpg" centralizados no card, 12 px entre eles', (tester) async {
      await _pump(tester, const SystemsScreen());
      Rect button(String label) => tester.getRect(find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)).first);
      final models = button('Modelos');
      final import = button('Importar .rpg');
      final area = tester.getRect(find.byKey(const ValueKey('systems-builder-actions')));
      expect(import.left - models.right, closeTo(12, .5));
      expect((models.left + import.right) / 2, closeTo(area.center.dx, .5));
      expect(models.center.dy, closeTo(import.center.dy, .5));
      await _finish(tester);
    });
  });

  group('5) Codex do Inventário e das Habilidades', () {
    test('custo e recurso montado com os recursos da ficha (2, 1 e 0)', () {
      expect(abilityCodexCostLine(['Vida', 'Mana', 'Fôlego']), 'Custo e recurso: quanto gasta e de onde sai, como 1 Mana ou 2 Fôlego.');
      expect(abilityCodexCostLine(['Vida', 'Mana']), 'Custo e recurso: quanto gasta e de onde sai, como 1 Mana ou 2 Vida.');
      expect(abilityCodexCostLine(['Mana']), 'Custo e recurso: quanto gasta e de onde sai, como 1 Mana.');
      expect(abilityCodexCostLine([]), 'Custo e recurso: quanto gasta e de qual recurso.');
      expect(inventoryCodexUseLine(['PV', 'PM']), 'Usar gasta 1 unidade e aplica o efeito, como recuperar PV.');
      expect(inventoryCodexUseLine(['Vida']), 'Usar gasta 1 unidade e aplica o efeito, como recuperar Vida.');
      expect(inventoryCodexUseLine(['Mana']), 'Usar gasta 1 unidade e aplica o efeito, como recuperar PV.');
    });

    for (final (tab, ability) in [('Inventário', false), ('Habilidades', true)]) {
      testWidgets('$tab: Codex à direita do título; "+" ao lado da busca (ícone simples); busca menor', (tester) async {
        await _pump(tester, const CharacterScreen(characterId: 'p1'), setup: (s) {
          s.systems.insert(0, _system());
          s.characters.add(_character());
        });
        await _openTab(tester, tab);
        final codex = find.byKey(const ValueKey('items-codex'));
        final button = tester.widget<ButtonStyleButton>(find.descendant(of: codex, matching: find.byWidgetPredicate((w) => w is ButtonStyleButton), matchRoot: true));
        expect(button, isA<OutlinedButton>());
        expect(find.descendant(of: codex, matching: find.text('Codex')), findsOneWidget);
        final icon = tester.widget<Icon>(find.descendant(of: codex, matching: find.byType(Icon)));
        expect((icon.icon, icon.size), (Icons.menu_book_outlined, 18));
        final title = tester.getRect(find.text(tab).last);
        expect(tester.getRect(codex).left, greaterThan(title.right));

        final add = find.byKey(const ValueKey('items-add'));
        final addButton = tester.widget<IconButton>(find.descendant(of: add, matching: find.byType(IconButton), matchRoot: true));
        expect((addButton.icon as Icon).icon, Icons.add);
        expect(addButton.tooltip, 'Adicionar');
        expect(find.byTooltip('Adicionar'), findsOneWidget, reason: 'o + saiu do topo');
        final search = tester.getRect(find.descendant(of: find.byKey(const ValueKey('items-search-row')), matching: find.byType(TextField)));
        final addRect = tester.getRect(add);
        expect(addRect.left, greaterThanOrEqualTo(search.right));
        expect(addRect.center.dy, closeTo(search.center.dy, 1));
        expect(find.text(ability ? 'Buscar habilidades' : 'Buscar itens'), findsOneWidget);

        await tester.tap(add);
        await _settle(tester);
        expect(find.byType(AlertDialog), findsOneWidget, reason: 'o + abre o editor como antes');
        await _finish(tester);
      });
    }

    testWidgets('Codex do Inventário: selo mochila, título, caixas, exemplo e "Fechar"', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), setup: (s) {
        s.systems.insert(0, _system(resources: const ['Vida', 'Mana']));
        s.characters.add(_character());
      });
      await _openTab(tester, 'Inventário');
      await _openCodex(tester);
      await _settle(tester);
      expect(find.byKey(const ValueKey('inventory-codex-dialog')), findsOneWidget);
      expect(find.byKey(const ValueKey('tarot-seal-backpack')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('inventory-codex-dialog')), matching: find.text('Codex')), findsOneWidget); // 2.13.0: título só "Codex"
      expect(find.text(inventoryCodexOpening), findsOneWidget);
      for (final title in ['COMO ADICIONAR', 'ARMAS E MUNIÇÃO', 'CONSUMÍVEIS E ATALHOS']) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      for (final text in [...inventoryCodexAdd, ...inventoryCodexWeapons, ...inventoryCodexShortcutsTail]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Usar gasta 1 unidade e aplica o efeito, como recuperar Vida.'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('inventory-codex-example')), matching: find.text(inventoryCodexExample)), findsOneWidget);
      expect(find.byKey(const ValueKey('tarot-close')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('tarot-close')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('tarot-close')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('inventory-codex-dialog')), findsNothing);
      await _finish(tester);
    });

    for (final (resources, line) in [
      (const ['Vida', 'Mana', 'Fôlego'], 'Custo e recurso: quanto gasta e de onde sai, como 1 Mana ou 2 Fôlego.'),
      (const ['Mana'], 'Custo e recurso: quanto gasta e de onde sai, como 1 Mana.'),
      (const <String>[], 'Custo e recurso: quanto gasta e de qual recurso.'),
    ]) {
      testWidgets('Codex das Habilidades com ${resources.length} recurso(s) não-vida/vida: selo raio, linha do custo', (tester) async {
        await _pump(tester, const CharacterScreen(characterId: 'p1'), setup: (s) {
          s.systems.insert(0, _system(resources: resources));
          s.characters.add(_character(resources: resources));
        });
        await _openTab(tester, 'Habilidades');
        await _openCodex(tester);
        await _settle(tester);
        expect(find.byKey(const ValueKey('abilities-codex-dialog')), findsOneWidget);
        expect(find.byKey(const ValueKey('tarot-seal-bolt')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('abilities-codex-dialog')), matching: find.text('Codex')), findsOneWidget); // 2.13.0: título só "Codex"
        expect(find.text(abilitiesCodexOpening), findsOneWidget);
        expect(find.text('COMO ADICIONAR'), findsOneWidget);
        expect(find.text('NA HORA DE USAR'), findsOneWidget);
        expect(find.text(abilitiesCodexAddFirst), findsOneWidget);
        expect(find.text(line), findsOneWidget);
        expect(find.text(abilitiesCodexDuration), findsOneWidget);
        for (final text in abilitiesCodexUse) {
          expect(find.text(text), findsOneWidget, reason: text);
        }
        // Sem árvore: nem a linha nem a nota da árvore.
        expect(find.text(abilitiesCodexTree), findsNothing);
        expect(find.byKey(const ValueKey('abilities-codex-note')), findsNothing);
        expect(find.byKey(const ValueKey('tarot-close')), findsOneWidget);
        await _finish(tester);
      });
    }

    testWidgets('Codex das Habilidades com árvore: linha "Da árvore" e a nota final', (tester) async {
      await _pump(tester, const CharacterScreen(characterId: 'p1'), setup: (s) {
        s.systems.insert(0, _system(tree: true));
        s.characters.add(_character());
      });
      await _openTab(tester, 'Habilidades');
      await _openCodex(tester);
      await _settle(tester);
      expect(find.text(abilitiesCodexTree), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('abilities-codex-note')), matching: find.text(abilitiesCodexTreeNote)), findsOneWidget);
      await _finish(tester);
    });
  });

  group('6) árvore: ícone de adicionar', () {
    testWidgets('"Nova habilidade" usa Icons.add (sem círculo); Ramos não muda', (tester) async {
      await _pump(tester, const Scaffold(body: SkillTreeScreen(characterId: 'p1', embedded: true)), setup: (s) {
        s.systems.insert(0, _system(tree: true));
        s.characters.add(_character());
      });
      final add = tester.widget<IconButton>(find.ancestor(of: find.byIcon(Icons.add), matching: find.byType(IconButton)).first);
      expect(add.tooltip, 'Nova habilidade');
      expect(find.byIcon(Icons.add_circle_outline), findsNothing);
      expect(find.byTooltip('Ramos'), findsOneWidget);
      expect(find.byIcon(Icons.call_split), findsOneWidget);
      expect(TarotSeal.bolt.kind, TarotSealKind.bolt);
      await _finish(tester);
    });
  });
}
