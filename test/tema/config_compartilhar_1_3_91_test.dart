// 1.3.91 — Configurações: o cartão "Compartilhar com um amigo" já no primeiro
// quadro, sem piscar; o último "é admin" salvo decide o primeiro quadro.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/screens/settings/settings_screen.dart';
import 'package:rpg_sheet_app/screens/settings/share_with_friend.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _json = {'content-type': 'application/json; charset=utf-8'};

const _session = <String, Object>{
  'cloud_access_token': 'token-de-teste',
  'cloud_refresh_token': '',
  'cloud_user_id': 'u1',
  'cloud_email': 'pessoa@exemplo.test',
  'cloud_is_anonymous': false,
};

void main() {
  /// Monta a tela com a resposta do "é admin" segurada até [release].
  Future<(AppState, Completer<void>)> pump(WidgetTester tester, {required bool lastKnown, required bool admin, bool withSession = true}) async {
    tester.view.physicalSize = const Size(600, 5000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'auto_sync': false, 'last_known_app_admin': lastKnown, if (withSession) ..._session});
    final state = AppState();
    await state.load();
    final release = Completer<void>();
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/rest/v1/rpc/is_rpg_app_admin')) {
        await release.future;
        return http.Response(jsonEncode(admin), 200, headers: _json);
      }
      return http.Response(jsonEncode({'message': 'inesperado'}), 500, headers: _json);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SettingsScreen()),
      ));
    }, () => client);
    return (state, release);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('o cartão existe no primeiro quadro (antes de qualquer Future terminar)', (tester) async {
    final (_, release) = await pump(tester, lastKnown: false, admin: false);
    // Só o pumpWidget: nenhuma resposta chegou ainda.
    expect(find.byType(ShareWithFriendCard), findsOneWidget);
    expect(find.widgetWithText(AbyssTabTitle, 'Compartilhar'), findsOneWidget);
    expect(find.text('Gerenciar convites'), findsNothing);
    release.complete();
    await settle(tester);
    await finish(tester);
  });

  testWidgets('com "last_known_app_admin" true, a Administração aparece no primeiro quadro', (tester) async {
    final (_, release) = await pump(tester, lastKnown: true, admin: true);
    expect(find.widgetWithText(AbyssTabTitle, 'Administração'), findsOneWidget);
    expect(find.text('Gerenciar convites'), findsOneWidget);
    expect(find.byType(ShareWithFriendCard), findsOneWidget);
    release.complete();
    await settle(tester);
    expect(find.text('Gerenciar convites'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('o cartão não é removido nem reinserido durante o carregamento (mesmo Element)', (tester) async {
    final (state, release) = await pump(tester, lastKnown: false, admin: true);
    final before = tester.element(find.byType(ShareWithFriendCard));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.element(find.byType(ShareWithFriendCard)), same(before));
    release.complete();
    await settle(tester);
    // A verificação real disse admin: a seção mudou, o cartão é o mesmo.
    expect(find.text('Gerenciar convites'), findsOneWidget);
    expect(tester.element(find.byType(ShareWithFriendCard)), same(before));
    expect(state.lastKnownAppAdmin, isTrue);
    await finish(tester);
  });

  testWidgets('o valor salvo é atualizado depois da verificação (admin perdido some)', (tester) async {
    final (state, release) = await pump(tester, lastKnown: true, admin: false);
    expect(find.text('Gerenciar convites'), findsOneWidget, reason: 'primeiro quadro com o valor salvo');
    release.complete();
    await settle(tester);
    expect(find.text('Gerenciar convites'), findsNothing);
    expect(find.widgetWithText(AbyssTabTitle, 'Compartilhar'), findsOneWidget);
    expect(state.lastKnownAppAdmin, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('last_known_app_admin'), isFalse);
    await finish(tester);
  });

  testWidgets('sem sessão = não admin (valor salvo vira false)', (tester) async {
    final (state, _) = await pump(tester, lastKnown: true, admin: true, withSession: false);
    await settle(tester);
    expect(find.text('Gerenciar convites'), findsNothing);
    expect(find.byType(ShareWithFriendCard), findsOneWidget);
    expect(state.lastKnownAppAdmin, isFalse);
    await finish(tester);
  });
}
