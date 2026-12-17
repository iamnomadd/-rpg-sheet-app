part of 'character_screen.dart';

// 2.4.0 — cabeçalho da ficha: o bloco do nome é tocável (abre "Editar
// dados", com um lápis pequeno ao lado do nome só como indicação) e as ações
// que ficavam na barra do topo (compartilhar, solicitações de Mestre e, em
// tela larga, alternar a tela dividida) ficam numa coluna à direita do nome.
// As ações não mudaram; só a posição.

/// Bloco do nome (nome, raça/classe/deslocamento e sistema), tocável
/// inteiro: chama [onEdit] ("Editar dados").
class _HeaderNameBlock extends StatelessWidget {
  final Character character;
  final RpgSystem system;
  final VoidCallback onEdit;
  const _HeaderNameBlock({required this.character, required this.system, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AbyssPalette.of(context);
    final movement = displayedMovement(character);
    final details = [
      if (character.race.trim().isNotEmpty) character.race.trim(),
      if (character.className.trim().isNotEmpty) character.className.trim(),
      // 1.3.87: deslocamento com o bônus da árvore.
      if (movement != null) 'Desloc. ${formatMeters(movement)} m',
    ];
    return Tooltip(
      message: 'Editar dados',
      child: InkWell(
        key: const ValueKey('sheet-header-edit'),
        onTap: onEdit,
        borderRadius: BorderRadius.circular(10),
        splashColor: palette.gold.withValues(alpha: .12),
        highlightColor: palette.gold.withValues(alpha: .08),
        hoverColor: palette.gold.withValues(alpha: .05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Flexible(
                child: Text(
                  character.name,
                  key: const ValueKey('sheet-header-name'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(fontFamily: abyssTitleFontFamily, fontWeight: FontWeight.w700, color: palette.goldLight),
                ),
              ),
              const SizedBox(width: 6),
              // Só indicação: o toque é o do bloco inteiro.
              // 2.5.0: Icons.edit_outlined na cor do tema, como todos os lápis.
              ExcludeSemantics(child: Icon(Icons.edit_outlined, key: const ValueKey('sheet-header-edit-icon'), size: 15, color: palette.gold)),
            ]),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                details.join(' • '),
                key: const ValueKey('sheet-header-details'),
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 4),
            Row(key: const ValueKey('sheet-header-system'), mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.auto_awesome, size: 12, color: palette.creamMuted),
              const SizedBox(width: 4),
              Flexible(child: Text(system.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall?.copyWith(color: palette.creamMuted))),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Ações do cabeçalho, em coluna: compartilhar, solicitações de Mestre e, em
/// tela larga, alternar a tela dividida (antes na barra do topo).
class _SheetHeaderActions extends StatelessWidget {
  final Character character;
  final RpgSystem system;
  final bool wide;
  final bool split;
  final VoidCallback onToggleSplit;
  final Future<void> Function(BuildContext context) onMasterRequests;
  const _SheetHeaderActions({
    required this.character,
    required this.system,
    required this.wide,
    required this.split,
    required this.onToggleSplit,
    required this.onMasterRequests,
  });

  static const _constraints = BoxConstraints.tightFor(width: 36, height: 36);

  @override
  Widget build(BuildContext context) {
    final c = character;
    final color = AbyssPalette.of(context).goldLight;
    // 2.15.0: no modo NPC não há compartilhar, exportar nem pedidos de Mestre.
    final npc = SheetSourceScope.isNpc(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (!npc) PopupMenuButton<String>(
        key: const ValueKey('sheet-header-share'),
        tooltip: 'Compartilhar',
        padding: EdgeInsets.zero,
        iconSize: 20,
        style: IconButton.styleFrom(minimumSize: const Size(36, 36), fixedSize: const Size(36, 36), padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: Icon(Icons.ios_share, color: color),
        onSelected: (value) async {
          try {
            if (value == 'master') {
              if (c.shareCode.isEmpty) {
                final raw = c.id.replaceAll('-', '').toUpperCase();
                c.shareCode = '${raw.substring(0, 4)}-${raw.substring(4, 8)}';
                await saveSheet(context, c);
              }
              final session = await CloudService.ensureSession();
              await CloudService.publishCharacter(session, c.toJson(), c.shareCode);
              if (!context.mounted) return;
              await showSurgeDialog<void>(context: context, builder: (_) => AlertDialog(actionsOverflowDirection: VerticalDirection.up, title: const Text('Código da ficha'), content: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Passe este código ao Mestre. O vínculo só será concluído após sua aprovação.'), const SizedBox(height: 16), SelectableText(c.shareCode, style: Theme.of(context).textTheme.headlineMedium)]), actions: abyssDialogActions([FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))])));
            } else if (value == 'file') {
              await RpgFileService.exportCharacter(c, system);
            } else if (value == 'summary') {
              await RpgFileService.shareCharacterSummary(c, system);
            } else if (value == 'image') {
              await Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => CharacterShareImageScreen(character: c, system: system)));
            }
          } catch (e) {
            debugPrint('Compartilhar ficha falhou: $e');
            if (!context.mounted) return;
            showGrimorioNotice(context, 'Não foi possível compartilhar a ficha. Verifique a conexão.', kind: GrimorioNoticeKind.error);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'master', child: ListTile(leading: Icon(Icons.link), title: Text('Compartilhar com Mestre'), subtitle: Text('Gera o código único desta ficha.'))),
          PopupMenuItem(
            value: 'file',
            child: ListTile(
              leading: Icon(Icons.file_upload_outlined),
              title: Text('Compartilhar ficha .rpg'),
              subtitle: Text('Outra pessoa pode importar e editar uma cópia.'),
            ),
          ),
          PopupMenuItem(
            value: 'summary',
            child: ListTile(
              leading: Icon(Icons.text_snippet_outlined),
              title: Text('Compartilhar resumo'),
              subtitle: Text('Envia uma versão em texto para consulta.'),
            ),
          ),
          PopupMenuItem(
            value: 'image',
            child: ListTile(
              leading: Icon(Icons.image_outlined),
              title: Text('Compartilhar como imagem'),
              subtitle: Text('Cartão da ficha para enviar ou salvar.'),
            ),
          ),
        ],
      ),
      if (!npc) IconButton(
        key: const ValueKey('sheet-header-master-requests'),
        tooltip: 'Solicitações de Mestre',
        iconSize: 20,
        padding: EdgeInsets.zero,
        constraints: _constraints,
        style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: Icon(Icons.how_to_reg_outlined, color: color),
        onPressed: () => onMasterRequests(context),
      ),
      if (wide)
        IconButton(
          key: const ValueKey('sheet-split-toggle'),
          tooltip: split ? 'Tela única' : 'Dividir tela',
          isSelected: split,
          iconSize: 20,
          padding: EdgeInsets.zero,
          constraints: _constraints,
          style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          icon: Icon(Icons.vertical_split_outlined, color: color),
          onPressed: onToggleSplit,
        ),
    ]);
  }
}

/// Seta de voltar no canto superior esquerdo do cabeçalho (sem a barra do
/// topo enquanto o cabeçalho está visível). Só quando há para onde voltar.
class _HeaderBackButton extends StatelessWidget {
  const _HeaderBackButton();

  @override
  Widget build(BuildContext context) {
    if (!(ModalRoute.of(context)?.canPop ?? false)) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: Transform.translate(
        offset: const Offset(-10, 0),
        child: BackButton(
          key: const ValueKey('sheet-header-back'),
          color: AbyssPalette.of(context).goldLight,
          style: IconButton.styleFrom(visualDensity: VisualDensity.compact, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        ),
      ),
    );
  }
}
