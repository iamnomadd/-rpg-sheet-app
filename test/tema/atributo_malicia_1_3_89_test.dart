// 1.3.89 — atributo Malícia ligado ao ícone do camaleão.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/app/abyss_attribute_art.dart';

void main() {
  test("'Malícia' (qualquer caixa e acento) → attr_malice", () {
    for (final name in ['Malícia', 'MALICIA', 'malícia', '  Malícia  ', 'MALÍCIA']) {
      expect(abyssAttributeKind(name), 'attr_malice', reason: name);
    }
    expect(abyssAttributeArt('Malícia'), 'assets/icons/attributes/attr_malice.webp');
  });

  test('só por palavra inteira: "Maliciosa" e "Malicioso" não casam', () {
    expect(abyssAttributeKind('Maliciosa'), abyssAttributeGeneric);
    expect(abyssAttributeKind('Malicioso'), abyssAttributeGeneric);
  });

  test('o arquivo existe e a pasta tem as 13 ilustrações', () {
    expect(File('assets/icons/attributes/attr_malice.webp').existsSync(), isTrue);
    expect(File(abyssAttributeArt('Malícia')).existsSync(), isTrue);
    final files = Directory('assets/icons/attributes').listSync().where((f) => f.path.endsWith('.webp')).toList();
    expect(files, hasLength(13));
    for (final (file, _) in abyssAttributeRules) {
      expect(File('$abyssAttributeArtFolder$file.webp').existsSync(), isTrue, reason: file);
    }
  });

  test('Têmpera e Engenho continuam no touro e no polvo', () {
    expect(abyssAttributeKind('Têmpera'), 'attr_strength');
    expect(abyssAttributeKind('Engenho'), 'attr_intelligence');
    expect(abyssAttributeKind('Engenharia'), 'attr_intelligence');
  });
}
