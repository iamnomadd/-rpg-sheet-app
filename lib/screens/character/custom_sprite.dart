import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/character.dart';
import '../../services/image_readback.dart';
import 'custom_sprite_encoder.dart';
import '../../widgets/low_rate_ticker.dart';

part 'custom_sprite_fit.dart';

// Imagens próprias do personagem 2D: ilustrações (não pixel art), uma por
// estado, cortadas de uma imagem única ou enviadas separadas.

/// Estados na ordem usada pelos cortes e pela prévia.
const customSpritePoses = ['normal', 'agony', 'critical', 'incapacitated'];

const customSpritePoseLabels = {
  'normal': 'Normal',
  'agony': 'Ferido',
  'critical': 'Crítico',
  'incapacitated': 'Incapacitado',
};

/// Como a imagem única está dividida.
enum CustomSpriteLayout { row4, row3, grid2x2 }

const customSpriteLayoutLabels = {
  CustomSpriteLayout.row4: 'Fileira de 4',
  CustomSpriteLayout.row3: 'Fileira de 3',
  CustomSpriteLayout.grid2x2: 'Grade 2×2',
};

/// Estados de cada parte, na ordem das partes. Na fileira de 3 o Crítico não
/// tem imagem própria e usa a de Ferido.
List<String> customSpriteLayoutPoses(CustomSpriteLayout layout) => switch (layout) {
      CustomSpriteLayout.row3 => const ['normal', 'agony', 'incapacitated'],
      _ => const ['normal', 'agony', 'critical', 'incapacitated'],
    };

/// Layout sugerido pela proporção (largura/altura): ≥ 2,5 fileira de 4;
/// de 1,5 a 2,5 fileira de 3; abaixo disso, grade 2×2.
CustomSpriteLayout suggestCustomSpriteLayout(int width, int height) {
  if (width <= 0 || height <= 0) return CustomSpriteLayout.grid2x2;
  final ratio = width / height;
  if (ratio >= 2.5) return CustomSpriteLayout.row4;
  if (ratio >= 1.5) return CustomSpriteLayout.row3;
  return CustomSpriteLayout.grid2x2;
}

/// Um corte em pixels inteiros.
typedef PanelRect = ({int left, int top, int width, int height});

/// Corta a imagem em partes iguais (limites com floor), cobrindo a imagem
/// inteira sem sobra nem sobreposição, na ordem de [customSpriteLayoutPoses].
List<PanelRect> stripPanelRects(int width, int height, CustomSpriteLayout layout) {
  List<int> cuts(int size, int parts) => [for (var i = 0; i <= parts; i++) (i * size) ~/ parts];
  final (columns, rows) = switch (layout) {
    CustomSpriteLayout.row4 => (4, 1),
    CustomSpriteLayout.row3 => (3, 1),
    CustomSpriteLayout.grid2x2 => (2, 2),
  };
  final xs = cuts(width, columns);
  final ys = cuts(height, rows);
  return [
    for (var r = 0; r < rows; r++)
      for (var c = 0; c < columns; c++) (left: xs[c], top: ys[r], width: xs[c + 1] - xs[c], height: ys[r + 1] - ys[r]),
  ];
}

/// Imagem do estado, com fallback: crítico → ferido → normal.
String? resolveCustomSpriteImage(Map<String, String> images, String pose) {
  for (final candidate in switch (pose) {
    'critical' => const ['critical', 'agony', 'normal'],
    'agony' => const ['agony', 'normal'],
    'incapacitated' => const ['incapacitated', 'normal'],
    _ => const ['normal'],
  }) {
    final image = images[candidate];
    if (image != null && image.isNotEmpty) return image;
  }
  return null;
}

/// Imagens próprias ligadas e com a imagem Normal salva.
bool customSpriteActive(Character character) =>
    character.customSpriteEnabled && (character.customSpriteImages['normal']?.isNotEmpty ?? false);

/// Movimento da imagem própria num instante.
typedef CustomSpriteMotion = ({double scale, double dx, double dy, double angle});

/// Escala-base para que nenhuma borda apareça durante o movimento.
const customSpriteBaseScale = 1.04;

/// Multiplicadores (respiração, vento) por estado.
({double breath, double wind}) customSpriteMotionStrength(String pose) => switch (pose) {
      'normal' => (breath: 1.0, wind: 1.0),
      'agony' => (breath: 1.25, wind: 0.6),
      'critical' => (breath: 1.5, wind: 0.0),
      _ => (breath: 0.0, wind: 0.0),
    };

/// Respiração (escala ±0,8% e ±1,5 px na vertical) e vento (±1,5 px na
/// horizontal e ±0,35° de rotação, defasados), já multiplicados pelo estado.
/// [breathPhase] vem do controlador `idle` (0→1→0) e [windPhase] de 0 a 1.
/// A escala da respiração oscila acima de 1 para nunca encolher além da base.
CustomSpriteMotion customSpriteMotion({
  required String pose,
  required double breathPhase,
  required double windPhase,
  required bool reduceMotion,
}) {
  if (reduceMotion) return (scale: 1.0, dx: 0.0, dy: 0.0, angle: 0.0);
  final strength = customSpriteMotionStrength(pose);
  final breath = (Curves.easeInOut.transform(breathPhase.clamp(0.0, 1.0)) - .5) * 2; // -1..1
  final wind = windPhase * 2 * math.pi;
  return (
    scale: 1 + .008 * strength.breath * (1 + breath),
    dx: 1.5 * strength.wind * math.sin(wind),
    dy: -1.5 * strength.breath * breath,
    angle: .006 * strength.wind * math.cos(wind),
  );
}

/// Erro de importação com mensagem pronta para o usuário.
class CustomSpriteException implements Exception {
  final String message;
  const CustomSpriteException(this.message);
  @override
  String toString() => message;
}

/// Limites das imagens processadas.
class CustomSpriteLimits {
  final int sourceMaxBytes;
  final int perStateMaxBytes;
  final int totalMaxBytes;
  final List<int> maxSides;
  const CustomSpriteLimits({
    this.sourceMaxBytes = 10 * 1024 * 1024,
    this.perStateMaxBytes = 350 * 1024,
    this.totalMaxBytes = 1200 * 1024,
    this.maxSides = const [512, 448, 384, 320],
  });
}

/// Tamanho em bytes da imagem dentro do data URI.
int customSpriteDataUriBytes(String dataUri) {
  final comma = dataUri.indexOf(',');
  if (comma < 0) return dataUri.length;
  final payload = dataUri.length - comma - 1;
  final padding = dataUri.endsWith('==') ? 2 : dataUri.endsWith('=') ? 1 : 0;
  return payload * 3 ~/ 4 - padding;
}

/// Bytes da imagem de um data URI, ou null se inválido.
Uint8List? customSpriteDataUriBytesOf(String dataUri) {
  final comma = dataUri.indexOf(',');
  if (!dataUri.startsWith('data:image/') || comma < 0) return null;
  try {
    return base64Decode(dataUri.substring(comma + 1));
  } catch (_) {
    return null;
  }
}

bool _supportedFormat(Uint8List bytes) {
  bool startsWith(List<int> sig, [int offset = 0]) {
    if (bytes.length < offset + sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (bytes[offset + i] != sig[i]) return false;
    }
    return true;
  }

  return startsWith(const [0x89, 0x50, 0x4E, 0x47]) || // PNG
      startsWith(const [0xFF, 0xD8, 0xFF]) || // JPEG
      (startsWith('RIFF'.codeUnits) && startsWith('WEBP'.codeUnits, 8)); // WebP
}

/// Confere tamanho e formato e decodifica a imagem de origem.
Future<ui.Image> decodeCustomSpriteSource(Uint8List bytes, {CustomSpriteLimits limits = const CustomSpriteLimits()}) async {
  if (bytes.length > limits.sourceMaxBytes) {
    throw CustomSpriteException('A imagem é muito grande (máximo ${limits.sourceMaxBytes ~/ (1024 * 1024)} MB).');
  }
  if (!_supportedFormat(bytes)) {
    throw const CustomSpriteException('Formato não suportado. Use PNG, JPG ou WebP.');
  }
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  } catch (_) {
    throw const CustomSpriteException('Não foi possível ler a imagem. Tente outro arquivo.');
  }
}

/// Corta e codifica as partes de uma imagem. 2.2.0: cada parte sai
/// recortada no desenho (margem de 2%), num canvas comum, com a mesma escala
/// e os pés na mesma linha ([processCustomSpriteSources]); reduz em passos
/// (512→448→384→320, nunca amplia) até cada estado e o total caberem nos
/// limites; senão, erro e nada é devolvido.
Future<Map<String, String>> processCustomSpritePanels(
  ui.Image source,
  List<PanelRect> rects,
  List<String> poses, {
  CustomSpriteLimits limits = const CustomSpriteLimits(),
  Map<String, String> keep = const {},
}) =>
    processCustomSpriteSources([for (final rect in rects) (source: source, rect: rect)], poses, limits: limits, keep: keep);

/// Imagem única: decodifica, corta pelo [layout] e processa.
Future<Map<String, String>> processCustomSpriteSheet(
  Uint8List bytes,
  CustomSpriteLayout layout, {
  CustomSpriteLimits limits = const CustomSpriteLimits(),
}) async {
  final source = await decodeCustomSpriteSource(bytes, limits: limits);
  try {
    return await processCustomSpritePanels(source, stripPanelRects(source.width, source.height, layout), customSpriteLayoutPoses(layout), limits: limits);
  } finally {
    source.dispose();
  }
}

/// Um estado avulso (imagem inteira), respeitando o total com as [keep].
Future<String> processCustomSpriteSingle(
  Uint8List bytes,
  String pose, {
  CustomSpriteLimits limits = const CustomSpriteLimits(),
  Map<String, String> keep = const {},
}) async {
  final source = await decodeCustomSpriteSource(bytes, limits: limits);
  try {
    final result = await processCustomSpritePanels(
      source,
      [(left: 0, top: 0, width: source.width, height: source.height)],
      [pose],
      limits: limits,
      keep: keep,
    );
    return result[pose]!;
  } finally {
    source.dispose();
  }
}

/// Imagem própria de um estado. 2.2.0: desenhada recortada no seu desenho
/// (bbox, calculado uma vez e guardado em memória), com a MESMA escala nos 4
/// estados (a que faz o maior bbox caber na área [width] × [height]),
/// centralizada na horizontal e com a base na linha do chão; assim o
/// personagem preenche o card e não muda de tamanho nem "pula" ao trocar de
/// estado. Filtro suave e respiração + vento sutis, como antes. Imagem sem
/// transparência (cantos opacos): cantos arredondados e escala-base de 1,04
/// para nenhuma borda aparecer no movimento; com transparência, sem os dois
/// (o recorte já deixa só o desenho e não há borda a esconder).
class CustomSpriteView extends StatefulWidget {
  final String dataUri;
  final String pose;
  final Animation<double> breath;
  final bool reduceMotion;
  final double height;
  final double width;

  /// Imagens dos estados (para a escala comum). Vazio = só [dataUri].
  final Map<String, String> images;

  const CustomSpriteView({
    super.key,
    required this.dataUri,
    required this.pose,
    required this.breath,
    required this.reduceMotion,
    this.height = 212,
    this.width = 260,
    this.images = const {},
  });

  @override
  State<CustomSpriteView> createState() => _CustomSpriteViewState();
}

// 2.18.0: o vento a ~30 quadros por segundo (LowRateTicker), sem mudar o movimento.
class _CustomSpriteViewState extends State<CustomSpriteView> with LowRateTickerProviderStateMixin {
  late final AnimationController _wind = AnimationController(vsync: this, duration: const Duration(milliseconds: 6600));
  ImageProvider? _provider;
  CustomSpriteBounds? _bounds;
  List<PanelRect> _allBoxes = const [];
  int _run = 0;

  bool get _moves => !widget.reduceMotion && customSpriteMotionStrength(widget.pose).breath > 0;
  bool get _windy => !widget.reduceMotion && customSpriteMotionStrength(widget.pose).wind > 0;

  /// As imagens dos 4 estados (sem repetir), com a deste estado.
  Set<String> get _uris => {
        widget.dataUri,
        for (final pose in customSpritePoses)
          if (resolveCustomSpriteImage(widget.images, pose) case final uri?) uri,
      };

  @override
  void initState() {
    super.initState();
    _load();
    _syncWind();
  }

  @override
  void didUpdateWidget(covariant CustomSpriteView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dataUri != widget.dataUri || !_sameImages(oldWidget.images, widget.images)) _load();
    _syncWind();
  }

  bool _sameImages(Map<String, String> a, Map<String, String> b) =>
      a.length == b.length && a.entries.every((e) => identical(b[e.key], e.value) || b[e.key] == e.value);

  void _syncWind() {
    if (_windy) {
      if (!_wind.isAnimating) _wind.repeat();
    } else if (_wind.isAnimating) {
      _wind.stop();
    }
  }

  Future<void> _load() async {
    final run = ++_run;
    final bytes = customSpriteDataUriBytesOf(widget.dataUri);
    _provider = bytes == null ? null : MemoryImage(bytes);
    _bounds = null;
    if (bytes == null) return;
    final uris = _uris.toList();
    void apply(List<CustomSpriteBounds?> all) {
      _bounds = all[uris.indexOf(widget.dataUri)];
      _allBoxes = [for (final b in all) if (b != null) b.box];
    }

    // Já calculados (o caso comum ao trocar de estado): na hora, sem um
    // quadro vazio.
    if (uris.every(customSpriteBoundsCached)) {
      apply([for (final uri in uris) customSpriteCachedBounds(uri)]);
      return;
    }
    final all = await Future.wait([for (final uri in uris) customSpriteBoundsOf(uri)]);
    if (!mounted || run != _run) return;
    setState(() => apply(all));
  }

  @override
  void dispose() {
    _wind.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    final bounds = _bounds;
    if (provider == null || bounds == null) return SizedBox(height: widget.height);
    return LayoutBuilder(builder: (context, constraints) {
      final areaWidth = constraints.maxWidth.isFinite ? math.min(widget.width, constraints.maxWidth) : widget.width;
      final scale = customSpriteSharedScale(_allBoxes.isEmpty ? [bounds.box] : _allBoxes, areaWidth, widget.height);
      final box = bounds.box;
      final drawWidth = box.width * scale;
      final drawHeight = box.height * scale;
      final opaque = bounds.opaqueCorners;
      // A imagem inteira na escala comum, deslocada para o bbox ficar na
      // origem; o recorte deixa só o desenho.
      final image = Image(
        image: provider,
        width: bounds.width * scale,
        height: bounds.height * scale,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      );
      final cropped = OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: 0,
        minHeight: 0,
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: Transform.translate(offset: Offset(-box.left * scale, -box.top * scale), child: image),
      );
      final clipped = opaque
          ? ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Transform.scale(key: const ValueKey('custom-sprite-base'), scale: customSpriteBaseScale, child: cropped),
            )
          : ClipRect(child: Transform.scale(key: const ValueKey('custom-sprite-base'), scale: 1.0, child: cropped));
      return SizedBox(
        height: widget.height,
        width: areaWidth,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            key: const ValueKey('custom-sprite-drawing'),
            width: drawWidth,
            height: drawHeight,
            child: AnimatedBuilder(
              animation: Listenable.merge([widget.breath, _wind]),
              child: clipped,
              builder: (context, child) {
                final motion = _moves
                    ? customSpriteMotion(pose: widget.pose, breathPhase: widget.breath.value, windPhase: _wind.value, reduceMotion: false)
                    : (scale: 1.0, dx: 0.0, dy: 0.0, angle: 0.0);
                return Transform.translate(
                  key: const ValueKey('custom-sprite-motion'),
                  offset: Offset(motion.dx, motion.dy),
                  child: Transform.rotate(
                    angle: motion.angle,
                    alignment: Alignment.bottomCenter,
                    child: Transform.scale(scale: motion.scale, alignment: Alignment.bottomCenter, child: child),
                  ),
                );
              },
            ),
          ),
        ),
      );
    });
  }
}
