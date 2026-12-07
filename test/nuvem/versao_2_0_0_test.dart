// 2.0.0 — versão estável: os 4 arquivos com a mesma versão e a comparação de
// versões (aviso de atualização / version.json) entende 2.0.0 como maior que
// 1.3.110.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/core/app_version.dart';
import 'package:rpg_sheet_app/services/app_update_service.dart';

void main() {
  // 2.0.1: em vez de um valor fixo, a versão do pubspec.yaml (X.Y.Z+N) tem
  // de ser exatamente a mesma nos outros 3 arquivos.
  test('mesma versão e build nos 4 arquivos', () {
    final match = RegExp(r'^version: (\d+\.\d+\.\d+)\+(\d+)$', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(match, isNotNull, reason: 'pubspec.yaml no formato X.Y.Z+N');
    final version = match!.group(1)!;
    final build = int.parse(match.group(2)!);
    final full = '$version+$build';
    expect(appVersion, version);
    expect(appBuildNumber, build);
    expect(appVersionWithBuild, full);
    final json = jsonDecode(File('web/version.json').readAsStringSync()) as Map<String, dynamic>;
    expect(json['version'], version);
    expect(json['build'], build);
    expect(json['fullVersion'], full);
    expect(File('web/rpg_service_worker.js').readAsStringSync(), contains("const VERSION='$full';"));
  });

  test('2.0.0 é maior que 1.3.110 (e que qualquer 1.x)', () {
    expect(isNewerVersion('2.0.0+211', '1.3.110+210'), isTrue);
    expect(isNewerVersion('1.3.110+210', '2.0.0+211'), isFalse);
    expect(isNewerVersion('2.0.0+211', '1.99.999+999'), isTrue);
    expect(isNewerVersion('2.0.1+212', '2.0.0+211'), isTrue);
    expect(isNewerVersion('2.0.0+211', '2.0.0+211'), isFalse);
  });
}
