part of 'app_state.dart';

// Tema, preferências locais e rolagem de dados.
// Movido de app_state.dart na 1.3.105, sem mudança de comportamento.
mixin _AppStatePrefs on _AppStateBase {
  Map<String, dynamic> rollAdvanced({
    required int sides,
    int count = 1,
    int modifier = 0,
    String mode = 'normal',
    String? label,
  }) {
    final random = Random();
    final rolls = <int>[];
    var total = modifier;

    if ((mode == 'advantage' || mode == 'disadvantage') && count == 1) {
      final first = random.nextInt(sides) + 1;
      final second = random.nextInt(sides) + 1;
      rolls.add(first);
      rolls.add(second);
      total += mode == 'advantage'
          ? (first > second ? first : second)
          : (first < second ? first : second);
    } else {
      for (var i = 0; i < count; i++) {
        final value = random.nextInt(sides) + 1;
        rolls.add(value);
        total += value;
      }
    }

    final entry = <String, dynamic>{
      'expression': '${count}d$sides${modifier == 0 ? '' : modifier > 0 ? ' + $modifier' : ' - ${modifier.abs()}'}',
      'sides': sides,
      'count': count,
      'modifier': modifier,
      'mode': mode,
      'rolls': rolls,
      'result': total,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
    };
    // 1.3.95: o histórico de dados saiu do app; a rolagem (da perícia) só
    // devolve o resultado.
    return entry;
  }

  int roll(int sides, {int count = 1, int modifier = 0}) {
    return rollAdvanced(sides: sides, count: count, modifier: modifier)['result'] as int;
  }

  Future<void> setTheme(String id) async {
    themeId = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_id', id);
    notifyListeners();
  }

  Future<void> setLargeText(bool value) async {
    largeText = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('large_text', value);
    notifyListeners();
  }

  Future<void> setCompactMode(bool value) async {
    compactMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('compact_mode', value);
    notifyListeners();
  }

  /// Guarda o resultado da verificação real de admin (1.3.91).
  Future<void> setLastKnownAppAdmin(bool value) async {
    if (lastKnownAppAdmin == value) return;
    lastKnownAppAdmin = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('last_known_app_admin', value);
  }

  Future<void> setReduceAnimations(bool value) async {
    reduceAnimations = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('reduce_animations', value);
    notifyListeners();
  }

  /// 2.8.0: "Fundo OLED", guardado no aparelho como as outras preferências.
  Future<void> setOledBackground(bool value) async {
    oledBackground = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('oled_background', value);
    notifyListeners();
  }

  Future<void> setMasterToolsEnabled(bool value) async {
    masterToolsEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('master_tools_enabled', value);
    notifyListeners();
  }
}
