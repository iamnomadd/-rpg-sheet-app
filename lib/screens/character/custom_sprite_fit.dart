part of 'custom_sprite.dart';

// 2.2.0 — encaixe das imagens próprias: a área com desenho (bbox dos pixels
// com alfa > 8) de cada estado, a mesma escala para os 4 estados e a base do
// desenho na linha do chão. Na tela, o bbox das imagens já salvas é calculado
// uma vez e guardado em memória (nada é gravado na ficha). No envio, as
// imagens saem recortadas no bbox (margem de 2%), com o mesmo canvas e a
// mesma escala nos 4 estados e os pés na mesma linha.

/// Alfa a partir do qual o pixel conta como desenho.
const customSpriteAlphaThreshold = 8;

/// Margem em volta do desenho nas imagens salvas (2% do maior lado).
const customSpriteCropMargin = 0.02;

/// Lado máximo da imagem usada só para achar o bbox no envio.
const _analysisMaxSide = 512;

/// Área com desenho de uma imagem (em pixels dela) e se os 4 cantos são
/// opacos (imagem sem fundo transparente).
typedef CustomSpriteBounds = ({int width, int height, PanelRect box, bool opaqueCorners});

/// Retângulo dos pixels com alfa > [threshold] em [rgba] (largura × altura);
/// null se a imagem não tem desenho.
PanelRect? customSpriteAlphaBox(Uint8List rgba, int width, int height, {int threshold = customSpriteAlphaThreshold}) {
  var left = width, top = height, right = -1, bottom = -1;
  for (var y = 0; y < height; y++) {
    final row = y * width * 4;
    for (var x = 0; x < width; x++) {
      if (rgba[row + x * 4 + 3] > threshold) {
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
  }
  if (right < 0) return null;
  return (left: left, top: top, width: right - left + 1, height: bottom - top + 1);
}

/// Se os 4 cantos de [rgba] são opacos (alfa 255).
bool customSpriteCornersOpaque(Uint8List rgba, int width, int height) {
  if (width <= 0 || height <= 0) return false;
  int alpha(int x, int y) => rgba[(y * width + x) * 4 + 3];
  return alpha(0, 0) == 255 && alpha(width - 1, 0) == 255 && alpha(0, height - 1) == 255 && alpha(width - 1, height - 1) == 255;
}

/// A mesma escala para todos os estados: a que faz o maior bbox (em largura
/// e em altura) caber em [areaWidth] × [areaHeight].
double customSpriteSharedScale(Iterable<PanelRect> boxes, double areaWidth, double areaHeight) {
  var maxWidth = 1, maxHeight = 1;
  for (final box in boxes) {
    maxWidth = math.max(maxWidth, box.width);
    maxHeight = math.max(maxHeight, box.height);
  }
  return math.min(areaWidth / maxWidth, areaHeight / maxHeight);
}

/// Bboxes já calculados (o valor, não o Future: um Future resolvido entrega
/// o resultado na zona em que foi criado) e os cálculos em andamento.
final _boundsCache = <String, CustomSpriteBounds?>{};
final _boundsPending = <String, Future<CustomSpriteBounds?>>{};
const _boundsCacheMax = 24;
int _boundsComputations = 0;

/// Quantas vezes o bbox foi calculado (para os testes do cache).
@visibleForTesting
int get customSpriteBoundsComputations => _boundsComputations;

/// Limpa o cache dos bboxes (testes).
@visibleForTesting
void clearCustomSpriteBoundsCache() {
  _boundsCache.clear();
  _boundsPending.clear();
  _boundsComputations = 0;
}

/// Se o bbox de [dataUri] já está no cache.
bool customSpriteBoundsCached(String dataUri) => _boundsCache.containsKey(dataUri);

/// O bbox de [dataUri] já calculado (null se não está no cache ou se a
/// imagem não abre; ver [customSpriteBoundsCached]).
CustomSpriteBounds? customSpriteCachedBounds(String dataUri) {
  if (!_boundsCache.containsKey(dataUri)) return null;
  final value = _boundsCache.remove(dataUri);
  _boundsCache[dataUri] = value; // mais recente no fim
  return value;
}

/// Bbox de uma imagem própria salva (data URI), calculado uma vez e guardado
/// em memória. null se a imagem não abre.
Future<CustomSpriteBounds?> customSpriteBoundsOf(String dataUri) {
  if (customSpriteBoundsCached(dataUri)) return SynchronousFuture(customSpriteCachedBounds(dataUri));
  return _boundsPending[dataUri] ??= _computeBounds(dataUri).then((value) {
    _boundsPending.remove(dataUri);
    if (_boundsCache.length >= _boundsCacheMax) _boundsCache.remove(_boundsCache.keys.first);
    _boundsCache[dataUri] = value;
    return value;
  });
}

Future<CustomSpriteBounds?> _computeBounds(String dataUri) async {
  _boundsComputations++;
  final bytes = customSpriteDataUriBytesOf(dataUri);
  if (bytes == null) return null;
  ui.Image? image;
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    image = (await codec.getNextFrame()).image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return null;
    final rgba = data.buffer.asUint8List();
    final box = customSpriteAlphaBox(rgba, image.width, image.height) ?? (left: 0, top: 0, width: image.width, height: image.height);
    return (width: image.width, height: image.height, box: box, opaqueCorners: customSpriteCornersOpaque(rgba, image.width, image.height));
  } catch (_) {
    return null;
  } finally {
    image?.dispose();
  }
}

/// Desenha [rect] de [source] reduzido (maior lado ≤ [maxSide]) e devolve os
/// pixels, a escala usada e o tamanho.
Future<({Uint8List rgba, int width, int height, double scale})> _renderReduced(ui.Image source, PanelRect rect, int maxSide) async {
  final scale = math.min(1.0, maxSide / math.max(rect.width, rect.height));
  final width = math.max(1, (rect.width * scale).round());
  final height = math.max(1, (rect.height * scale).round());
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
    source,
    Rect.fromLTWH(rect.left.toDouble(), rect.top.toDouble(), rect.width.toDouble(), rect.height.toDouble()),
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    // Sem redução, cópia exata (o filtro bicúbico espalharia a borda).
    Paint()..filterQuality = scale < 1 ? FilterQuality.high : FilterQuality.none,
  );
  final image = await recorder.endRecording().toImage(width, height);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) throw StateError('rgba');
    return (rgba: data.buffer.asUint8List(), width: width, height: height, scale: width / rect.width);
  } finally {
    image.dispose();
  }
}

/// Bbox do desenho de [rect] de [source], em pixels de [source]. Sem
/// desenho, o próprio [rect].
Future<PanelRect> _panelDrawingBox(ui.Image source, PanelRect rect) async {
  final reduced = await _renderReduced(source, rect, _analysisMaxSide);
  final box = customSpriteAlphaBox(reduced.rgba, reduced.width, reduced.height);
  if (box == null) return rect;
  final sx = reduced.width / rect.width;
  final sy = reduced.height / rect.height;
  // Volta para a imagem original; com redução, 1 px de folga pelo filtro.
  final slack = reduced.scale < 1 ? 1 : 0;
  final left = math.max(rect.left, rect.left + (box.left / sx).floor() - slack);
  final top = math.max(rect.top, rect.top + (box.top / sy).floor() - slack);
  final right = math.min(rect.left + rect.width, rect.left + ((box.left + box.width) / sx).ceil() + slack);
  final bottom = math.min(rect.top + rect.height, rect.top + ((box.top + box.height) / sy).ceil() + slack);
  return (left: left, top: top, width: right - left, height: bottom - top);
}

/// Se a imagem enviada não tem fundo transparente (os 4 cantos opacos).
Future<bool> customSpriteSourceIsOpaque(ui.Image source) async {
  final reduced = await _renderReduced(source, (left: 0, top: 0, width: source.width, height: source.height), 64);
  return customSpriteCornersOpaque(reduced.rgba, reduced.width, reduced.height);
}

/// Aviso mostrado antes de salvar uma imagem sem transparência.
const customSpriteOpaqueWarning = 'Esta imagem não tem fundo transparente. O personagem pode aparecer com um retângulo em volta.';

/// Uma parte de uma imagem de origem (um estado).
typedef CustomSpriteSourcePanel = ({ui.Image source, PanelRect rect});

/// Onde cada estado é desenhado no canvas comum (em pixels das origens).
typedef _CanvasPlan = ({int width, int height, List<PanelRect> boxes, int margin});

/// Canvas comum: o maior bbox mais a margem de 2% em volta. Sem margem se
/// todas as partes são opacas por inteiro (o bbox é a parte toda), para não
/// criar uma borda transparente em volta de uma imagem sem transparência.
Future<_CanvasPlan> _planCanvas(List<CustomSpriteSourcePanel> panels) async {
  final boxes = [for (final p in panels) await _panelDrawingBox(p.source, p.rect)];
  var maxWidth = 1, maxHeight = 1;
  var whole = true;
  for (var i = 0; i < boxes.length; i++) {
    maxWidth = math.max(maxWidth, boxes[i].width);
    maxHeight = math.max(maxHeight, boxes[i].height);
    if (boxes[i] != panels[i].rect) whole = false;
  }
  final margin = whole ? 0 : (customSpriteCropMargin * math.max(maxWidth, maxHeight)).round();
  return (width: maxWidth + 2 * margin, height: maxHeight + 2 * margin, boxes: boxes, margin: margin);
}

/// Codifica um estado no canvas comum (reduzido por [scale]): o bbox
/// centralizado na horizontal e com a base na linha do chão (margem de baixo).
Future<String> _encodeOnCanvas(ui.Image source, PanelRect box, _CanvasPlan plan, double scale) async {
  final width = math.max(1, (plan.width * scale).round());
  final height = math.max(1, (plan.height * scale).round());
  final drawWidth = box.width * scale;
  final drawHeight = box.height * scale;
  final left = (width - drawWidth) / 2;
  final top = height - plan.margin * scale - drawHeight;
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
    source,
    Rect.fromLTWH(box.left.toDouble(), box.top.toDouble(), box.width.toDouble(), box.height.toDouble()),
    Rect.fromLTWH(left, top, drawWidth, drawHeight),
    Paint()..filterQuality = FilterQuality.high,
  );
  final image = await recorder.endRecording().toImage(width, height);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) throw StateError('rgba');
    final rgba = data.buffer.asUint8List();
    var opaque = true;
    for (var i = 3; i < rgba.length; i += 4) {
      if (rgba[i] != 255) {
        opaque = false;
        break;
      }
    }
    return await encodeCustomSpriteDataUri(image, rgba, opaque: opaque);
  } finally {
    image.dispose();
  }
}

/// Recorta e codifica os estados de [panels] num canvas comum (mesma escala,
/// pés na mesma linha), reduzindo em passos ([CustomSpriteLimits.maxSides],
/// nunca amplia) até cada estado e o total caberem nos limites; senão, erro
/// e nada é devolvido.
Future<Map<String, String>> processCustomSpriteSources(
  List<CustomSpriteSourcePanel> panels,
  List<String> poses, {
  CustomSpriteLimits limits = const CustomSpriteLimits(),
  Map<String, String> keep = const {},
}) async {
  final keptBytes = keep.entries.where((e) => !poses.contains(e.key)).fold<int>(0, (sum, e) => sum + customSpriteDataUriBytes(e.value));
  try {
    final plan = await _planCanvas(panels);
    for (final maxSide in limits.maxSides) {
      final scale = math.min(1.0, maxSide / math.max(plan.width, plan.height));
      final result = <String, String>{};
      var fits = true;
      var total = keptBytes;
      for (var i = 0; i < panels.length; i++) {
        final uri = await _encodeOnCanvas(panels[i].source, plan.boxes[i], plan, scale);
        final size = customSpriteDataUriBytes(uri);
        total += size;
        if (size > limits.perStateMaxBytes || total > limits.totalMaxBytes) {
          fits = false;
          break;
        }
        result[poses[i]] = uri;
      }
      if (fits) return result;
    }
  } on CustomSpriteException {
    rethrow;
  } catch (_) {
    throw const CustomSpriteException('Não foi possível processar a imagem. Tente outro arquivo.');
  }
  throw const CustomSpriteException('As imagens ficaram grandes demais mesmo reduzidas. Use imagens mais simples ou menores.');
}

/// Imagens separadas: decodifica cada uma e processa todas juntas (mesmo
/// canvas, mesma escala, pés na mesma linha).
Future<Map<String, String>> processCustomSpriteSeparate(
  Map<String, Uint8List> bytesByPose, {
  CustomSpriteLimits limits = const CustomSpriteLimits(),
}) async {
  final poses = [for (final pose in customSpritePoses) if (bytesByPose.containsKey(pose)) pose];
  final sources = <ui.Image>[];
  try {
    for (final pose in poses) {
      sources.add(await decodeCustomSpriteSource(bytesByPose[pose]!, limits: limits));
    }
    return await processCustomSpriteSources(
      [for (final source in sources) (source: source, rect: (left: 0, top: 0, width: source.width, height: source.height))],
      poses,
      limits: limits,
    );
  } finally {
    for (final source in sources) {
      source.dispose();
    }
  }
}
