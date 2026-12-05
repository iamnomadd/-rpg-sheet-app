// 1.3.103 — ícone do Grimório em todos os aparelhos: index.html e
// manifest.json com ?v=2 e todo ícone citado existe em web/.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _file(String src) => 'web/${src.split('?').first}';

void main() {
  test('index.html: links de ícone na ordem pedida, todos com ?v=2 e existentes', () {
    final html = File('web/index.html').readAsStringSync();
    final head = html.substring(0, html.indexOf('</head>'));
    final links = RegExp(r'<link rel="(icon|apple-touch-icon)"[^>]*>').allMatches(head).map((m) => m.group(0)!).toList();
    final hrefs = [for (final l in links) RegExp(r'href="([^"]+)"').firstMatch(l)!.group(1)!];
    expect(hrefs, [
      'favicon.ico?v=2',
      'icons/favicon-32.png?v=2',
      'icons/favicon-16.png?v=2',
      'icons/Icon-192.png?v=2',
      'icons/apple-touch-icon.png?v=2',
      'icons/apple-touch-icon-167.png?v=2',
    ]);
    expect(links.first, contains('sizes="48x48 32x32 16x16"'));
    for (final href in hrefs) {
      expect(File(_file(href)).existsSync(), isTrue, reason: href);
    }
  });

  test('manifest.json: ícones com ?v=2 (inclui o de 48 px) e todos existem', () {
    final manifest = jsonDecode(File('web/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final icons = (manifest['icons'] as List).cast<Map<String, dynamic>>();
    expect(icons.map((i) => i['src']), contains('icons/favicon-48.png?v=2'));
    expect(icons.firstWhere((i) => i['src'] == 'icons/favicon-48.png?v=2')['purpose'], 'any');
    for (final icon in icons) {
      final src = icon['src'] as String;
      expect(src, endsWith('?v=2'), reason: src);
      expect(File(_file(src)).existsSync(), isTrue, reason: src);
    }
  });

  test('service worker guarda os ícones no cache inicial', () {
    final sw = File('web/rpg_service_worker.js').readAsStringSync();
    for (final path in ['/favicon.ico', '/icons/favicon-32.png', '/icons/favicon-16.png', '/apple-touch-icon.png']) {
      expect(sw, contains("'$path'"), reason: path);
      expect(File('web$path').existsSync(), isTrue, reason: path);
    }
  });
}
