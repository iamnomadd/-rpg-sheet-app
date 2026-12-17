part of 'character_screen.dart';

// Ações e diálogos da ficha: nível, dados do personagem, recursos, atributos, seções, perícias, layout do Em Cena e solicitações de Mestre.
// Movido de character_screen.dart na 1.3.110, sem mudança de comportamento.
mixin _CharacterScreenActions on _CharacterScreenStateBase {
  /// Nível pelo brasão (1.3.97): grava como o editor de dados.
  Future<void> _editLevel() async {
    final state = context.read<AppState>();
    final c = _findCharacter(state);
    if (c == null) return;
    final level = await showSurgeDialog<int>(context: context, builder: (_) => _LevelDialog(initial: c.level));
    if (level == null || !mounted || level == c.level) return;
    c.level = level.clamp(1, 999);
    await state.updateCharacter(c);
    if (mounted) setState(() {});
  }

  Future<void> _editBasic() async {
    final state = context.read<AppState>();
    final c = _findCharacter(state);
    if (c == null) return;

    final name = TextEditingController(text: c.name);
    final player = TextEditingController(text: c.player);
    final originalClassName = c.className;
    final className = TextEditingController(text: c.className);
    final race = TextEditingController(text: c.race);
    final background = TextEditingController(text: c.background);
    final level = TextEditingController(text: c.level.toString());
    final movement = TextEditingController(text: c.movement == null ? '' : formatMeters(c.movement!));

    // 1.3.96: os campos são liberados só quando o diálogo sai de vez (a
    // animação de saída ainda redesenha os campos).
    final result = await showSurgeDialog<bool>(
      context: context,
      builder: (_) => DisposeOnRemoved(
        onRemoved: () {
          name.dispose(); player.dispose(); className.dispose(); race.dispose(); background.dispose(); level.dispose(); movement.dispose();
        },
        // 2.7.0: carta de tarô ([_CharacterBasicDialog]); mesmos campos.
        child: _CharacterBasicDialog(
          name: name,
          player: player,
          className: className,
          race: race,
          background: background,
          level: level,
          movement: movement,
          reduceMotion: state.reduceAnimations,
        ),
      ),
    );

    if (result == true) {
      c.name = name.text.trim().isEmpty ? c.name : name.text.trim();
      c.player = player.text.trim();
      c.className = className.text.trim();
      c.race = race.text.trim();
      c.background = background.text.trim();
      c.level = (int.tryParse(level.text) ?? c.level).clamp(1, 999);
      c.movement = parseMovementInput(movement.text, c.movement);
      final classChanged = originalClassName.trim().toLowerCase() != c.className.trim().toLowerCase();
      final hasTemplate = SkillTreeTemplates.hasTemplate(c.className);
      void generateTree() {
        // 1.3.79: o modelo grava os nós e os ramos (o custo usa os recursos do sistema).
        final systemResources = state.systems.where((s) => s.id == c.systemId).map((s) => s.resources).firstOrNull;
        final generated = SkillTreeTemplates.generate(c.className, resources: systemResources ?? c.resourceValues.keys);
        c.skillTree = generated.nodes;
        final existing = {for (final b in c.skillTreeBranches) b['id']?.toString() ?? ''};
        c.skillTreeBranches.addAll(generated.branches.where((b) => !existing.contains(b['id'])));
        // 1.3.101: o Início das 8 classes já nasce desbloqueado, com a habilidade.
        syncUnlockedTreeAbilities(c);
      }

      if (classChanged) {
        if (c.skillTree.isEmpty) {
          if (hasTemplate) generateTree();
        } else if (skillTreeIsUntouchedTemplate(c)) {
          // 1.3.90: árvore sem uso acompanha a classe, sem perguntar.
          clearSkillTree(c);
          if (hasTemplate) generateTree();
        } else if (mounted && await _confirmTreeChange(c.className, hasTemplate)) {
          // Árvore já usada: só troca/remove se o jogador confirmar.
          clearSkillTree(c);
          if (hasTemplate) generateTree();
        }
      }
      await state.updateCharacter(c);
      if (mounted) setState(() {});
    }
  }

  /// Pergunta se troca (classe com modelo) ou remove (sem modelo) a árvore já
  /// usada. Fechar o diálogo = manter a atual.
  Future<bool> _confirmTreeChange(String className, bool hasTemplate) async {
    final label = SkillTreeTemplates.templateLabelForClass(className) ?? className;
    final answer = await showSurgeDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: Text(hasTemplate ? 'Trocar a árvore de habilidades?' : 'Remover a árvore de habilidades?'),
        content: Text(hasTemplate
            ? 'A árvore atual será substituída pela de $label. O progresso atual será perdido.'
            : '$className não tem árvore pronta. O progresso atual será perdido.'),
        actions: abyssDialogActions([
          OutlinedButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Manter a atual')),
          DangerButton(onPressed: () => Navigator.pop(dialogContext, true), label: hasTemplate ? 'Trocar árvore' : 'Remover árvore', icon: hasTemplate ? const Icon(Icons.swap_horiz) : null),
        ]),
      ),
    );
    return answer == true;
  }

  Future<void> _editResource(Character c, String name) async {
    final state = context.read<AppState>();
    final result = await showResourceQuickAdjust(
      context,
      name: name,
      current: c.resourceValues[name] ?? 0,
      max: c.resourceMaxValues[name] ?? 0,
    );
    if (result == null) return;
    final before = Map<String, int>.from(c.resourceValues);
    _applyResourceValues(c, name, result);
    _resourceDeltas.reportChanges(before, c.resourceValues);
    await state.updateCharacter(c);
    if (mounted) setState(() {});
  }

  Future<void> _changeResource(Character c, String name, int delta) async {
    final state = context.read<AppState>();
    final max = c.resourceMaxValues[name] ?? 0;
    final current = c.resourceValues[name] ?? 0;
    c.resourceValues[name] = applyResourceDelta(current: current, maximum: max, delta: delta);
    _resourceDeltas.report(name, c.resourceValues[name]! - current);
    if (name.toLowerCase() == 'vida') c.hp = c.resourceValues[name]!;
    if (name.toLowerCase() == 'energia') c.energy = c.resourceValues[name]!;
    await state.updateCharacter(c);
    if (mounted) setState(() {});
  }

  Future<void> _editAttribute(Character c, String name) async {
    // 1.3.90: no modo dados, um seletor de pontos (0 ao máximo).
    final system = _findSystem(context.read<AppState>(), c);
    if (system != null && system.attributeDiceMode) {
      final others = attributePointsUsed(system, c.attributes) - attributeDicePoints(system, c.attributes[name] ?? 0);
      final points = await showAttributePointsPicker(context, system, name: name, current: c.attributes[name] ?? 0, otherPoints: others);
      if (points == null || !mounted) return;
      c.attributes[name] = points;
      await context.read<AppState>().updateCharacter(c);
      if (mounted) setState(() {});
      return;
    }
    final controller = TextEditingController(text: (c.attributes[name] ?? 0).toString());
    final result = await showSurgeDialog<int>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: Text('Editar $name'),
        contentPadding: kKeyboardFormDialogPadding,
        content: KeyboardFormContent(child: TextField(controller: controller, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Valor'))),
        actions: abyssDialogActions([
          OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, int.tryParse(controller.text)), child: const Text('Salvar')),
        ]),
      ),
    );
    controller.dispose();
    if (result == null) return;
    c.attributes[name] = result;
    await context.read<AppState>().updateCharacter(c);
    if (mounted) setState(() {});
  }

  Future<void> _editSection(Character c, String name) async {
    final controller = TextEditingController(text: c.sectionNotes[name] ?? '');
    final result = await showSurgeDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: Text(name),
        contentPadding: kKeyboardFormDialogPadding,
        content: KeyboardFormContent(child: TextField(controller: controller, autofocus: true, textCapitalization: TextCapitalization.sentences, minLines: 5, maxLines: 12, decoration: const InputDecoration(hintText: 'Escreva aqui...'))),
        actions: abyssDialogActions([
          OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Salvar')),
        ]),
      ),
    );
    controller.dispose();
    if (result == null) return;
    c.sectionNotes[name] = result;
    await context.read<AppState>().updateCharacter(c);
    if (mounted) setState(() {});
  }

  Future<void> _toggleSkill(Character c, String skill) async {
    if (c.skills.contains(skill)) { c.skills.remove(skill); } else { c.skills.add(skill); }
    await context.read<AppState>().updateCharacter(c);
    if (mounted) setState(() {});
  }

  /// Salva a ordem e os cards escondidos do Em Cena (Personalizar).
  Future<void> _saveGeneralLayout(Character c, List<String> order, List<String> hidden) async {
    c.generalOrder = List<String>.from(order);
    c.hiddenGeneralCards = List<String>.from(hidden);
    await context.read<AppState>().updateCharacter(c);
    if (mounted) setState(() {});
  }

  Future<void> _manageMasterRequests(BuildContext context) async {
    try {
      final session = await CloudService.ensureSession();
      final requests = await CloudService.incomingLinkRequests(session);
      if (!context.mounted) return;
      await showSurgeDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
        actionsOverflowDirection: VerticalDirection.up,
        title: const Text('Solicitações de Mestre'),
        content: SizedBox(width: double.maxFinite, child: requests.isEmpty
          ? const Text('Nenhuma solicitação pendente.')
          : ListView(shrinkWrap: true, children: requests.map((r) => ListTile(
              leading: const Icon(Icons.link),
              title: Text('Campanha ${r['campaign_id']}'),
              subtitle: Text('Código ${r['share_code']}'),
              trailing: Wrap(children: [
                IconButton(tooltip: 'Recusar', icon: const Icon(Icons.close), onPressed: () async { await CloudService.updateLinkStatus(session, '${r['id']}', 'rejected'); if (dialogContext.mounted) Navigator.pop(dialogContext); }),
                IconButton(tooltip: 'Aprovar', icon: const Icon(Icons.check), onPressed: () async { await CloudService.updateLinkStatus(session, '${r['id']}', 'approved'); if (dialogContext.mounted) Navigator.pop(dialogContext); }),
              ]),
            )).toList())),
        actions: abyssDialogActions([OutlinedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fechar'))]),
      ));
    } catch (e) {
      debugPrint('Consultar solicitações falhou: $e');
      if (context.mounted) showGrimorioNotice(context, 'Não foi possível consultar as solicitações. Verifique a conexão.', kind: GrimorioNoticeKind.error);
    }
  }
}
