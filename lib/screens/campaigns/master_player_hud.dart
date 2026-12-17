part of 'campaigns_screen.dart';

// 2.15.0 — HUD dos jogadores vinculados (antes, a lista "Vínculos remotos").
//
// Um card por vez: avatar (retrato, se houver; senão um ícone), nome, status
// da sincronização, menu ⋮ e as barras dos recursos do sistema do personagem
// (na ordem e nas cores dos recursos da ficha). Losangos embaixo mostram
// quantos jogadores há e qual está na tela; tocar num losango troca. Arrastar
// para o lado em cima do card troca de jogador com a animação de carta da
// troca de filtro (filter_swap.dart); fora do card, o arrasto continua
// trocando as abas do Mestre. Com "reduzir movimento", a troca é imediata.

/// Distância (px) ou velocidade (px/s) do arrasto que troca de jogador.
const playerHudSwipeDistance = 48.0;
const playerHudSwipeVelocity = 300.0;

class _PlayerHud extends StatefulWidget {
  final List<Map<String, dynamic>> links;
  final List<RpgSystem> systems;
  final void Function(Map<String, dynamic> link) onOpen;
  final void Function(Map<String, dynamic> link) onUnlink;

  const _PlayerHud({
    super.key,
    required this.links,
    required this.systems,
    required this.onOpen,
    required this.onUnlink,
  });

  @override
  State<_PlayerHud> createState() => _PlayerHudState();
}

class _PlayerHudState extends State<_PlayerHud> with SingleTickerProviderStateMixin {
  int _index = 0;
  double _drag = 0;
  late final FilterSwap _swap = FilterSwap(vsync: this, onChanged: () {
    if (mounted) setState(() {});
  });

  @override
  void dispose() {
    _swap.dispose();
    super.dispose();
  }

  List<String> get _ids => [
        for (final (i, link) in widget.links.indexed) '${link['shareCode'] ?? ''}#$i',
      ];

  /// Vai para o jogador [target] (fora da lista: nada muda).
  void _go(int target) {
    final ids = _ids;
    if (target < 0 || target >= ids.length || target == _index) return;
    _swap.change(from: ids[_index.clamp(0, ids.length - 1)], to: ids[target], order: ids, reduceMotion: surgeReduceMotion(context));
    setState(() => _index = target);
  }

  void _endDrag(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final distance = _drag;
    _drag = 0;
    // Arrastar para a esquerda mostra o próximo (a carta sai pela esquerda).
    if (distance <= -playerHudSwipeDistance || velocity <= -playerHudSwipeVelocity) {
      _go(_index + 1);
    } else if (distance >= playerHudSwipeDistance || velocity >= playerHudSwipeVelocity) {
      _go(_index - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ids = _ids;
    if (ids.isEmpty) return const SizedBox.shrink();
    if (_index >= ids.length) _index = ids.length - 1;
    // Durante a saída, o card que sai continua sendo o anterior.
    final shown = ids.indexOf(_swap.shown(ids[_index]));
    final link = widget.links[shown < 0 ? _index : shown];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      GestureDetector(
        key: const ValueKey('player-hud-card'),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => _drag = 0,
        onHorizontalDragUpdate: (d) => _drag += d.primaryDelta ?? 0,
        onHorizontalDragEnd: _endDrag,
        child: FilterSwapItem(
          swap: _swap,
          child: _PlayerHudCard(
            key: ValueKey('player-hud-card-${link['shareCode']}'),
            link: link,
            systems: widget.systems,
            onOpen: () => widget.onOpen(link),
            onUnlink: () => widget.onUnlink(link),
          ),
        ),
      ),
      if (ids.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < ids.length; i++)
              _HudDiamond(key: ValueKey('player-hud-dot-$i'), active: i == _index, label: 'Jogador ${i + 1} de ${ids.length}', onTap: () => _go(i)),
          ]),
        ),
    ]);
  }
}

/// Losango da HUD (área de toque de 28 px).
class _HudDiamond extends StatelessWidget {
  final bool active;
  final String label;
  final VoidCallback onTap;
  const _HudDiamond({super.key, required this.active, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = AbyssPalette.of(context);
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 28,
          child: Center(
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: active ? p.gold : Colors.transparent,
                  border: Border.all(color: active ? p.gold : p.creamMuted, width: 1.4),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bytes das imagens de avatar já lidas (data URI → bytes).
final _hudAvatarBytes = <String, Uint8List>{};

Uint8List? _avatarBytes(String uri) {
  if (!uri.startsWith('data:image/')) return null;
  final cached = _hudAvatarBytes[uri];
  if (cached != null) return cached;
  try {
    final bytes = UriData.parse(uri).contentAsBytes();
    if (_hudAvatarBytes.length > 16) _hudAvatarBytes.clear();
    return _hudAvatarBytes[uri] = bytes;
  } catch (_) {
    return null;
  }
}

/// Retrato do personagem (retrato salvo ou a pose normal da imagem própria);
/// sem imagem, null (o card mostra um ícone).
Uint8List? playerHudPortrait(Map snapshot) {
  final portrait = _avatarBytes('${snapshot['portraitPath'] ?? ''}');
  if (portrait != null) return portrait;
  final images = snapshot['customSpriteImages'];
  if (snapshot['customSpriteEnabled'] != false && images is Map) return _avatarBytes('${images['normal'] ?? ''}');
  return null;
}

/// Recursos da HUD: os do sistema do personagem, na ordem dele; sem o
/// sistema neste aparelho, os da ficha.
List<String> playerHudResources(Map snapshot, List<RpgSystem> systems) {
  final values = snapshot['resourceValues'] is Map ? snapshot['resourceValues'] as Map : const {};
  final system = systems.where((s) => s.id == '${snapshot['systemId'] ?? ''}').firstOrNull;
  if (system != null && system.resources.isNotEmpty) return [...system.resources];
  return [for (final key in values.keys) '$key'];
}

class _PlayerHudCard extends StatelessWidget {
  final Map<String, dynamic> link;
  final List<RpgSystem> systems;
  final VoidCallback onOpen;
  final VoidCallback onUnlink;

  const _PlayerHudCard({super.key, required this.link, required this.systems, required this.onOpen, required this.onUnlink});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AbyssPalette.of(context);
    final snap = link['snapshot'] is Map ? link['snapshot'] as Map : const {};
    final approved = link['status'] == 'approved';
    final values = snap['resourceValues'] is Map ? snap['resourceValues'] as Map : const {};
    final maxes = snap['resourceMaxValues'] is Map ? snap['resourceMaxValues'] as Map : const {};
    final conditions = conditionsFromRaw(snap['conditions']);
    final portrait = playerHudPortrait(snap);
    final resources = approved ? playerHudResources(snap, systems) : const <String>[];
    int number(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
    return Card(
      margin: cardSpacingMargin,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: approved ? onOpen : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                key: const ValueKey('player-hud-avatar'),
                radius: 22,
                backgroundColor: p.raised,
                foregroundImage: portrait == null ? null : MemoryImage(portrait),
                child: Icon(approved ? Icons.person : Icons.hourglass_top, color: p.goldLight),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${snap['name'] ?? 'Ficha vinculada'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Row(children: [
                    Icon(approved ? Icons.cloud_done_outlined : Icons.cloud_queue_outlined, size: 14, color: p.creamMuted),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        approved ? 'Ficha sincronizada${conditions.isEmpty ? '' : ' • ${conditions.length} condição${conditions.length == 1 ? '' : 'ões'}'}' : 'Aguardando aprovação',
                        key: const ValueKey('player-hud-status'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: p.creamMuted),
                      ),
                    ),
                  ]),
                ]),
              ),
              PopupMenuButton<String>(
                key: const ValueKey('player-hud-menu'),
                tooltip: 'Opções',
                itemBuilder: (_) => const [PopupMenuItem(value: 'unlink', child: Text('Desvincular'))],
                onSelected: (v) {
                  if (v == 'unlink') onUnlink();
                },
              ),
            ]),
            if (resources.isNotEmpty) const SizedBox(height: 8),
            for (final name in resources)
              Padding(
                key: ValueKey('player-hud-resource-$name'),
                padding: const EdgeInsets.fromLTRB(0, 4, 8, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall)),
                    Text('${number(values[name])}/${number(maxes[name])}', style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                  ]),
                  const SizedBox(height: 3),
                  AbyssResourceBar(
                    value: number(maxes[name]) > 0 ? number(values[name]) / number(maxes[name]) : 0,
                    secondary: name.toLowerCase() != 'vida',
                    colors: abyssResourceBarColors(name),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
