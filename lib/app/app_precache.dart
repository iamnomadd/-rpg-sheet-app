// 2.9.0 — pré-carregamento das imagens mais usadas, sempre DEPOIS do primeiro
// frame (não atrasa a abertura do app). Cada imagem é pré-carregada com a
// mesma chave (e o mesmo tamanho de decodificação) do widget que a exibe, para
// o widget encontrá-la pronta no cache.
import 'package:flutter/material.dart';

import '../models/character.dart';
import '../screens/character/character_sprites.dart';
import 'abyss_art_size.dart';
import 'abyss_attribute_art.dart';
import 'abyss_icon_cache.dart';
import 'abyss_resource_art.dart';
import 'abyss_tab_art.dart';

/// Função que pré-carrega uma imagem (troca possível nos testes).
typedef AppImagePrecacher = Future<void> Function(ImageProvider provider, BuildContext context);

/// Pré-carregador usado pelo app. Erros (arquivo ausente) são ignorados: o
/// widget mostra o próprio fallback, como antes.
AppImagePrecacher appPrecacheImage = (provider, context) => precacheImage(provider, context, onError: (_, __) {});

/// Tamanho base dos ícones das abas da ficha (o do `themedCharacterTabIcon`
/// da barra de abas) e o tamanho exibido da arte (× [abyssTabArtScale]).
const kPrecacheTabIconSize = 22.0;

/// Os 4 estados do personagem 2D.
const kCharacterPoses = ['normal', 'agony', 'critical', 'incapacitated'];

double _dpr(BuildContext context) => MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;

/// Ícone de `assets/icons/` com a mesma chave do `Image.asset(path,
/// cacheWidth: abyssIconCacheSizeOf(context, size))` que o exibe.
ImageProvider abyssIconProvider(String path, double size, double devicePixelRatio) =>
    ResizeImage.resizeIfNeeded(abyssIconCacheSize(size, devicePixelRatio), null, AssetImage(path));

/// Sprite do personagem 2D do tema com a mesma chave do card de combate.
ImageProvider characterSpriteProvider(String themeId, String pose, double devicePixelRatio) => ResizeImage.resizeIfNeeded(
      null,
      characterSpriteCacheHeight(characterArtStyleFor(themeId), devicePixelRatio),
      AssetImage(characterSpritePath(themeId: themeId, pose: pose)),
    );

/// Artes das abas da ficha, no tamanho exibido.
List<ImageProvider> tabArtProviders(double devicePixelRatio) {
  final paths = abyssTabArtFiles.keys.map(abyssTabArt).whereType<String>().toSet();
  return [for (final path in paths) abyssIconProvider(path, kPrecacheTabIconSize * abyssTabArtScale, devicePixelRatio)];
}

/// Os 4 estados do personagem 2D do tema [themeId], no tamanho exibido.
List<ImageProvider> characterProviders(String themeId, double devicePixelRatio) =>
    [for (final pose in kCharacterPoses) characterSpriteProvider(themeId, pose, devicePixelRatio)];

/// Ícones dos recursos e atributos da ficha [character], no tamanho exibido.
List<ImageProvider> sheetIconProviders(Character character, {required bool compact, required double devicePixelRatio}) {
  final resourceSide = abyssArtIconSize(compact);
  final resources = character.resourceValues.keys.map(abyssResourceArt).whereType<String>().toSet();
  final attributes = character.attributes.keys.map(abyssAttributeArt).toSet();
  return [
    for (final path in resources) abyssIconProvider(path, resourceSide, devicePixelRatio),
    // O medalhão do atributo no tamanho máximo (arte a 85% do círculo).
    for (final path in attributes) abyssIconProvider(path, kPrecacheAttributeIconSize, devicePixelRatio),
  ];
}

/// Tamanho exibido da arte do atributo no medalhão de tamanho máximo.
const kPrecacheAttributeIconSize = 85.0;

void _precacheAll(BuildContext context, Iterable<ImageProvider> providers) {
  for (final provider in providers) {
    appPrecacheImage(provider, context);
  }
}

/// Pré-carrega, depois do próximo frame, os ícones da ficha [character].
void precacheSheetIconsAfterFrame(BuildContext context, Character character, {required bool compact}) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    _precacheAll(context, sheetIconProviders(character, compact: compact, devicePixelRatio: _dpr(context)));
  });
}

/// Pré-carrega, depois do primeiro frame, as artes das abas e o personagem 2D
/// do tema atual; ao trocar de tema, o personagem do tema novo.
class AppImagePrecache extends StatefulWidget {
  final String themeId;
  final Widget child;

  const AppImagePrecache({super.key, required this.themeId, required this.child});

  @override
  State<AppImagePrecache> createState() => _AppImagePrecacheState();
}

class _AppImagePrecacheState extends State<AppImagePrecache> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final dpr = _dpr(context);
      _precacheAll(context, [...tabArtProviders(dpr), ...characterProviders(widget.themeId, dpr)]);
    });
  }

  @override
  void didUpdateWidget(AppImagePrecache oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.themeId == widget.themeId) return;
    final themeId = widget.themeId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _precacheAll(context, characterProviders(themeId, _dpr(context)));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
