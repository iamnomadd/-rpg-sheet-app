import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../services/app_state.dart';
import '../../app/wide_layout.dart';
import 'theme_thumbnail.dart';

/// 2.18.0: largura mínima de cada miniatura (escala com o tamanho do texto).
const themeGridMinTileWidth = 100.0;

/// Colunas da grade de temas: 3 no celular, mais no tablet/PC, menos em tela
/// muito estreita ou com texto grande.
int themeGridColumns(double width, double textScale) {
  final min = themeGridMinTileWidth * (textScale < 1 ? 1 : textScale);
  return (width / min).floor().clamp(1, 8);
}

class ThemeScreen extends StatelessWidget {
  const ThemeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final selected = context.select<AppState, String>((s) => s.themeId);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final current = appThemes.where((preset) => preset.id == selected).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Aparência')),
      body: CenteredContent(child: LayoutBuilder(builder: (context, constraints) {
        const padding = 16.0, spacing = 12.0;
        final columns = themeGridColumns(constraints.maxWidth - padding * 2 + spacing, textScale);
        // Leitor de tela: qual tema está selecionado.
        return Semantics(
            container: true,
            label: current == null ? null : 'Tema atual: ${current.name}',
            child: CustomScrollView(slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(padding),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: spacing,
                    // Quadrado da miniatura + o nome (até 2 linhas).
                    mainAxisExtent: (constraints.maxWidth - padding * 2 - spacing * (columns - 1)) / columns + 12 + 2 * 21 * textScale,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    childCount: appThemes.length,
                    (context, index) {
                      final preset = appThemes[index];
                      final active = preset.id == selected;
                      return Semantics(
                        key: ValueKey('theme-option-${preset.id}'),
                        button: true,
                        selected: active,
                        label: '${preset.name}${active ? ', selecionado' : ''}. ${preset.description}',
                        excludeSemantics: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => context.read<AppState>().setTheme(preset.id),
                          child: Column(children: [
                            ThemeThumbnail(themeId: preset.id, selected: active),
                            const SizedBox(height: 10),
                            Text(
                              preset.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                                color: active ? Colors.white : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ]));
      })),
    );
  }
}
