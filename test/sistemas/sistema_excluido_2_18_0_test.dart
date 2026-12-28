// 2.18.0+240 — Bloco 5: sistema que vem com o app (menos o Sistema Padrão),
// excluído pelo usuário, não volta ao abrir de novo, e essa exclusão não
// vence nos 90 dias.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/backup_merge.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Bloco 5: sistema padrão excluído não volta', () {
    test('excluído e reaberto: não volta; Sistema Padrão continua', () async {
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      final state = AppState();
      await state.load();
      expect(state.systems.any((s) => s.id == 'dnd5e'), isTrue);
      expect(await state.deleteSystem('dnd5e'), isTrue);
      final reopened = AppState();
      await reopened.load();
      expect(reopened.systems.any((s) => s.id == 'dnd5e'), isFalse);
      expect(reopened.systems.any((s) => s.id == 'generic'), isTrue);
      expect(reopened.systems.any((s) => s.id == 'tormenta20'), isTrue, reason: 'os outros continuam');
      expect(await reopened.deleteSystem('generic'), isFalse);
    });

    test('depois de 90 dias a exclusão do sistema padrão continua (a de outros itens vence)', () async {
      final old = DateTime.now().toUtc().subtract(const Duration(days: 120)).toIso8601String();
      SharedPreferences.setMockInitialValues({
        'auto_sync': false,
        'deleted_items': jsonEncode([
          {'kind': 'system', 'id': 'shadowdark', 'deletedAt': old},
          {'kind': 'system', 'id': 'meu-sistema', 'deletedAt': old},
          {'kind': 'character', 'id': 'ficha', 'deletedAt': old},
        ]),
      });
      final state = AppState();
      await state.load();
      expect(state.systems.any((s) => s.id == 'shadowdark'), isFalse);
      expect(state.deletedItems.map((e) => e['id']), ['shadowdark']);
      expect(removableBuiltInSystemIds, {'dnd5e', 'tormenta20', 'ordem_paranormal', 'shadowdark'});
    });
  });
}
