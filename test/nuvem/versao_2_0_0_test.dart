// 2.0.0 — versão estável: os 4 arquivos com 2.0.0+211 e a comparação de
// versões (aviso de atualização / version.json) entende 2.0.0 como maior que
// 1.3.110.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/core/app_version.dart';
import 'package:rpg_sheet_app/services/app_update_service.dart';

void main() {
  test('2.0.0+211 nos 4 arquivos', () {
    expect(appVersionWithBuild, '2.0.0+211');
    expect(File('pubspec.yaml').readAsStringSync(), contains('\nversion: 2.0.0+211\n'));
    final json = jsonDecode(File('web/version.json').readAsStringSync()) as Map<String, dynamic>;
    expect(json['version'], '2.0.0');
    expect(json['build'], 211);
    expect(json['fullVersion'], '2.0.0+211');
    expect(File('web/rpg_service_worker.js').readAsStringSync(), contains("const VERSION='2.0.0+211';"));
  });

  test('2.0.0 é maior que 1.3.110 (e que qualquer 1.x)', () {
    expect(isNewerVersion('2.0.0+211', '1.3.110+210'), isTrue);
    expect(isNewerVersion('1.3.110+210', '2.0.0+211'), isFalse);
    expect(isNewerVersion('2.0.0+211', '1.99.999+999'), isTrue);
    expect(isNewerVersion('2.0.1+212', '2.0.0+211'), isTrue);
    expect(isNewerVersion('2.0.0+211', '2.0.0+211'), isFalse);
  });
}
