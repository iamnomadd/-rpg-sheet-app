// 2.17.1+239 — cards da árvore com altura 60 (compacto 43) e ícone 31
// (compacto 24); o AccessGate chama StartupSplash.gateReady() num finally,
// mesmo se as duas leituras da sessão falharem.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/app/app.dart';
import 'package:rpg_sheet_app/app/startup_splash.dart';
import 'package:rpg_sheet_app/screens/auth/access_gate.dart';
import 'package:rpg_sheet_app/screens/character/skill_tree_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('cards da árvore: altura 60 (compacto 43); ícone 31 (compacto 24); o resto igual', () {
    expect(skillTreeCardHeight, 60);
    expect(skillTreeCompactCardHeight, 43);
    final layout = File('lib/screens/character/skill_tree_layout.dart').readAsStringSync();
    expect(layout, contains('const _skillNodeIcon = 31.0;'));
    expect(layout, contains('const _skillNodeCompactIcon = 24.0;'));
    expect(layout, contains('const _skillNodePadX = 14.0;'));
    expect(layout, contains('const _skillNodeCompactPadX = 11.0;'));
    expect(layout, contains('const _skillNodeChipFontSize = 12.0;'));
    expect(File('lib/screens/character/skill_tree_node_card.dart').readAsStringSync(),
        contains('const TextStyle(fontWeight: FontWeight.w500, fontSize: 15, height: 1.2)'));
  });

  testWidgets('as duas leituras da sessão falham: a tela de acesso aparece e gateReady é chamado', (tester) async {
    StartupSplash.reset();
    addTearDown(StartupSplash.reset);
    var hides = 0;
    StartupSplash.hide = () => hides++;
    // Valor de outro tipo na chave do token: prefs.getString lança nas duas
    // chamadas de CloudService.loadSession() (no try e no catch).
    SharedPreferences.setMockInitialValues({'cloud_access_token': 123});
    StartupSplash.dataLoaded();
    // O erro da segunda leitura continua saindo do _check (fluxo igual); a
    // zona guardada o recolhe para o teste conferir.
    final errors = <Object>[];
    await runZonedGuarded(
      () => tester.pumpWidget(MaterialApp(theme: buildAppTheme('abyss', false), home: const AccessGate(child: Text('app')))),
      (error, _) => errors.add(error),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(errors, [isA<TypeError>()]);
    expect(find.byKey(const ValueKey('access-gate-loading')), findsNothing);
    expect(find.text('Entre para acessar suas fichas.'), findsOneWidget);
    expect(find.text('app'), findsNothing);
    expect(hides, 1);
    await tester.pumpWidget(const SizedBox());
  });

  test('o fim da checagem fica no finally', () {
    final source = File('lib/screens/auth/access_gate.dart').readAsStringSync();
    final check = source.substring(source.indexOf('Future<void> _check() async{'), source.indexOf('Future<void> _signIn() async{'));
    final fin = check.indexOf('}finally{');
    expect(fin, greaterThan(0));
    expect(check.indexOf('if(mounted)setState(()=>_loading=false);'), greaterThan(fin));
    expect(check.indexOf('StartupSplash.gateReady();'), greaterThan(fin));
  });

  test('versão 2.17.1+239 nos 4 arquivos', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: 2.17.1+239'));
    expect(File('lib/core/app_version.dart').readAsStringSync(), allOf(contains("appVersion = '2.17.1'"), contains('appBuildNumber = 239')));
    expect(File('web/version.json').readAsStringSync(), allOf(contains('"version": "2.17.1"'), contains('"build": 239'), contains('"fullVersion": "2.17.1+239"')));
    expect(File('web/rpg_service_worker.js').readAsStringSync(), contains("const VERSION='2.17.1+239';"));
  });
}
