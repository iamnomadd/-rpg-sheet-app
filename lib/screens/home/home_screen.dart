import 'package:flutter/material.dart';
import '../../widgets/abyss_dropdown.dart';
import 'package:provider/provider.dart';

import '../../app/abyss_theme.dart';
import '../../services/app_state.dart';
import '../../services/app_state_select.dart';
import '../../services/safe_items.dart' show LoadWarning;
import '../../services/example_character.dart';
import '../../services/rpg_file_service.dart';
import '../../models/character.dart';
import '../../models/rpg_system.dart';
import '../character/character_screen.dart';
import '../../widgets/card_spacing.dart';
import '../../widgets/grid_rows.dart';
import '../../widgets/load_warning_banner.dart';
import '../../app/wide_layout.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/danger_button.dart';
import '../../widgets/wide_button.dart';
import '../../widgets/short_buttons.dart';
import '../../widgets/keyboard_form.dart';
import '../../widgets/surge_dialog.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// "Importar ficha" em andamento (1.3.99): os botões ficam desligados e um
  /// segundo toque não abre outro seletor.
  static final importBusy = ValueNotifier<bool>(false);

  /// Importa SÓ uma ficha (.rpg de ficha) e avisa; a ficha entra na lista.
  Future<void> _importCharacter(BuildContext context) async {
    if (importBusy.value) return;
    importBusy.value = true;
    final notice = grimorioNoticeTarget(context);
    final state = context.read<AppState>();
    try {
      final character = await RpgFileService.importCharacterOnly(state);
      if (character != null) {
        notice?.show('Ficha importada: ${character.name}.', kind: GrimorioNoticeKind.success);
      }
    } on FormatException catch (e) {
      notice?.show(e.message, kind: GrimorioNoticeKind.error);
    } catch (e) {
      debugPrint('Importar ficha falhou: $e');
      notice?.show(RpgFileService.importCharacterInvalidMessage, kind: GrimorioNoticeKind.error);
    } finally {
      importBusy.value = false;
    }
  }

  Future<void> _newCharacter(BuildContext context) async {
    final systems = context.read<AppState>().systems;
    // 1.3.95: o diálogo é um StatefulWidget dono do controlador do nome (criado
    // no initState e liberado no dispose, quando o diálogo sai de vez).
    final result = await showSurgeDialog<_NewCharacterData>(
      context: context,
      builder: (_) => _NewCharacterDialog(systems: systems),
    );

    if (result == null || !context.mounted) return;

    final character = await context.read<AppState>().addCharacter(
          name: result.name,
          systemId: result.systemId,
        );

    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CharacterScreen(characterId: character.id),
      ),
    );
  }

  /// Cria a ficha de exemplo (uma ficha normal) e abre essa ficha.
  Future<void> _newExampleCharacter(BuildContext context) async {
    final character = await createExampleCharacter(context.read<AppState>());
    if (!context.mounted) return;
    if (character == null) {
      showGrimorioNotice(context, 'O sistema Tormenta20 não está disponível para a ficha de exemplo.', kind: GrimorioNoticeKind.warning);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CharacterScreen(characterId: character.id),
      ),
    );
  }

  static String _systemSummary(List<RpgSystem> systems, String id) {
    final system = systems.firstWhere(
      (s) => s.id == id,
      orElse: () => systems.first,
    );
    return '${system.attributes.length} atributos • '
        '${system.skills.length} perícias • '
        '${system.resources.length} recursos';
  }

  @override
  Widget build(BuildContext context) {
    // 2.9.0: observa só os dados do app e o aviso de carregamento.
    context.select<AppState, (AppDataKey, LoadWarning?, bool)>((s) => (appDataKey(s), s.loadWarning, s.loadWarningDismissed));
    final state = context.read<AppState>();

    return SafeArea(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Minhas Fichas'),
          actions: [
            ValueListenableBuilder<bool>(
              valueListenable: importBusy,
              builder: (context, busy, _) => IconButton(
                tooltip: 'Importar ficha',
                onPressed: busy ? null : () => _importCharacter(context),
                icon: const Icon(Icons.file_open_outlined),
              ),
            ),
            IconButton(
              tooltip: 'Nova ficha',
              onPressed: () => _newCharacter(context),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        // 1.3.95: aviso de dados salvos que não puderam ser lidos.
        // 2.17.0: no desktop, até 1200 px (grade de 3 colunas).
        body: CenteredContent(maxWidth: homeContentMaxWidth(MediaQuery.sizeOf(context).width), child: Column(children: [
          if (state.loaded && state.loadWarning != null && !state.loadWarningDismissed) LoadWarningBanner(warning: state.loadWarning!),
          // 2.14.0: sem a bolinha; até carregar, o splash do index.html cobre a tela.
          Expanded(child: !state.loaded
            ? const SizedBox.shrink()
            : state.characters.isEmpty
                // 2.6.0: os botões largos têm 52 px; em tela baixa o bloco rola
                // (centralizado quando cabe).
                ? LayoutBuilder(builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      child: Center(child: _EmptyState(onCreate: () => _newCharacter(context), onCreateExample: () => _newExampleCharacter(context), onImport: () => _importCharacter(context))),
                    ),
                  ))
                // 2.16.0: grade de 2 colunas no tablet e 3 no desktop (pela
                // largura da tela); no celular, a lista de sempre.
                : Builder(builder: (context) {
                    final columns = homeGridColumns(MediaQuery.sizeOf(context).width);
                    final rows = gridRowCount(state.characters.length, columns);
                    return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                    // Contador + fichas + bloco de criação no fim da lista.
                    itemCount: rows + 2,
                    itemBuilder: (_, index) {
                      if (index == rows + 1) {
                        return _EmptyState.more(onCreate: () => _newCharacter(context), onCreateExample: () => _newExampleCharacter(context), onImport: () => _importCharacter(context));
                      }
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
                          child: Text(
                            '${state.characters.length} ficha${state.characters.length == 1 ? '' : 's'}',
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        );
                      }
                      return gridRow(
                        row: index - 1,
                        columns: columns,
                        items: state.characters.length,
                        gap: cardSpacing,
                        build: (i) => _CharacterCard(key: ValueKey('home-card-${state.characters[i].id}'), character: state.characters[i]),
                      );
                    },
                  );
                  })),
        ])),
      ),
    );
  }
}

/// Diálogo "Nova ficha": nome, sistema e resumo do sistema; "Criar" valida
/// o nome ("Dê um nome.").
class _NewCharacterDialog extends StatefulWidget {
  final List<RpgSystem> systems;

  const _NewCharacterDialog({required this.systems});

  @override
  State<_NewCharacterDialog> createState() => _NewCharacterDialogState();
}

class _NewCharacterDialogState extends State<_NewCharacterDialog> {
  late final TextEditingController _nameController;
  String? _selectedSystemId;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _selectedSystemId = widget.systems.isNotEmpty ? widget.systems.first.id : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      actionsOverflowDirection: VerticalDirection.up,
      title: const Text('Nova ficha'),
      contentPadding: kKeyboardFormDialogPadding,
      content: KeyboardFormContent(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(textCapitalization: TextCapitalization.sentences,
            controller: _nameController,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Nome do personagem',
              prefixIcon: const Icon(Icons.person_outline),
              errorText: _nameError,
            ),
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: 16),
          AbyssDropdownField<String>(style: abyssFieldValueStyle(context), 
            value: _selectedSystemId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Sistema de RPG',
              prefixIcon: Icon(Icons.auto_awesome),
            ),
            items: widget.systems
                .map(
                  (system) => DropdownMenuItem<String>(
                    value: system.id,
                    child: Text(system.name),
                  ),
                )
                .toList(),
            onChanged: (value) {
              setState(() => _selectedSystemId = value);
            },
          ),
          const SizedBox(height: 8),
          if (_selectedSystemId != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                HomeScreen._systemSummary(widget.systems, _selectedSystemId!),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      )),
      actions: abyssDialogActions([
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) {
              setState(() => _nameError = 'Dê um nome.');
              return;
            }
            if (_selectedSystemId == null) return;

            Navigator.pop(
              context,
              _NewCharacterData(
                name: name,
                systemId: _selectedSystemId!,
              ),
            );
          },
          child: const Text('Criar'),
        ),
      ]),
    );
  }
}

class _NewCharacterData {
  final String name;
  final String systemId;

  const _NewCharacterData({
    required this.name,
    required this.systemId,
  });
}

/// Bloco de criação: a tela vazia (sem fichas) e, mais compacto, o fim da
/// lista com fichas ([_EmptyState.more]). Mesmo ícone, títulos e botões.
class _EmptyState extends StatelessWidget {
  final VoidCallback onCreate;
  final VoidCallback onCreateExample;
  final VoidCallback onImport;
  final double iconSize;
  final String title;
  final String text;
  final String createLabel;
  final String exampleLabel;
  final EdgeInsetsGeometry padding;
  final double iconGap;
  final double buttonsGap;

  const _EmptyState({required this.onCreate, required this.onCreateExample, required this.onImport})
      : iconSize = 72,
        title = 'Sua aventura começa aqui',
        text = 'Crie sua primeira ficha e organize personagens, atributos, inventário e habilidades.',
        createLabel = 'Criar primeira ficha',
        exampleLabel = 'Criar ficha de exemplo',
        padding = const EdgeInsets.all(32),
        iconGap = 18,
        buttonsGap = 24;

  /// Fim da lista quando já há fichas (1.3.75): ~48 px e menos espaço,
  /// com folga embaixo para não encostar na barra de navegação.
  const _EmptyState.more({required this.onCreate, required this.onCreateExample, required this.onImport})
      : iconSize = 48,
        title = 'Sua aventura continua',
        text = 'Crie outra ficha ou explore uma ficha de exemplo.',
        createLabel = 'Criar uma nova ficha',
        exampleLabel = 'Criar uma nova ficha de exemplo',
        padding = const EdgeInsets.fromLTRB(16, 20, 16, 32),
        iconGap = 12,
        buttonsGap = 18;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: ValueKey('create-block-$title'),
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, size: iconSize),
            SizedBox(height: iconGap),
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: buttonsGap),
            // 1.3.97: os botões com a mesma largura (a do maior), centralizados.
            // 1.3.99: o terceiro, "Importar ficha".
            IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 2.6.0: botões largos (ícone em coluna fixa, texto centralizado).
                  WideButton(
                    kind: WideButtonKind.primary,
                    expand: false,
                    onPressed: onCreate,
                    icon: const Icon(Icons.add),
                    label: createLabel,
                  ),
                  const SizedBox(height: 10),
                  WideButton(
                    expand: false,
                    onPressed: onCreateExample,
                    icon: const Icon(Icons.auto_stories_outlined),
                    label: exampleLabel,
                  ),
                  const SizedBox(height: 10),
                  ValueListenableBuilder<bool>(
                    valueListenable: HomeScreen.importBusy,
                    builder: (context, busy, _) => WideButton(
                      key: const ValueKey('import-character'),
                      expand: false,
                      onPressed: busy ? null : onImport,
                      icon: const Icon(Icons.file_open_outlined),
                      label: 'Importar ficha',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CharacterCard extends StatelessWidget {
  final Character character;

  const _CharacterCard({super.key, required this.character});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final system = state.systems.firstWhere(
      (s) => s.id == character.systemId,
      orElse: () => state.systems.first,
    );

    return Card(
      margin: cardSpacingMargin,
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          radius: 27,
          child: Text(
            character.name.isEmpty ? '?' : character.name[0].toUpperCase(),
          ),
        ),
        title: Text(
          character.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${character.className.isEmpty ? 'Sem classe' : character.className} • ${system.name}\n'
          'Nível ${character.level} • HP ${character.hp}/${character.maxHp}',
        ),
        isThreeLine: true,
        trailing: IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'Excluir ficha',
          icon: const DeleteIcon(),
          onPressed: () => _confirmDelete(context, character),
        ),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CharacterScreen(characterId: character.id),
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    Character character,
  ) async {
    final delete = await showSurgeDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Excluir ficha?'),
        content: Text(
          'A ficha de ${character.name} será removida deste dispositivo.',
        ),
        actions: abyssDialogActions([
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          DangerButton(onPressed: () => Navigator.pop(context, true), label: 'Excluir'),
        ]),
      ),
    );

    if (delete == true && context.mounted) {
      await context.read<AppState>().deleteCharacter(character.id);
    }
  }
}
