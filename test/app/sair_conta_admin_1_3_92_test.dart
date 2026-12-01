// 1.3.92 — sair da conta zera o "é admin" salvo (só exibição).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/screens/settings/account_screen.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _session = <String, Object>{
  'cloud_access_token': 'token-de-teste',
  'cloud_refresh_token': '',
  'cloud_user_id': 'u1',
  'cloud_email': 'pessoa@exemplo.test',
  'cloud_is_anonymous': false,
};

void main() {
  Future<AppState> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'auto_sync': false, 'last_known_app_admin': true, ..._session});
    final state = AppState();
    await state.load();
    expect(state.lastKnownAppAdmin, isTrue);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: const AccountScreen()),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return state;
  }

  testWidgets('"Sair" zera o last_known_app_admin (e a sessão sai)', (tester) async {
    final state = await pump(tester);
    final button = find.text('Sair da conta');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Sair'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(state.lastKnownAppAdmin, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('last_known_app_admin'), isFalse);
    expect(prefs.getString('cloud_access_token'), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('"Cancelar" não mexe no valor salvo', (tester) async {
    final state = await pump(tester);
    final button = find.text('Sair da conta');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancelar'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(state.lastKnownAppAdmin, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
