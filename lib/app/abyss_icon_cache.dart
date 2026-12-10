// 2.9.0 — ícones ilustrados (assets/icons/, 256×256) decodificados no tamanho
// em que aparecem (lado × devicePixelRatio), não inteiros. A imagem é a mesma
// e continua suavizada (FilterQuality.medium); só a decodificação fica menor.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Lado original dos ícones de assets/icons/.
const int kAbyssIconSourceSize = 256;

/// Lado (px físicos) em que um ícone exibido com [size] é decodificado: o
/// tamanho na tela × devicePixelRatio, sem passar do original.
int abyssIconCacheSize(double size, double devicePixelRatio) => math.max(1, math.min(kAbyssIconSourceSize, (size * devicePixelRatio).ceil()));

/// O mesmo, lendo o devicePixelRatio do [context].
int abyssIconCacheSizeOf(BuildContext context, double size) => abyssIconCacheSize(size, MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0);
