// 2.0.5 — notificações do Grimório: substituem os SnackBars do app.
//
// Três tipos ([GrimorioNoticeKind]): aviso (borda dourada), erro (vermelha)
// e sucesso (verde). Fundo de superfície do tema com a moldura chanfrada dos
// cards, ícone na cor do tipo, título (peso 500) e, opcional, uma linha de
// explicação. Aparece no topo, logo abaixo da barra do app (ou da âncora
// mais próxima, [GrimorioNoticeAnchor], como a barra de abas da ficha), por
// cima do conteúdo. Tempo: sucesso 2 s, aviso 3 s, erro 5 s; erro com ação
// fica até ser tocado ou dispensado. Tocar ou deslizar (para o lado ou para
// cima) fecha; uma nova substitui a anterior na hora (sem fila). O texto é
// anunciado ao leitor de tela (liveRegion).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/abyss_theme.dart';
import '../services/app_state.dart';

enum GrimorioNoticeKind { warning, error, success }

/// Largura máxima em tela larga (a mesma dos diálogos).
const double grimorioNoticeMaxWidth = 560;

/// Verde padrão do "sucesso" (2.14.0: cada tema usa [AbyssPalette.success]).
const Color grimorioSuccessColor = kSuccessColor;

/// Tempo na tela de cada tipo. Com ação (ex.: "Tentar de novo",
/// "Atualizar"): até ser tocada ou dispensada.
Duration? grimorioNoticeDuration(GrimorioNoticeKind kind, {bool hasAction = false}) => hasAction
    ? null
    : switch (kind) {
        GrimorioNoticeKind.success => const Duration(seconds: 2),
        GrimorioNoticeKind.warning => const Duration(seconds: 3),
        GrimorioNoticeKind.error => const Duration(seconds: 5),
      };

/// Marca onde as notificações aparecem abaixo de um widget (ex.: a barra de
/// abas da ficha): a notificação fica logo abaixo do widget de [anchorKey].
class GrimorioNoticeAnchor extends InheritedWidget {
  final GlobalKey anchorKey;

  const GrimorioNoticeAnchor({super.key, required this.anchorKey, required super.child});

  static GlobalKey? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<GrimorioNoticeAnchor>()?.anchorKey;

  @override
  bool updateShouldNotify(GrimorioNoticeAnchor oldWidget) => oldWidget.anchorKey != anchorKey;
}

/// Mostra uma notificação (substitui a que estiver na tela). [detail] é a
/// linha de explicação; [actionLabel]/[onAction], uma ação opcional (com
/// ação, a notificação fica até ser tocada ou dispensada).
void showGrimorioNotice(
  BuildContext context,
  String title, {
  GrimorioNoticeKind kind = GrimorioNoticeKind.warning,
  String? detail,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  if (!context.mounted) return;
  grimorioNoticeTarget(context)?.show(title, kind: kind, detail: detail, actionLabel: actionLabel, onAction: onAction);
}

/// Onde mostrar uma notificação depois de um `await` (o [context] pode não
/// existir mais): guarda o overlay, a posição e o "reduzir movimento" agora.
GrimorioNoticeTarget? grimorioNoticeTarget(BuildContext context) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return null;
  var reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  try {
    reduceMotion = reduceMotion || Provider.of<AppState>(context, listen: false).reduceAnimations;
  } catch (_) {}
  return GrimorioNoticeTarget._(overlay, _topFor(context, overlay), reduceMotion);
}

class GrimorioNoticeTarget {
  final OverlayState _overlay;
  final double _top;
  final bool _reduceMotion;

  GrimorioNoticeTarget._(this._overlay, this._top, this._reduceMotion);

  void show(String title, {GrimorioNoticeKind kind = GrimorioNoticeKind.warning, String? detail, String? actionLabel, VoidCallback? onAction}) {
    if (!_overlay.mounted) return;
    final hasAction = actionLabel != null && onAction != null;
    GrimorioNotices._show(_NoticeData(
      title: title,
      detail: detail,
      kind: kind,
      actionLabel: hasAction ? actionLabel : null,
      onAction: hasAction ? onAction : null,
      duration: grimorioNoticeDuration(kind, hasAction: hasAction),
      top: _top,
      reduceMotion: _reduceMotion,
    ), _overlay);
  }
}

/// Topo da notificação (no sistema de coordenadas do [overlay]): logo abaixo
/// da âncora ([GrimorioNoticeAnchor]) ou da barra do app (AppBar do Scaffold)
/// da tela de [context]; sem nenhum dos dois, abaixo da barra de status.
double _topFor(BuildContext context, OverlayState overlay) {
  final minTop = (MediaQuery.maybePaddingOf(context)?.top ?? 0) + 8;
  final overlayBox = overlay.context.findRenderObject();
  if (overlayBox is! RenderBox || !overlayBox.hasSize) return minTop;
  double? offsetOf(BuildContext? target, {required bool bottom}) {
    final box = target?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset(0, bottom ? box.size.height : 0), ancestor: overlayBox).dy;
  }

  // A tela pode estar abaixo do [context] (o State que monta o Scaffold) ou
  // acima (um botão dentro dela): procura primeiro dentro, depois por fora.
  GlobalKey? anchor;
  ScaffoldState? scaffold;
  void visit(Element element) {
    if (anchor != null) return;
    final widget = element.widget;
    if (widget is GrimorioNoticeAnchor) {
      anchor = widget.anchorKey;
      return;
    }
    if (scaffold == null && element is StatefulElement && element.state is ScaffoldState && (element.widget as Scaffold).appBar != null) {
      scaffold = element.state as ScaffoldState;
    }
    element.visitChildren(visit);
  }

  if (context is Element) context.visitChildren(visit);
  if (anchor == null || scaffold == null) {
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (anchor == null && widget is GrimorioNoticeAnchor) anchor = widget.anchorKey;
      if (scaffold == null && element is StatefulElement && element.state is ScaffoldState && (element.widget as Scaffold).appBar != null) {
        scaffold = element.state as ScaffoldState;
      }
      return anchor == null || scaffold == null;
    });
  }
  final anchorBottom = offsetOf(anchor?.currentContext, bottom: true);
  if (anchorBottom != null && anchorBottom > minTop) return anchorBottom + 6;
  final scaffoldTop = offsetOf(scaffold?.context, bottom: false);
  final appBar = scaffold?.appBarMaxHeight;
  if (scaffoldTop != null && appBar != null && appBar > 0) return scaffoldTop + appBar + 6;
  return minTop;
}

class _NoticeData {
  final String title;
  final String? detail;
  final GrimorioNoticeKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration? duration;
  final double top;
  final bool reduceMotion;

  const _NoticeData({
    required this.title,
    required this.detail,
    required this.kind,
    required this.actionLabel,
    required this.onAction,
    required this.duration,
    required this.top,
    required this.reduceMotion,
  });
}

/// A notificação atual (uma só no app).
class GrimorioNotices {
  GrimorioNotices._();

  static OverlayEntry? _entry;
  static int _serial = 0;

  /// Há uma notificação na tela (testes).
  @visibleForTesting
  static bool get isShowing => _entry != null;

  static void _show(_NoticeData data, OverlayState overlay) {
    dismiss();
    final serial = ++_serial;
    void close() {
      if (_serial == serial) dismiss();
    }

    final entry = OverlayEntry(builder: (context) => _GrimorioNoticeView(key: ValueKey('grimorio-notice-$serial'), data: data, onDismiss: close));
    _entry = entry;
    overlay.insert(entry);
  }

  /// Fecha a notificação atual (se houver).
  static void dismiss() {
    final entry = _entry;
    _entry = null;
    if (entry != null && entry.mounted) entry.remove();
  }
}

class _GrimorioNoticeView extends StatefulWidget {
  final _NoticeData data;
  final VoidCallback onDismiss;

  const _GrimorioNoticeView({super.key, required this.data, required this.onDismiss});

  @override
  State<_GrimorioNoticeView> createState() => _GrimorioNoticeViewState();
}

class _GrimorioNoticeViewState extends State<_GrimorioNoticeView> with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 180), value: widget.data.reduceMotion ? 1 : 0);
  Offset _drag = Offset.zero;

  /// Tempo na tela (cancelado se a notificação sair antes).
  Timer? _life;

  @override
  void initState() {
    super.initState();
    if (!widget.data.reduceMotion) _enter.forward();
    final duration = widget.data.duration;
    if (duration != null) _life = Timer(duration, widget.onDismiss);
  }

  @override
  void dispose() {
    _life?.cancel();
    _enter.dispose();
    super.dispose();
  }

  void _onDragEnd(DragEndDetails details) {
    final v = details.velocity.pixelsPerSecond;
    if (_drag.dx.abs() > 48 || _drag.dy < -24 || v.dx.abs() > 600 || v.dy < -400) {
      widget.onDismiss();
    } else {
      setState(() => _drag = Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return Positioned(
      top: data.top,
      left: 12,
      right: 12,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: grimorioNoticeMaxWidth),
          child: SlideTransition(
            position: Tween(begin: const Offset(0, -.35), end: Offset.zero).animate(CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic)),
            child: FadeTransition(
              opacity: _enter,
              child: Transform.translate(
                offset: Offset(_drag.dx, _drag.dy < 0 ? _drag.dy : 0),
                child: GestureDetector(
                  key: const ValueKey('grimorio-notice'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onDismiss,
                  onPanUpdate: (d) => setState(() => _drag += d.delta),
                  onPanEnd: _onDragEnd,
                  child: GrimorioNoticeCard(
                    title: data.title,
                    detail: data.detail,
                    kind: data.kind,
                    actionLabel: data.actionLabel,
                    onClose: widget.onDismiss,
                    onAction: data.onAction == null
                        ? null
                        : () {
                            widget.onDismiss();
                            data.onAction!();
                          },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O cartão da notificação (só o visual).
class GrimorioNoticeCard extends StatelessWidget {
  final String title;
  final String? detail;
  final GrimorioNoticeKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onClose;

  const GrimorioNoticeCard({super.key, required this.title, this.detail, this.kind = GrimorioNoticeKind.warning, this.actionLabel, this.onAction, this.onClose});

  static Color colorFor(BuildContext context, GrimorioNoticeKind kind) => switch (kind) {
        // 2.14.0: aviso, erro e sucesso nas cores do tema.
        GrimorioNoticeKind.warning => AbyssPalette.of(context).warning,
        GrimorioNoticeKind.error => abyssDangerColor(context),
        GrimorioNoticeKind.success => AbyssPalette.of(context).success,
      };

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    final theme = Theme.of(context);
    final color = colorFor(context, kind);
    final icon = switch (kind) {
      GrimorioNoticeKind.warning => Icons.info_outline,
      GrimorioNoticeKind.error => Icons.error_outline,
      GrimorioNoticeKind.success => Icons.check_circle_outline,
    };
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        key: ValueKey('grimorio-notice-${kind.name}'),
        color: palette.raised,
        shape: AbyssFrameBorder(chamfer: 8, side: BorderSide(color: color, width: 1.5), innerColor: color.withValues(alpha: .35), innerWidth: 1, ornaments: false),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
          // Com ação, o botão fica numa linha própria, à direita: nada
          // estoura em tela estreita ou com texto grande.
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500, color: palette.cream)),
                  if (detail != null && detail!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(detail!, style: theme.textTheme.bodySmall?.copyWith(color: palette.creamMuted)),
                  ],
                ]),
              ),
              // Com ação a notificação não some sozinha: o "x" também fecha.
              if (actionLabel != null && onAction != null && onClose != null)
                IconButton(tooltip: 'Fechar', visualDensity: VisualDensity.compact, onPressed: onClose, icon: Icon(Icons.close, size: 18, color: palette.creamMuted)),
            ]),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(onPressed: onAction, style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, side: BorderSide(color: color)), child: Text(actionLabel!)),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
