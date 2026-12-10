// 1.3.84 — ícone ilustrado genérico (Mestre, Sistemas e Configurações).
import 'package:flutter/material.dart';
import 'abyss_icon_cache.dart';

/// Pasta das 12 ilustrações das Configurações (cfg_*).
const abyssSettingsArtFolder = 'assets/icons/settings/';

/// Caminho de uma ilustração das Configurações (ex.: 'cfg_sync').
String abyssSettingsArt(String file) => '$abyssSettingsArtFolder$file.webp';

/// Pasta das 5 ilustrações dos títulos do Mestre (1.3.85).
const abyssMasterArtFolder = 'assets/icons/master/';

/// Caminho de uma ilustração do Mestre (ex.: 'master_npcs').
String abyssMasterArt(String file) => '$abyssMasterArtFolder$file.webp';

/// Tamanho da arte nos itens de lista.
const abyssArtListSize = 32.0;

/// Tamanho da arte nos títulos de card.
const abyssArtTitleSize = 28.0;

/// A ilustração [path] num quadrado de [size], sem tint. Se o arquivo não
/// carregar, fica uma caixa vazia do mesmo tamanho (o layout não muda).
class AbyssArtIcon extends StatelessWidget {
  final String path;
  final double size;

  /// 2.7.0 — transparência da própria imagem (sem camada de Opacity).
  final double opacity;

  const AbyssArtIcon(this.path, {super.key, this.size = abyssArtListSize, this.opacity = 1});

  @override
  Widget build(BuildContext context) => Image.asset(
        path,
        key: ValueKey('abyss-art-$path'),
        opacity: opacity >= 1 ? null : AlwaysStoppedAnimation(opacity),
        width: size,
        height: size,
        // 2.9.0: decodificado no tamanho exibido.
        cacheWidth: abyssIconCacheSizeOf(context, size),
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => SizedBox.square(dimension: size),
      );
}
