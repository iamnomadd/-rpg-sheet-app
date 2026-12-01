import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({'auto_sync': false}));

  test('rollAdvanced sem label mantém o formato antigo', () {
    final state = AppState();
    final entry = state.rollAdvanced(sides: 20, modifier: 3);
    expect(entry.containsKey('label'), isFalse);
    expect(entry['expression'], '1d20 + 3');
  });

  // 1.3.95: o histórico de dados saiu do app; a rolagem só devolve o resultado.
  test('rollAdvanced com label devolve o título na rolagem', () {
    final state = AppState();
    final entry = state.rollAdvanced(sides: 20, modifier: 2, mode: 'advantage', label: 'Atletismo');
    expect(entry['label'], 'Atletismo');
    expect(entry['expression'], '1d20 + 2');
    expect(entry['rolls'], hasLength(2));
  });

  test('label vazio é ignorado', () {
    final state = AppState();
    expect(state.rollAdvanced(sides: 6, label: '  ').containsKey('label'), isFalse);
  });
}
