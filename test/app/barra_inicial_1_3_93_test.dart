// 1.3.93 — barra inferior da tela inicial: ao tocar numa aba distante, só o
// destino fica marcado durante a animação (sem "animação dupla").
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppState state;
  late PageController controller;
  late ValueNotifier<int> index;
  late List<int> marks;

  Widget page(String role) => Center(child: Text('Página $role'));

  Future<void> pumpShell(WidgetTester tester, {bool reduce = false}) async {
    SharedPreferences.setMockInitialValues({'reduce_animations': reduce});
    state = AppState();
    await state.load();
    await state.setMasterToolsEnabled(true);
    controller = PageController();
    index = ValueNotifier<int>(0);
    marks = <int>[];
    index.addListener(() => marks.add(index.value));
    addTearDown(() {
      controller.dispose();
      index.dispose();
    });
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        theme: buildAppTheme('abyss', false),
        home: MainTabsShell(controller: controller, index: index, pageBuilder: page),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('Fichas → Config.: só Config. marcada em todos os quadros da animação', (tester) async {
    await pumpShell(tester);
    await tester.tap(find.text('Config.'));
    final pages = <double>[];
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      pages.add(controller.page!);
      expect(index.value, 3, reason: 'quadro $i');
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(pages.any((p) => p > .5 && p < 2.5), isTrue, reason: 'passou pelas páginas do meio');
    expect(controller.page, 3);
    expect(marks, [3], reason: 'nenhuma aba do meio foi marcada');
    expect(find.text('Página settings'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('novo toque no meio da animação troca o destino; só o último sincroniza', (tester) async {
    await pumpShell(tester);
    await tester.tap(find.text('Config.'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.tap(find.text('Sistemas'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(index.value, 1, reason: 'quadro $i');
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.page, 1);
    expect(index.value, 1);
    expect(marks, [3, 1]);
    await finish(tester);
  });

  testWidgets('arrastar com o dedo atualiza a barra normalmente', (tester) async {
    await pumpShell(tester);
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(controller.page, closeTo(1, .01));
    expect(index.value, 1);
    await finish(tester);
  });

  testWidgets('arrastar no meio de um toque cancela o toque e a barra segue a página', (tester) async {
    await pumpShell(tester);
    await tester.tap(find.text('Config.'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final gesture = await tester.startGesture(tester.getCenter(find.byType(PageView)));
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.up();
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(index.value, controller.page!.round());
    await finish(tester);
  });

  testWidgets('"reduzir movimento": pula direto, sem passar pelas páginas do meio', (tester) async {
    await pumpShell(tester, reduce: true);
    await tester.tap(find.text('Config.'));
    await tester.pump();
    expect(controller.page, 3);
    expect(index.value, 3);
    expect(marks, [3]);
    await finish(tester);
  });
}
