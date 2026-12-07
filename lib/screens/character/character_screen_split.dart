part of 'character_screen.dart';

// Modo dividido da ficha (1.3.103): preferências do aparelho, seletor do painel, divisória e cabeçalho fixo das abas.
// Movido de character_screen.dart na 1.3.110, sem mudança de comportamento.
mixin _CharacterScreenSplit on _CharacterScreenStateBase {
  Future<void> _loadSplitPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final mode = prefs.getBool(kSheetSplitModeKey) ?? true;
      final ratio = clampSheetSplitRatio(prefs.getDouble(kSheetSplitRatioKey) ?? kSheetSplitDefaultRatio);
      final left = prefs.getString(kSheetSplitLeftTabKey);
      if (mode == _splitMode && ratio == _splitRatio && left == _splitLeftTab) return;
      // 2.0.0: só volta para a primeira aba se as abas da direita mudam e a
      // pessoa ainda não trocou de aba (um toque logo ao abrir é mantido).
      final rightTabsChange = _lastVisible.isEmpty
          ? mode != _splitMode
          : !listEquals(_rightTabsFor(mode, left), _rightTabsFor(_splitMode, _splitLeftTab));
      setState(() {
        // Lido logo ao abrir: com outro modo, a ficha abre na primeira aba
        // como sempre (e não na que o primeiro quadro marcou).
        if (rightTabsChange && !_userPickedTab) {
          _tabId = null;
          tab = 0;
        }
        _splitMode = mode;
        _splitRatio = ratio;
        _splitLeftTab = left;
      });
    } catch (e) {
      debugPrint('Ler preferências do modo dividido falhou: $e');
    }
  }

  Future<void> _saveSplitPref(Future<bool> Function(SharedPreferences prefs) write) async {
    try {
      await write(await SharedPreferences.getInstance());
    } catch (e) {
      debugPrint('Salvar preferência do modo dividido falhou: $e');
    }
  }

  void _toggleSplitMode() {
    setState(() => _splitMode = !_splitMode);
    _saveSplitPref((p) => p.setBool(kSheetSplitModeKey, _splitMode));
  }

  void _setSplitLeftTab(String id) {
    if (id == _splitLeftTab) return;
    setState(() => _splitLeftTab = id);
    _saveSplitPref((p) => p.setString(kSheetSplitLeftTabKey, id));
  }

  void _setSplitRatio(double ratio, {bool save = false}) {
    final value = clampSheetSplitRatio(ratio);
    if (value != _splitRatio) setState(() => _splitRatio = value);
    if (save) _saveSplitPref((p) => p.setDouble(kSheetSplitRatioKey, _splitRatio));
  }

  /// Abas da barra (direita) do último build com o [mode] e a aba esquerda
  /// salva [left] dados (2.0.0). Mesma regra do build.
  List<String> _rightTabsFor(bool mode, String? left) {
    final visible = _lastVisible;
    if (!(_lastWide && mode && visible.length >= 2)) return visible;
    final leftId = _leftTabFor(visible, left);
    return visible.where((id) => id != leftId).toList();
  }

  /// Aba do painel esquerdo: a salva, se visível; senão Em Cena; senão a
  /// primeira visível.
  String _splitLeftFor(List<String> visible) => _leftTabFor(visible, _splitLeftTab);

  String _leftTabFor(List<String> visible, String? saved) {
    if (saved != null && visible.contains(saved)) return saved;
    if (visible.contains('general')) return 'general';
    return visible.first;
  }

  /// Centraliza (largura máxima do conteúdo; a Árvore pode ir mais longe)
  /// só quando [enabled]. Sem isso, o widget fica exatamente como antes.
  Widget _centerIf(bool enabled, Widget child, {String? id}) =>
      enabled ? CenteredContent(maxWidth: id == 'skillTree' ? kTreeMaxWidth : kContentMaxWidth, child: child) : child;

  /// Seletor da aba do painel esquerdo (modo dividido).
  Widget _splitSelector(BuildContext context, List<String> visible, String leftId, String themeId) {
    final color = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: MenuAnchor(
          menuChildren: [
            for (final id in visible)
              MenuItemButton(
                key: ValueKey('split-left-option-$id'),
                leadingIcon: themedCharacterTabIcon(themeId, id, size: 20, color: color, selected: id == leftId),
                trailingIcon: id == leftId ? Icon(Icons.check, size: 18, color: color) : null,
                onPressed: () => _setSplitLeftTab(id),
                child: Text(_tabLabel(id)),
              ),
          ],
          builder: (context, controller, _) => Tooltip(
            message: 'Aba do painel',
            child: OutlinedButton(
              key: const ValueKey('split-left-selector'),
              onPressed: () => controller.isOpen ? controller.close() : controller.open(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  themedCharacterTabIcon(themeId, leftId, size: 20, color: color, selected: true),
                  const SizedBox(width: 8),
                  Flexible(child: Text(_tabLabel(leftId), overflow: TextOverflow.ellipsis)),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Divisória arrastável entre as colunas do modo dividido (1.3.103): área de
/// toque de [width] px, cursor de redimensionar, toque duplo volta ao padrão.
class _SplitDivider extends StatefulWidget {
  static const double width = 12;
  final ValueChanged<double> onDrag;
  final VoidCallback onDragEnd;
  final VoidCallback onReset;

  const _SplitDivider({super.key, required this.onDrag, required this.onDragEnd, required this.onReset});

  @override
  State<_SplitDivider> createState() => _SplitDividerState();
}

class _SplitDividerState extends State<_SplitDivider> {
  bool _hover = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final line = AbyssPalette.of(context).goldLine;
    final active = _hover || _dragging;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Semantics(
        label: 'Divisória das colunas',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => setState(() => _dragging = true),
          onHorizontalDragUpdate: (details) => widget.onDrag(details.delta.dx),
          onHorizontalDragEnd: (_) {
            setState(() => _dragging = false);
            widget.onDragEnd();
          },
          onHorizontalDragCancel: () => setState(() => _dragging = false),
          onDoubleTap: widget.onReset,
          child: SizedBox(
            width: _SplitDivider.width,
            child: Center(
              child: Container(
                width: active ? 2 : 1,
                color: line.withValues(alpha: active ? .85 : .28),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CharacterTabsHeader extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;
  const _CharacterTabsHeader({required this.height, required this.child});

  @override double get minExtent => height;
  @override double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return child;
  }

  @override
  bool shouldRebuild(covariant _CharacterTabsHeader oldDelegate) =>
      oldDelegate.height != height || oldDelegate.child != child;
}
