// 1.3.90 — "Compartilhar com um amigo" junto da Administração (admin) ou numa
// seção "Compartilhar" antes de "Manutenção" (os outros e sem sessão).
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

Future<void> _pump(WidgetTester tester, {required bool withSession, bool admin = false, double width = 600, double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 5000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'auto_sync': false, if (withSession) ..._session});
  final client = MockClient((request) async {
    if (request.url.path.endsWith('/rest/v1/rpc/is_rpg_app_admin')) return http.Response(jsonEncode(admin), 200, headers: _json);
    return http.Response(jsonEncode({'message': 'inesperado'}), 500, headers: _json);
  });
  await http.runWithClient(() async {
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: AppState(),
      child: MaterialApp(theme: buildAppTheme('abyss', false), home: const SettingsScreen()),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }, () => client);
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

double _top(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dy;

void main() {
  testWidgets('admin: a Administração tem "Gerenciar convites" e depois "Compartilhar com um amigo"', (tester) async {
    await _pump(tester, withSession: true, admin: true);
    expect(find.widgetWithText(AbyssTabTitle, 'Administração'), findsOneWidget);
    expect(find.widgetWithText(AbyssTabTitle, 'Compartilhar'), findsNothing, reason: 'sem seção separada para o admin');
    final card = find.byType(ShareWithFriendCard);
    expect(card, findsOneWidget);
    final invites = find.widgetWithText(ListTile, 'Gerenciar convites');
    expect(_top(tester, find.text('Administração')), lessThan(_top(tester, invites)));
    expect(_top(tester, invites), lessThan(_top(tester, card)));
    expect(_top(tester, card), lessThan(_top(tester, find.text('Manutenção'))));
    // Mesmo cartão: arte, textos e ação.
    expect(find.descendant(of: card, matching: find.text('Envia o endereço do Grimório para alguém instalar.')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.byKey(const ValueKey('abyss-art-assets/icons/settings/cfg_share_friend.webp'))), findsOneWidget);
    await _finish(tester);
  });

  for (final (label, withSession) in [('não admin', true), ('sem sessão', false)]) {
    testWidgets('$label: "Compartilhar" com o cartão logo antes de "Manutenção"', (tester) async {
      await _pump(tester, withSession: withSession);
      expect(find.widgetWithText(AbyssTabTitle, 'Administração'), findsNothing);
      final title = find.widgetWithText(AbyssTabTitle, 'Compartilhar');
      expect(title, findsOneWidget);
      expect(tester.widget<AbyssTabTitle>(title).compact, isTrue);
      final card = find.byType(ShareWithFriendCard);
      expect(card, findsOneWidget);
      expect(_top(tester, find.text('Mestre')), lessThan(_top(tester, title)));
      expect(_top(tester, title), lessThan(_top(tester, card)));
      expect(_top(tester, card), lessThan(_top(tester, find.text('Manutenção'))));
      await _finish(tester);
    });
  }

  for (final (label, withSession, admin) in [('admin', true, true), ('não admin', true, false), ('sem sessão', false, false)]) {
    testWidgets('$label: nenhum compartilhar depois da versão e do "Apagar todos os dados locais"', (tester) async {
      await _pump(tester, withSession: withSession, admin: admin);
      final delete = find.text('Apagar todos os dados locais');
      expect(find.byType(ShareWithFriendCard), findsOneWidget);
      expect(_top(tester, find.byType(ShareWithFriendCard)), lessThan(_top(tester, delete)));
      expect(find.text('Compartilhar com um amigo'), findsOneWidget, reason: 'só o título do cartão');
      await _finish(tester);
    });
  }

  for (final (label, withSession, admin) in [('admin', true, true), ('não admin', true, false), ('sem sessão', false, false)]) {
    testWidgets('$label: sem estouro em 320 px com texto 2.0', (tester) async {
      final overflows = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        final text = details.toString();
        if (text.contains('overflowed')) {
          overflows.add(text);
        } else {
          previous?.call(details);
        }
      };
      addTearDown(() => FlutterError.onError = previous);
      await _pump(tester, withSession: withSession, admin: admin, width: 320, textScale: 2.0);
      expect(find.byType(ShareWithFriendCard), findsOneWidget);
      await _finish(tester);
      FlutterError.onError = previous;
      expect(overflows, isEmpty);
    });
  }
}
