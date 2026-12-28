part of 'app_state.dart';

// 2.18.0 — imagens do personagem 2D personalizado (customSpriteImages) numa
// chave local própria por ficha ('character_images_<id>'), gravada só quando
// as imagens mudam. A lista 'characters' salva neste aparelho não leva o
// campo; o toJson (arquivo .rpg, backup da nuvem e ficha compartilhada)
// continua igual, com as imagens.
//
// Migração: se o JSON salvo da ficha tem o campo customSpriteImages, é o
// formato antigo e ele vale (mesmo vazio). Só sem o campo a chave própria é
// lida. Chave ilegível: a ficha abre com o personagem do tema, a chave fica
// como está e a sincronização não apaga as imagens da nuvem.

/// Prefixo das chaves com as imagens de cada ficha.
const characterImagesKeyPrefix = 'character_images_';

/// Chave das imagens da ficha [id].
String characterImagesKey(String id) => '$characterImagesKeyPrefix$id';

/// JSON da ficha na lista local (sem as imagens).
Map<String, dynamic> _localCharacterJson(Character c) => c.toJson()..remove('customSpriteImages');

mixin _AppStateImages on _AppStateBase {
  /// Lê uma ficha da lista local, com as imagens do formato antigo (campo no
  /// JSON) ou da chave própria.
  Character _parseLocalCharacter(SharedPreferences prefs, Map<String, dynamic> json) {
    if (json.containsKey('customSpriteImages')) return Character.fromJson(json); // formato antigo
    final id = json['id']?.toString() ?? '';
    final raw = id.isEmpty ? null : prefs.get(characterImagesKey(id));
    if (raw == null) {
      final character = Character.fromJson(json);
      _writtenImages[character.id] = _emptyImages;
      return character;
    }
    Object? decoded;
    try {
      decoded = raw is String ? jsonDecode(raw) : null;
    } catch (_) {
      decoded = null;
    }
    if (decoded is! Map) {
      // Ilegível: abre com o personagem do tema e não grava por cima.
      final character = Character.fromJson(json);
      _unreadableImages.add(character.id);
      return character;
    }
    final character = Character.fromJson({...json, 'customSpriteImages': decoded});
    _writtenImages[character.id] = raw as String;
    return character;
  }

  static const _emptyImages = '{}';

  /// Texto das imagens de [c] para a chave própria.
  String _imagesText(Character c) => c.customSpriteImages.isEmpty ? _emptyImages : jsonEncode(c.customSpriteImages);

  /// Grava as chaves de imagens que mudaram (antes da lista). Devolve false
  /// se alguma gravação falhou (aí a lista não é gravada: a lista antiga
  /// continua valendo e nada se perde).
  Future<bool> _writeChangedImages(SharedPreferences prefs) async {
    var ok = true;
    for (final c in characters) {
      final text = _imagesText(c);
      // Chave ilegível e nenhuma imagem nova: a chave fica como está.
      if (_unreadableImages.contains(c.id) && text == _emptyImages) continue;
      if (_writtenImages[c.id] == text) continue;
      try {
        if (text == _emptyImages) {
          await prefs.remove(characterImagesKey(c.id));
        } else if (!await _setString(prefs, characterImagesKey(c.id), text)) {
          ok = false;
          continue;
        }
      } catch (_) {
        ok = false;
        continue;
      }
      _writtenImages[c.id] = text;
      _unreadableImages.remove(c.id);
    }
    return ok;
  }

  /// Depois da lista gravada: apaga as chaves das fichas que saíram da lista
  /// (só as que este aparelho leu ou gravou nesta sessão).
  Future<void> _removeOrphanImages(SharedPreferences prefs) async {
    final ids = {for (final c in characters) c.id};
    for (final id in _writtenImages.keys.where((id) => !ids.contains(id)).toList()) {
      try {
        await prefs.remove(characterImagesKey(id));
        _writtenImages.remove(id);
      } catch (_) {}
    }
    _unreadableImages.removeWhere((id) => !ids.contains(id));
  }

  /// "Apagar todos os dados": todas as chaves de imagens deste aparelho.
  Future<void> _removeAllImages(SharedPreferences prefs) async {
    for (final key in prefs.getKeys().where((k) => k.startsWith(characterImagesKeyPrefix)).toList()) {
      await prefs.remove(key);
    }
    _writtenImages.clear();
    _unreadableImages.clear();
  }

  /// Para o envio: fichas com a chave de imagens ilegível levam as imagens
  /// que já estão na nuvem (o envio nunca apaga as imagens da nuvem por causa
  /// de uma chave ilegível neste aparelho).
  @override
  Map<String, dynamic> _keepCloudImagesOfUnreadable(Map<String, dynamic> local, Map<String, dynamic>? cloud) {
    if (_unreadableImages.isEmpty || cloud == null || cloud['characters'] is! List) return local;
    final cloudImages = <String, Object?>{
      for (final item in cloud['characters'] as List)
        if (item is Map && item['customSpriteImages'] is Map && (item['customSpriteImages'] as Map).isNotEmpty) item['id']?.toString() ?? '': item['customSpriteImages'],
    };
    final list = [
      for (final item in local['characters'] as List? ?? const [])
        if (item is Map && _unreadableImages.contains(item['id']) && (item['customSpriteImages'] as Map?)?.isEmpty != false && cloudImages.containsKey(item['id']))
          {...Map<String, dynamic>.from(item), 'customSpriteImages': cloudImages[item['id']]}
        else
          item,
    ];
    return {...local, 'characters': list};
  }
}
