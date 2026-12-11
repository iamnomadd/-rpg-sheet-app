import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/abyss_resource_art.dart';
import '../../app/abyss_theme.dart';
import '../../app/condition_presets.dart';
import '../../models/character.dart';
import '../../models/rpg_system.dart';
import '../../services/app_share.dart';
import '../../services/app_state.dart';
import '../../services/image_readback.dart';
import '../../services/skill_tree_rules.dart';
import '../../services/web_platform.dart';
import '../../widgets/attribute_dice.dart';
import 'character_sprites.dart';
import 'skill_tree_screen.dart' show skillTreeRoman;
import 'custom_sprite.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/text_growth.dart';

part 'character_share_pages.dart';

/// 2.0.8: largura lógica do cartão; a altura cresce com o conteúdo, de
/// [shareCardMinHeight] (2:3) até [shareCardMaxHeight] (9:16). Acima disso, o
/// conteúdo vai em páginas de 9:16.
const shareCardWidth = 360.0;
const shareCardMinHeight = 540.0;
const shareCardMaxHeight = 640.0;

/// Largura do PNG gerado (px).
const shareImageWidth = 1080.0;

/// Limites do cartão: acima deles, mostra os primeiros e um "+N". 2.0.8:
/// recursos e habilidades aparecem todos (sem limite).
const shareCardMaxAttributes = 6;
const shareCardMaxConditions = 4;

/// 2.0.7: linha de baixo do nome: "Sistema · Classe · Nível N" (sem classe,
/// sem o pedaço dela). A classe é a mesma usada para a árvore de classe.
String shareCardSubtitle(Character c, RpgSystem system) => [
      if (system.name.trim().isNotEmpty) system.name.trim(),
      if (c.className.trim().isNotEmpty) c.className.trim(),
      'Nível ${c.level}',
    ].join(' · ');

/// Tipo da habilidade na imagem: passiva, inicial (ramo Início da árvore),
/// da árvore (com o tier) ou manual.
enum ShareAbilityKind { passive, start, tree, manual }

/// Uma linha da seção Habilidades da imagem.
/// 2.0.8: [description] = a descrição da habilidade (null sem descrição).
typedef ShareAbility = ({String name, ShareAbilityKind kind, String detail, Map<String, dynamic>? node, String? description});

/// 2.0.7: habilidades da imagem, na ordem: passivas, depois as do ramo Início
/// da árvore ('startUnlocked'), depois as demais na ordem da lista de
/// Habilidades. [ShareAbility.detail] é o texto em cor secundária
/// ("Passiva", "Inicial", "Tier N" e o custo, separados por " · ").
List<ShareAbility> shareCardAbilities(Character c) {
  final nodes = {for (final node in c.skillTree) nodeId(node): node};
  final all = <ShareAbility>[];
  for (final name in c.abilities) {
    final details = c.abilityDetails[name] ?? const <String, dynamic>{};
    final node = nodes[details['fromTree']?.toString() ?? ''];
    final kind = details['category']?.toString() == 'Passiva'
        ? ShareAbilityKind.passive
        : node == null
            ? ShareAbilityKind.manual
            : nodeIsStartUnlocked(node)
                ? ShareAbilityKind.start
                : ShareAbilityKind.tree;
    final tier = (node?['level'] as num?)?.toInt();
    final cost = (details['cost'] as num?)?.toInt() ?? 0;
    final detail = [
      if (kind == ShareAbilityKind.passive) 'Passiva',
      if (kind == ShareAbilityKind.start) 'Inicial',
      if (kind == ShareAbilityKind.tree && tier != null && tier > 0) 'Tier ${skillTreeRoman(tier)}',
      if (cost > 0) '$cost ${details['resource']?.toString() ?? ''}'.trim(),
    ].join(' · ');
    final description = (c.abilityDescriptions[name] ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    all.add((name: name, kind: kind, detail: detail, node: node, description: description.isEmpty ? null : description));
  }
  return [
    for (final kind in [ShareAbilityKind.passive, ShareAbilityKind.start])
      ...all.where((a) => a.kind == kind),
    ...all.where((a) => a.kind == ShareAbilityKind.tree || a.kind == ShareAbilityKind.manual),
  ];
}

/// Nome do arquivo da imagem: `<nome-do-personagem>.png`; 2.0.8: com mais
/// de uma página, `<nome-do-personagem>-<página>.png`.
String shareImageFileName(String characterName, {int? page}) {
  final safe = characterName.trim().replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), '_');
  return '${safe.isEmpty ? 'personagem' : safe}${page == null ? '' : '-$page'}.png';
}

/// Os primeiros itens que cabem e quantos ficaram de fora ("+N"). Com mais
/// itens que [max], mostra `max - 1` e um "+N" no lugar do último.
({List<T> shown, int hidden}) shareCardLimit<T>(List<T> items, int max) {
  if (items.length <= max) return (shown: items, hidden: 0);
  return (shown: items.take(max - 1).toList(), hidden: items.length - (max - 1));
}

int _life(Character c, {required bool max}) {
  final values = max ? c.resourceMaxValues : c.resourceValues;
  for (final entry in values.entries) {
    final key = entry.key.toLowerCase();
    if (key == 'vida' || key == 'pv') return entry.value;
  }
  return max ? 0 : c.hp;
}

/// Pose atual do personagem (mesma regra do card de combate).
String characterSharePose(Character c) => characterPoseFor(
      life: _life(c, max: false),
      lifeMax: _life(c, max: true),
      hasNegativeStatus: c.conditions.any((name) => conditionPresetFor(name)?.positive != true),
    );

/// Personagem 2D na pose atual: sprite do tema (pixel art: contain, sem
/// filtro e sem anti-aliasing) ou a imagem própria, como no card de combate.
class _ShareSprite extends StatelessWidget {
  final Character character;
  final String themeId;

  const _ShareSprite({required this.character, required this.themeId});

  @override
  Widget build(BuildContext context) {
    final pose = characterSharePose(character);
    final custom = customSpriteActive(character) ? resolveCustomSpriteImage(character.customSpriteImages, pose) : null;
    final bytes = custom == null ? null : customSpriteDataUriBytesOf(custom);
    if (custom != null && bytes != null) {
      // 2.2.0: imagens próprias encaixadas como no card (recorte do desenho,
      // a mesma escala entre os estados e os pés embaixo), paradas.
      return LayoutBuilder(
        key: ValueKey('share-sprite-custom-$pose'),
        builder: (context, box) => CustomSpriteView(
          dataUri: custom,
          pose: pose,
          breath: kAlwaysDismissedAnimation,
          reduceMotion: true,
          height: box.maxHeight.isFinite ? box.maxHeight : characterSpriteAreaHeight,
          width: box.maxWidth.isFinite ? box.maxWidth : characterSpriteAreaWidth,
          images: character.customSpriteImages,
        ),
      );
    }
    return Image.asset(
      characterSpritePath(themeId: themeId, pose: pose),
      key: ValueKey('share-sprite-$pose'),
      // 2.7.0: arte pintada decodificada no tamanho da imagem exportada.
      cacheHeight: characterSpriteCacheHeight(characterArtStyleFor(themeId), shareImageWidth / shareCardWidth),
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
      // 2.1.0: pixel = sem suavização; arte pintada = suavizada.
      filterQuality: characterSpriteFilterQuality(characterArtStyleFor(themeId)),
      isAntiAlias: characterSpriteAntiAlias(characterArtStyleFor(themeId)),
    );
  }
}

/// Gera o PNG do [RepaintBoundary] de [key] com ~[shareImageWidth] px de largura.
Future<Uint8List> renderShareImage(GlobalKey key) async {
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: shareImageWidth / boundary.size.width);
  try {
    final data = await readImageBytes(image, format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('PNG vazio');
    return data.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

/// Prévia do cartão com "Compartilhar" e "Salvar imagem". A imagem é gerada
/// só no aparelho; nada vai para a nuvem.
class CharacterShareImageScreen extends StatefulWidget {
  final Character character;
  final RpgSystem system;

  const CharacterShareImageScreen({super.key, required this.character, required this.system});

  @override
  State<CharacterShareImageScreen> createState() => _CharacterShareImageScreenState();
}

class _CharacterShareImageScreenState extends State<CharacterShareImageScreen> {
  /// 2.0.8: um RepaintBoundary por página.
  final _boundaries = <GlobalKey>[];
  bool _busy = false;

  /// Nomes dos arquivos: uma página, o nome de hoje; mais, "nome-1.png", "nome-2.png"…
  List<String> _fileNames(int count) => [
        for (var i = 0; i < count; i++) shareImageFileName(widget.character.name, page: count == 1 ? null : i + 1),
      ];

  void _message(String text, {GrimorioNoticeKind kind = GrimorioNoticeKind.warning}) {
    if (!mounted) return;
    showGrimorioNotice(context, text, kind: kind);
  }

  Future<void> _run(Future<void> Function(List<Uint8List> pages, List<String> names) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final pages = <Uint8List>[for (final key in _boundaries) await renderShareImage(key)];
      await action(pages, _fileNames(pages.length));
    } catch (e) {
      debugPrint('Imagem da ficha falhou: $e');
      _message('Não foi possível gerar a imagem.', kind: GrimorioNoticeKind.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<XFile> _files(List<Uint8List> pages, List<String> names) => [
        for (var i = 0; i < pages.length; i++) XFile.fromData(pages[i], mimeType: 'image/png', name: names[i]),
      ];

  /// Baixa todas as páginas; true se todas foram baixadas.
  bool _downloadAll(List<Uint8List> pages, List<String> names) {
    var ok = true;
    for (var i = 0; i < pages.length; i++) {
      ok = WebPlatform.instance.download(pages[i], names[i], 'image/png') && ok;
    }
    return ok;
  }

  Future<void> _share() => _run((pages, names) async {
        final web = WebPlatform.instance;
        if (kIsWeb && !web.canShareFiles(count: pages.length)) {
          if (pages.length > 1 && web.canShareFiles()) {
            // 2.0.8: o navegador não aceita várias imagens de uma vez: uma
            // por vez, em sequência.
            for (var i = 0; i < pages.length; i++) {
              await AppShare.instance.share(ShareParams(files: [XFile.fromData(pages[i], mimeType: 'image/png', name: names[i])], fileNameOverrides: [names[i]]));
            }
            return;
          }
          // Navegador sem compartilhamento de arquivos: baixa as imagens.
          final ok = _downloadAll(pages, names);
          final many = pages.length > 1;
          _message(ok
              ? (many ? 'Este navegador não compartilha imagens. As imagens foram baixadas.' : 'Este navegador não compartilha imagens. A imagem foi baixada.')
              : 'Este navegador não compartilha nem baixa imagens.', kind: ok ? GrimorioNoticeKind.warning : GrimorioNoticeKind.error);
          return;
        }
        // Todas as páginas no mesmo compartilhamento.
        await AppShare.instance.share(ShareParams(files: _files(pages, names), fileNameOverrides: names));
      });

  Future<void> _save() => _run((pages, names) async {
        if (kIsWeb) {
          final ok = _downloadAll(pages, names);
          final many = pages.length > 1;
          _message(ok ? (many ? 'Imagens salvas.' : 'Imagem salva.') : (many ? 'Não foi possível salvar as imagens.' : 'Não foi possível salvar a imagem.'),
              kind: ok ? GrimorioNoticeKind.success : GrimorioNoticeKind.error);
          return;
        }
        // Fora do Web não há download sem dependência nova: usa o compartilhar
        // do sistema, que oferece salvar os arquivos.
        await AppShare.instance.share(ShareParams(files: _files(pages, names), fileNameOverrides: names));
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Compartilhar como imagem')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            // 2.0.8: as páginas uma embaixo da outra, com rolagem.
            child: Builder(builder: (context) {
              final count = shareCardPageCount(context, widget.character, widget.system);
              while (_boundaries.length < count) {
                _boundaries.add(GlobalKey(debugLabel: 'share-page-${_boundaries.length + 1}'));
              }
              if (_boundaries.length > count) _boundaries.removeRange(count, _boundaries.length);
              return SingleChildScrollView(
                key: const ValueKey('share-pages'),
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  for (var i = 0; i < count; i++) ...[
                    if (i > 0) const SizedBox(height: 16),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: shareCardWidth),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: RepaintBoundary(
                            key: _boundaries[i],
                            child: CharacterShareCard(character: widget.character, system: widget.system, page: i),
                          ),
                        ),
                      ),
                    ),
                  ],
                ]),
              );
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 8, children: [
              FilledButton.icon(
                onPressed: _busy ? null : _share,
                icon: const Icon(Icons.ios_share),
                label: const Text('Compartilhar'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _save,
                icon: const Icon(Icons.download_outlined),
                label: const Text('Salvar imagem'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
