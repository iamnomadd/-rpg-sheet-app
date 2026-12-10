part of 'skill_tree_screen.dart';

// 2.5.0 — escolha da cor do ramo: grade 4×4 com as 16 cores e, no fim, "Cor
// personalizada" (controle deslizante de matiz, com saturação e brilho fixos
// para a cor ser lida sobre o fundo escuro). A cor continua salva como
// inteiro ARGB em branch['color'].

/// Saturação e brilho fixos da cor personalizada.
const skillTreeCustomSaturation = .62;
const skillTreeCustomValue = .95;

/// Cor personalizada do matiz [hue] (0 a 360).
Color skillTreeCustomColor(double hue) => HSVColor.fromAHSV(1, hue % 360, skillTreeCustomSaturation, skillTreeCustomValue).toColor();

/// Abre a escolha de cor; devolve o ARGB escolhido (null = fechou).
Future<int?> showSkillTreeBranchColorPicker(BuildContext context, Color current) => showDialog<int>(
      context: context,
      builder: (_) => _BranchColorDialog(current: current),
    );

class _BranchColorDialog extends StatefulWidget {
  final Color current;
  const _BranchColorDialog({required this.current});

  @override
  State<_BranchColorDialog> createState() => _BranchColorDialogState();
}

class _BranchColorDialogState extends State<_BranchColorDialog> {
  bool _custom = false;
  late double _hue = HSVColor.fromColor(widget.current).hue;

  @override
  Widget build(BuildContext context) {
    final palette = AbyssPalette.of(context);
    return AlertDialog(
      actionsOverflowDirection: VerticalDirection.up,
      title: Text(_custom ? 'Cor personalizada' : 'Cor do ramo'),
      content: SizedBox(
        width: double.maxFinite,
        child: _custom ? _customPicker(palette) : _grid(palette),
      ),
      actions: [
        if (_custom) ...[
          OutlinedButton(onPressed: () => setState(() => _custom = false), child: const Text('Voltar')),
          FilledButton(
            key: const ValueKey('branch-color-custom-apply'),
            onPressed: () => Navigator.pop(context, skillTreeCustomColor(_hue).toARGB32()),
            child: const Text('Usar esta cor'),
          ),
        ] else
          OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
      ],
    );
  }

  Widget _grid(AbyssPalette palette) {
    final current = widget.current.toARGB32();
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GridView.count(
        key: const ValueKey('branch-color-grid'),
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        children: [
          for (var i = 0; i < skillTreeBranchColors.length; i++)
            Semantics(
              button: true,
              selected: skillTreeBranchColors[i].toARGB32() == current,
              label: 'Cor ${i + 1}',
              child: InkWell(
                key: ValueKey('branch-color-$i'),
                customBorder: const CircleBorder(),
                onTap: () => Navigator.pop(context, skillTreeBranchColors[i].toARGB32()),
                child: Center(
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: skillTreeBranchColors[i],
                      border: Border.all(color: skillTreeBranchColors[i].toARGB32() == current ? palette.cream : Colors.transparent, width: 2.5),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 14),
      OutlinedButton.icon(
        key: const ValueKey('branch-color-custom'),
        onPressed: () => setState(() => _custom = true),
        icon: const Icon(Icons.palette_outlined),
        label: const Text('Cor personalizada'),
      ),
    ]);
  }

  Widget _customPicker(AbyssPalette palette) {
    final color = skillTreeCustomColor(_hue);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        key: const ValueKey('branch-color-preview'),
        width: 56,
        height: 56,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color, border: Border.all(color: palette.cream.withValues(alpha: .6), width: 1.5)),
      ),
      const SizedBox(height: 12),
      // Faixa com o arco-íris do matiz, atrás do controle.
      Container(
        height: 10,
        margin: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          gradient: LinearGradient(colors: [for (var h = 0; h <= 360; h += 60) skillTreeCustomColor(h.toDouble())]),
        ),
      ),
      Slider(
        key: const ValueKey('branch-color-hue'),
        value: _hue.clamp(0, 360).toDouble(),
        min: 0,
        max: 360,
        activeColor: color,
        inactiveColor: color.withValues(alpha: .3),
        label: 'Matiz',
        onChanged: (value) => setState(() => _hue = value),
      ),
    ]);
  }
}

/// 2.6.0 — cor do ramo perto demais da cor de alerta do tema: matiz a menos
/// de 15° e saturação parecida (diferença menor que 0,25). Nesses casos o
/// filete do cartão e o círculo do ramo ganham um contorno fino em cream a
/// 40% ([skillTreeNearAlertOutline]) para não se confundirem com o alerta.
bool skillTreeBranchNearAlert(Color branch, Color alert) {
  final a = HSVColor.fromColor(branch), b = HSVColor.fromColor(alert);
  final diff = (a.hue - b.hue).abs() % 360;
  final hueDistance = diff > 180 ? 360 - diff : diff;
  return hueDistance < 15 && (a.saturation - b.saturation).abs() < .25;
}

/// Contorno do filete/círculo do ramo perto da cor de alerta (cream a 40%).
Color skillTreeNearAlertOutline(AbyssPalette palette) => palette.cream.withValues(alpha: .4);
