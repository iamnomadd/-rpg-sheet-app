import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/abyss_theme.dart';

/// 2.10.0 — altura mínima de cada opção da lista suspensa.
const double kAbyssDropdownItemHeight = 44;

/// 2.10.0 — distância entre o campo e o menu aberto.
const double kAbyssDropdownGap = 4;

/// 2.10.0 — distância mínima do menu até as bordas da tela.
const double kAbyssDropdownScreenMargin = 8;

/// 2.10.0 — fundo da opção marcada: o destaque do tema a 16%.
const double kAbyssDropdownSelectedAlpha = .16;

/// 2.10.0 — lista suspensa no padrão do app (substitui
/// DropdownButtonFormField, DropdownButton e DropdownMenu).
///
/// - Menu com a moldura chanfrada fina dos campos (destaque do tema) e fundo
///   [AbyssPalette.overlay].
/// - Mesma largura do campo, logo abaixo dele (acima só quando não cabe
///   embaixo): não cobre os campos vizinhos da mesma linha.
/// - Opção marcada com fundo de 16% do destaque, texto cream e um check
///   em goldLight à direita; as outras em cream; itens com 44 px no mínimo.
/// - Com o menu aberto, o campo fica com borda de 2 px e seta para cima.
///
/// Aceita os mesmos parâmetros usados no app com o DropdownButtonFormField
/// ([value]/[initialValue], [items], [onChanged], [decoration], [style],
/// [hint], [isExpanded]).
class AbyssDropdownField<T> extends StatefulWidget {
  final List<DropdownMenuItem<T>> items;
  final T? value;
  final T? initialValue;
  final ValueChanged<T?>? onChanged;
  final InputDecoration decoration;
  final TextStyle? style;
  final Widget? hint;

  /// Mantido por compatibilidade: o campo e as opções já usam toda a largura.
  final bool isExpanded;

  const AbyssDropdownField({
    super.key,
    required this.items,
    this.value,
    this.initialValue,
    this.onChanged,
    this.decoration = const InputDecoration(),
    this.style,
    this.hint,
    this.isExpanded = false,
  });

  @override
  State<AbyssDropdownField<T>> createState() => _AbyssDropdownFieldState<T>();
}

class _AbyssDropdownFieldState<T> extends State<AbyssDropdownField<T>> {
  final GlobalKey _fieldKey = GlobalKey();
  late T? _value = widget.value ?? widget.initialValue;
  _AbyssDropdownRoute<T>? _route;

  bool get _enabled => widget.onChanged != null && widget.items.isNotEmpty;

  int get _selectedIndex => widget.items.indexWhere((item) => item.value == _value);

  @override
  void didUpdateWidget(covariant AbyssDropdownField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incoming = widget.value ?? widget.initialValue;
    final previous = oldWidget.value ?? oldWidget.initialValue;
    if (incoming != previous) _value = incoming;
  }

  @override
  void dispose() {
    _closeRoute();
    super.dispose();
  }

  void _closeRoute() {
    final route = _route;
    _route = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  /// Retângulo do campo nas coordenadas do Navigator (atualizado a cada
  /// construção do menu, caso o teclado ou a tela mudem).
  Rect? _fieldRect(NavigatorState navigator) {
    final box = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = navigator.overlay?.context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null || !box.attached || !box.hasSize) return null;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    return topLeft & box.size;
  }

  Future<void> _open() async {
    if (!_enabled || _route != null) return;
    FocusScope.of(context).unfocus();
    final navigator = Navigator.of(context);
    final rect = _fieldRect(navigator);
    if (rect == null) return;
    final route = _AbyssDropdownRoute<T>(
      items: widget.items,
      selectedIndex: _selectedIndex,
      fieldRect: () => _fieldRect(navigator) ?? rect,
      style: widget.style,
      capturedThemes: InheritedTheme.capture(from: context, to: navigator.context),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    );
    setState(() => _route = route);
    final result = await navigator.push(route);
    if (!mounted) return;
    setState(() => _route = null);
    if (result == null) return;
    setState(() => _value = result.value);
    widget.onChanged?.call(result.value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AbyssPalette.of(context);
    final open = _route != null;
    final index = _selectedIndex;
    final decoration = widget.decoration.applyDefaults(theme.inputDecorationTheme);
    final focused = decoration.focusedBorder;
    final textStyle = widget.style ?? theme.textTheme.bodyLarge?.copyWith(color: palette.cream);
    final hintStyle = textStyle?.copyWith(color: palette.creamMuted);
    Widget? child;
    if (index >= 0) {
      child = widget.items[index].child;
    } else if (widget.hint != null) {
      child = DefaultTextStyle.merge(style: hintStyle, child: widget.hint!);
    }
    final effective = decoration.copyWith(
      suffixIcon: Icon(
        open ? Icons.arrow_drop_up : Icons.arrow_drop_down,
        key: ValueKey(open ? 'abyss-dropdown-arrow-up' : 'abyss-dropdown-arrow-down'),
        color: _enabled ? palette.goldLight : palette.creamMuted,
      ),
      // Aberto: borda de 2 px.
      focusedBorder: focused is InputBorder ? focused.copyWith(borderSide: focused.borderSide.copyWith(width: 2)) : focused,
      enabled: _enabled,
    );
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: _enabled ? _open : null,
        customBorder: decoration.border,
        mouseCursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: InputDecorator(
          key: _fieldKey,
          decoration: effective,
          isFocused: open,
          isEmpty: child == null,
          child: child == null
              ? null
              : DefaultTextStyle(
                  style: textStyle ?? const TextStyle(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: Align(alignment: AlignmentDirectional.centerStart, child: child),
                ),
        ),
      ),
    );
  }
}

/// Valor escolhido (envolvido para distinguir "fechou sem escolher" de uma
/// opção cujo valor é nulo).
class _Picked<T> {
  final T? value;
  const _Picked(this.value);
}

/// Posição do menu: mesma largura do campo, logo abaixo; acima só quando
/// não cabe embaixo e há mais espaço em cima.
@visibleForTesting
({Rect rect, bool below}) abyssDropdownMenuRect({required Rect field, required Size screen, required EdgeInsets padding, required int itemCount}) {
  final wanted = itemCount * kAbyssDropdownItemHeight + 2;
  final spaceBelow = screen.height - padding.bottom - kAbyssDropdownScreenMargin - field.bottom - kAbyssDropdownGap;
  final spaceAbove = field.top - padding.top - kAbyssDropdownScreenMargin - kAbyssDropdownGap;
  final below = spaceBelow >= wanted || spaceBelow >= spaceAbove;
  final height = math.max(0.0, math.min(wanted, below ? spaceBelow : spaceAbove));
  final top = below ? field.bottom + kAbyssDropdownGap : field.top - kAbyssDropdownGap - height;
  return (rect: Rect.fromLTWH(field.left, top, field.width, height), below: below);
}

class _AbyssDropdownRoute<T> extends PopupRoute<_Picked<T>> {
  final List<DropdownMenuItem<T>> items;
  final int selectedIndex;
  final Rect Function() fieldRect;
  final TextStyle? style;
  final CapturedThemes capturedThemes;

  @override
  final String barrierLabel;

  _AbyssDropdownRoute({
    required this.items,
    required this.selectedIndex,
    required this.fieldRect,
    required this.style,
    required this.capturedThemes,
    required this.barrierLabel,
  });

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 120);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut), child: child);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    return capturedThemes.wrap(Builder(builder: (context) {
      final media = MediaQuery.of(context);
      final padding = media.padding + EdgeInsets.only(bottom: media.viewInsets.bottom);
      final placed = abyssDropdownMenuRect(field: fieldRect(), screen: media.size, padding: padding, itemCount: items.length);
      return Stack(children: [
        Positioned.fromRect(
          rect: placed.rect,
          child: _AbyssDropdownMenu<T>(
            items: items,
            selectedIndex: selectedIndex,
            style: style,
            viewport: placed.rect.height,
            onPick: (value) => Navigator.of(context).pop(_Picked<T>(value)),
          ),
        ),
      ]);
    }));
  }
}

class _AbyssDropdownMenu<T> extends StatefulWidget {
  final List<DropdownMenuItem<T>> items;
  final int selectedIndex;
  final TextStyle? style;
  final double viewport;
  final ValueChanged<T?> onPick;

  const _AbyssDropdownMenu({required this.items, required this.selectedIndex, required this.style, required this.viewport, required this.onPick});

  @override
  State<_AbyssDropdownMenu<T>> createState() => _AbyssDropdownMenuState<T>();
}

class _AbyssDropdownMenuState<T> extends State<_AbyssDropdownMenu<T>> {
  late final ScrollController _scroll = ScrollController(initialScrollOffset: _initialOffset());

  /// A opção marcada já aparece no meio do menu quando a lista rola.
  double _initialOffset() {
    if (widget.selectedIndex < 0) return 0;
    final total = widget.items.length * kAbyssDropdownItemHeight + 2;
    final max = math.max(0.0, total - widget.viewport);
    return (widget.selectedIndex * kAbyssDropdownItemHeight - (widget.viewport - kAbyssDropdownItemHeight) / 2).clamp(0.0, max);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AbyssPalette.of(context);
    final textStyle = (widget.style ?? theme.textTheme.bodyLarge ?? const TextStyle()).copyWith(color: p.cream);
    return Material(
      key: const ValueKey('abyss-dropdown-menu'),
      color: p.overlay,
      surfaceTintColor: Colors.transparent,
      // A moldura dos campos: chanfrada, fina, no destaque do tema.
      shape: AbyssInputBorder(borderSide: BorderSide(color: p.goldLine), background: p.overlay),
      clipBehavior: Clip.antiAlias,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.symmetric(vertical: 1),
        itemCount: widget.items.length,
        itemBuilder: (context, i) {
          final item = widget.items[i];
          final selected = i == widget.selectedIndex;
          return Semantics(
            selected: selected,
            child: InkWell(
              key: ValueKey('abyss-dropdown-item-$i'),
              onTap: item.enabled ? () => widget.onPick(item.value) : null,
              child: Ink(
                color: selected ? p.gold.withValues(alpha: kAbyssDropdownSelectedAlpha) : Colors.transparent,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: kAbyssDropdownItemHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(children: [
                      Expanded(
                        child: DefaultTextStyle(
                          style: textStyle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          child: IconTheme.merge(
                            data: IconThemeData(color: p.cream),
                            child: Align(alignment: AlignmentDirectional.centerStart, child: item.child),
                          ),
                        ),
                      ),
                      if (selected) ...[
                        const SizedBox(width: 8),
                        Icon(Icons.check, key: const ValueKey('abyss-dropdown-check'), size: 20, color: p.goldLight),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
