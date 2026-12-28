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
//
// Rodada 1 da revisão: a migração (e qualquer gravação de imagens) vai ficha
// a ficha: grava a chave de uma ficha e regrava a lista já sem as imagens
// dela antes de passar para a próxima, para precisar só do espaço extra de
// uma ficha. Se a chave de uma ficha não couber, as imagens dela ficam dentro
// da lista (formato antigo) e a lista é gravada mesmo assim: falta de espaço
// para as imagens nunca impede salvar a ficha.

/// Prefixo das chaves com as imagens de cada ficha.
const characterImagesKeyPrefix = 'character_images_';

/// Chave das imagens da ficha [id].
String characterImagesKey(String id) => '$characterImagesKeyPrefix$id';

/// JSON da ficha na lista local: sem as imagens, salvo quando elas ficam
/// dentro da lista ([withImages], formato antigo).
Map<String, dynamic> _localCharacterJson(Character c, {bool withImages = false}) {
  final json = c.toJson();
  if (!withImages) json.remove('customSpriteImages');
  return json;
}

/// Mesmas imagens? Compara os textos já guardados, sem montar JSON (o texto
/// de cada imagem costuma ser o mesmo objeto, e aí a comparação é imediata).
bool _sameImages(Map<String, String>? a, Map<String, String> b) {
  if (a == null || a.length != b.length) return false;
  for (final MapEntry(:key, :value) in b.entries) {
    if (a[key] != value) return false;
  }
  return true;
}

mixin _AppStateImages on _AppStateBase {
  /// Lê uma ficha da lista local, com as imagens do formato antigo (campo no
  /// JSON) ou da chave própria.
  Character _parseLocalCharacter(SharedPreferences prefs, Map<String, dynamic> json) {
    if (json.containsKey('customSpriteImages')) {
      // Formato antigo: as imagens estão na lista (até migrarem).
      final character = Character.fromJson(json);
      if (character.customSpriteImages.isNotEmpty) _inlineImages.add(character.id);
      return character;
    }
    final id = json['id']?.toString() ?? '';
    final raw = id.isEmpty ? null : prefs.get(characterImagesKey(id));
    if (raw == null) {
      final character = Character.fromJson(json);
      _writtenImages[character.id] = const {};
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
    _writtenImages[character.id] = Map.of(character.customSpriteImages);
    return character;
  }

  /// Grava as imagens que mudaram e a lista de fichas, ficha a ficha.
  /// Devolve se todas as imagens foram para as chaves próprias e se a lista
  /// foi gravada (a lista é gravada mesmo quando alguma imagem não coube:
  /// essas imagens vão dentro dela).
  Future<({bool images, bool list})> _writeCharacters(SharedPreferences prefs) async {
    var imagesOk = true;
    for (final c in characters) {
      final images = c.customSpriteImages;
      // Chave ilegível e nenhuma imagem nova: a chave fica como está.
      if (_unreadableImages.contains(c.id) && images.isEmpty) continue;
      if (!_inlineImages.contains(c.id) && _sameImages(_writtenImages[c.id], images)) continue;
      // Estas mesmas imagens já não couberam nesta abertura: continuam na
      // lista, sem tentar de novo a cada gravação (tenta se mudarem).
      if (_sameImages(_failedImages[c.id], images)) {
        // 2.18.1: garante que elas vão dentro da lista (a ficha pode ter
        // saído de _inlineImages se as imagens foram removidas no meio).
        _inlineImages.add(c.id);
        imagesOk = false;
        continue;
      }
      final key = characterImagesKey(c.id);
      if (images.isEmpty) {
        try {
          await prefs.remove(key);
        } catch (_) {
          imagesOk = false;
          continue;
        }
        _writtenImages[c.id] = const {};
        _inlineImages.remove(c.id);
        // 2.18.1: a marca de "não coube" sai junto (se as mesmas imagens
        // voltarem, tenta a chave de novo).
        _failedImages.remove(c.id);
        _unreadableImages.remove(c.id);
        continue;
      }
      var ok = false;
      try {
        ok = await _setString(prefs, key, jsonEncode(images));
      } catch (_) {
        ok = false;
      }
      if (!ok) {
        // Não coube: as imagens desta ficha ficam dentro da lista.
        _inlineImages.add(c.id);
        _failedImages[c.id] = Map.of(images);
        imagesOk = false;
        continue;
      }
      _writtenImages[c.id] = Map.of(images);
      _failedImages.remove(c.id);
      _unreadableImages.remove(c.id);
      final wasInline = _inlineImages.remove(c.id);
      // Migração: a lista já sem as imagens desta ficha libera o espaço antes
      // da próxima. Se falhar aqui, a gravação final da lista tenta de novo.
      if (wasInline) await _writeDataKey(prefs, 'characters');
    }
    final listOk = await _writeDataKey(prefs, 'characters');
    if (listOk) {
      // Com a lista gravada, as imagens que ficaram dentro dela valem: uma
      // chave antiga (ou ilegível) dessas fichas não serve mais e sai.
      for (final id in _inlineImages) {
        _unreadableImages.remove(id);
        _writtenImages.remove(id);
        try {
          final key = characterImagesKey(id);
          if (prefs.containsKey(key)) await prefs.remove(key);
        } catch (_) {}
      }
    }
    return (images: imagesOk, list: listOk);
  }

  /// Chave de imagens ilegível com as imagens na nuvem: traz as da nuvem para
  /// o aparelho (e grava), para sair do caminho completo de sincronização.
  @override
  Future<void> _restoreUnreadableImagesFromCloud(Map<String, dynamic>? cloud) async {
    if (_unreadableImages.isEmpty || cloud == null || cloud['characters'] is! List) return;
    var restored = false;
    for (final item in cloud['characters'] as List) {
      if (item is! Map || item['customSpriteImages'] is! Map) continue;
      final id = item['id']?.toString() ?? '';
      if (!_unreadableImages.contains(id)) continue;
      final index = characters.indexWhere((c) => c.id == id);
      if (index < 0 || characters[index].customSpriteImages.isNotEmpty) continue;
      Map<String, String> images;
      try {
        images = Character.fromJson({'id': id, 'customSpriteImages': item['customSpriteImages']}).customSpriteImages;
      } catch (_) {
        continue;
      }
      if (images.isEmpty) continue;
      characters[index].customSpriteImages = images;
      restored = true;
    }
    if (restored) await save(markLocalChange: false);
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
    _inlineImages.clear();
    _failedImages.clear();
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
