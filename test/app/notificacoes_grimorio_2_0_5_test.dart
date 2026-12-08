// 2.0.5 — notificações do Grimório: três tipos (aviso, erro, sucesso), no
// topo, abaixo da barra; somem em 2/3/5 s; toque ou arraste fecham; uma nova
// substitui a anterior na hora.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/widgets/grimorio_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

late BuildContext _context;

Future<void> _pump(WidgetTester tester, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'auto_sync': false});
  final state = AppState();
  await state.load();
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(
      theme: buildAppTheme('abyss', false),
      home: Scaffold(
        appBar: AppBar(title: const Text('Tela')),
        body: Builder(builder: (context) {
          _context = context;
          return const SizedBox.expand();
        }),
      ),
    ),
  ));
}

Finder get _notice => find.byKey(const ValueKey('grimorio-notice'));

Future<void> _finish(WidgetTester tester) async {
  GrimorioNotices.dismiss();
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('três tipos: cor da borda, ícone, título e linha secundária', (tester) async {
    await _pump(tester);
    for (final (kind, icon) in [
      (GrimorioNoticeKind.warning, Icons.info_outline),
      (GrimorioNoticeKind.error, Icons.error_outline),
      (GrimorioNoticeKind.success, Icons.check_circle_outline),
    ]) {
      showGrimorioNotice(_context, 'Título ${kind.name}', detail: 'Detalhe ${kind.name}', kind: kind);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final card = find.byKey(ValueKey('grimorio-notice-${kind.name}'));
      expect(card, findsOneWidget);
      expect(find.descendant(of: card, matching: find.byIcon(icon)), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('Título ${kind.name}')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('Detalhe ${kind.name}')), findsOneWidget);
      final title = tester.widget<Text>(find.descendant(of: card, matching: find.text('Título ${kind.name}')));
      expect(title.style?.fontWeight, FontWeight.w500);
    }
    // Uma por vez.
    expect(find.byType(GrimorioNoticeCard), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('no topo, logo abaixo da barra, centralizada e com no máximo 560 de largura', (tester) async {
    await _pump(tester, size: const Size(1200, 800));
    showGrimorioNotice(_context, 'Aviso');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final rect = tester.getRect(find.byType(GrimorioNoticeCard));
    final bar = tester.getRect(find.byType(AppBar));
    expect(rect.top, greaterThanOrEqualTo(bar.bottom));
    expect(rect.top, lessThan(bar.bottom + 20));
    expect(rect.width, lessThanOrEqualTo(grimorioNoticeMaxWidth));
    expect(rect.center.dx, closeTo(600, 1));
    await _finish(tester);
  });

  for (final (kind, seconds) in [(GrimorioNoticeKind.success, 2), (GrimorioNoticeKind.warning, 3), (GrimorioNoticeKind.error, 5)]) {
    testWidgets('${kind.name} some em $seconds s', (tester) async {
      await _pump(tester);
      showGrimorioNotice(_context, 'Mensagem', kind: kind);
      await tester.pump();
      await tester.pump(Duration(milliseconds: seconds * 1000 - 100));
      expect(_notice, findsOneWidget, reason: 'ainda visível antes de $seconds s');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_notice, findsNothing);
      expect(GrimorioNotices.isShowing, isFalse);
      await _finish(tester);
    });
  }

  test('durações: 2/3/5 s; com ação, fica até tocar ou fechar', () {
    expect(grimorioNoticeDuration(GrimorioNoticeKind.success), const Duration(seconds: 2));
    expect(grimorioNoticeDuration(GrimorioNoticeKind.warning), const Duration(seconds: 3));
    expect(grimorioNoticeDuration(GrimorioNoticeKind.error), const Duration(seconds: 5));
    expect(grimorioNoticeDuration(GrimorioNoticeKind.error, hasAction: true), isNull);
  });

  testWidgets('tocar fecha', (tester) async {
    await _pump(tester);
    showGrimorioNotice(_context, 'Mensagem', kind: GrimorioNoticeKind.error);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(_notice);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_notice, findsNothing);
    await _finish(tester);
  });

  for (final (label, offset) in [('para o lado', Offset(200, 0)), ('para cima', Offset(0, -80))]) {
    testWidgets('arrastar $label fecha', (tester) async {
      await _pump(tester);
      showGrimorioNotice(_context, 'Mensagem', kind: GrimorioNoticeKind.error);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.drag(_notice, offset);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_notice, findsNothing);
      await _finish(tester);
    });
  }

  testWidgets('uma nova substitui a anterior na hora (sem fila)', (tester) async {
    await _pump(tester);
    showGrimorioNotice(_context, 'Primeira', kind: GrimorioNoticeKind.error);
    await tester.pump();
    showGrimorioNotice(_context, 'Segunda', kind: GrimorioNoticeKind.success);
    await tester.pump();
    expect(find.text('Primeira'), findsNothing);
    expect(find.text('Segunda'), findsOneWidget);
    expect(find.byType(GrimorioNoticeCard), findsOneWidget);
    // O tempo da primeira (5 s) não vale mais: a segunda some em 2 s.
    await tester.pump(const Duration(milliseconds: 2100));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_notice, findsNothing);
    await _finish(tester);
  });

  testWidgets('com ação: botão da ação e "x" para fechar; não some sozinha', (tester) async {
    await _pump(tester);
    var tapped = 0;
    showGrimorioNotice(_context, 'Nova versão disponível', actionLabel: 'Atualizar', onAction: () => tapped++);
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(_notice, findsOneWidget);
    await tester.tap(find.text('Atualizar'));
    await tester.pump();
    expect(tapped, 1);
    showGrimorioNotice(_context, 'Nova versão disponível', actionLabel: 'Atualizar', onAction: () => tapped++);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_notice, findsNothing);
    await _finish(tester);
  });

  testWidgets('acessibilidade: região viva (liveRegion)', (tester) async {
    await _pump(tester);
    showGrimorioNotice(_context, 'Mensagem');
    await tester.pump();
    final semantics = tester.widgetList<Semantics>(find.ancestor(of: find.text('Mensagem'), matching: find.byType(Semantics)));
    expect(semantics.any((s) => s.properties.liveRegion == true), isTrue);
    await _finish(tester);
  });

  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    testWidgets('${size.width.toInt()}x${size.height.toInt()}: texto longo e ação sem estouro', (tester) async {
      final overflows = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.toString().contains('overflowed')) {
          overflows.add(details.toString());
        } else {
          previous?.call(details);
        }
      };
      addTearDown(() => FlutterError.onError = previous);
      await _pump(tester, size: size);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pump();
      showGrimorioNotice(_context, 'Uma mensagem bem comprida que precisa quebrar em várias linhas', detail: 'E um detalhe também comprido para a tela estreita.', kind: GrimorioNoticeKind.error, actionLabel: 'Atualizar', onAction: () {});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      FlutterError.onError = previous;
      expect(overflows, isEmpty);
      final rect = tester.getRect(find.byType(GrimorioNoticeCard));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(size.width));
      await _finish(tester);
    });
  }
}
