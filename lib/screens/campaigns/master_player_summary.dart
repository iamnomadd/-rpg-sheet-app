part of 'campaigns_screen.dart';

// 2.15.0 — resumo só leitura do jogador vinculado, no estilo do cartão de
// compartilhar (character_share_pages): nível, classe, recursos, condições e
// as habilidades iniciais da classe. Substitui "Atualizar ficha…" e "Enviar
// ao jogador": o Mestre não grava mais na ficha do jogador por aqui.

/// Personagem do snapshot de um vínculo (null quando ainda não sincronizou
/// ou o snapshot não é lido).
Character? playerSummaryCharacter(Map snapshot) {
  if (snapshot.isEmpty) return null;
  try {
    return Character.fromJson(Map<String, dynamic>.from(snapshot));
  } catch (_) {
    return null;
  }
}

extension _MasterPlayerSummary on _MasterScreenState {
  /// Toque no card da HUD.
  Future<void> _showPlayerSummary(BuildContext context, Map<String, dynamic> link) async {
    final snap = link['snapshot'] is Map ? link['snapshot'] as Map : const {};
    final character = playerSummaryCharacter(snap);
    if (character == null) {
      showGrimorioNotice(context, 'Ficha vinculada ainda não foi sincronizada.', kind: GrimorioNoticeKind.warning);
      return;
    }
    await _openPlayerSummary(context, character, conditionsFromRaw(snap['conditions']));
  }

  /// Toque num jogador da iniciativa (aba Sessão): ficha local ou snapshot
  /// do vínculo, com as condições que a sessão mostra.
  Future<void> _showCombatPlayer(BuildContext context, Campaign c, Map<String, dynamic> participant) async {
    final state = context.read<AppState>();
    final id = '${participant['id']}';
    Character? character = state.characters.where((ch) => ch.id == id).firstOrNull;
    if (character == null) {
      for (final link in c.linkedCharacters) {
        final raw = link['snapshot'];
        if (raw is Map && '${raw['id']}' == id) {
          character = playerSummaryCharacter(raw);
          break;
        }
      }
    }
    if (character == null) {
      showGrimorioNotice(context, 'Ficha vinculada ainda não foi sincronizada.', kind: GrimorioNoticeKind.warning);
      return;
    }
    await _openPlayerSummary(context, character, _participantConditions(state, c, participant));
  }

  Future<void> _openPlayerSummary(BuildContext context, Character character, List<String> conditions) {
    final system = context.read<AppState>().systems.where((s) => s.id == character.systemId).firstOrNull;
    return showSurgeDialog<void>(
      context: context,
      builder: (_) => _PlayerSummaryDialog(character: character, system: system, conditions: conditions),
    );
  }
}

class _PlayerSummaryDialog extends StatelessWidget {
  final Character character;
  final RpgSystem? system;
  final List<String> conditions;

  const _PlayerSummaryDialog({required this.character, required this.system, required this.conditions});

  @override
  Widget build(BuildContext context) {
    final p = AbyssPalette.of(context);
    final theme = Theme.of(context);
    final c = character;
    final resources = system != null && system!.resources.isNotEmpty ? [...system!.resources] : [...c.resourceValues.keys];
    final subtitleSystem = system ?? RpgSystem(id: '', name: '', resources: resources);
    final start = shareCardAbilities(c).where((a) => a.kind == ShareAbilityKind.start).toList();
    final section = theme.textTheme.labelMedium?.copyWith(color: p.goldLight, letterSpacing: 1.2, fontWeight: FontWeight.w600);
    final secondary = theme.textTheme.bodySmall?.copyWith(color: p.creamMuted);
    final portrait = playerHudPortrait(c.toJson());
    return Dialog(
      key: const ValueKey('player-summary'),
      backgroundColor: p.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: p.goldLine)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 640),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: p.raised,
                    foregroundImage: portrait == null ? null : MemoryImage(portrait),
                    child: Icon(Icons.person, color: p.goldLight),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.name.isEmpty ? 'Personagem' : c.name,
                          key: const ValueKey('player-summary-name'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w500, color: p.cream)),
                      Text(shareCardSubtitle(c, subtitleSystem), key: const ValueKey('player-summary-subtitle'), maxLines: 1, overflow: TextOverflow.ellipsis, style: secondary),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                Text('RECURSOS', style: section),
                const SizedBox(height: 6),
                if (resources.isEmpty) Text('Sem recursos', style: secondary),
                for (final name in resources)
                  Padding(
                    key: ValueKey('player-summary-resource-$name'),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium)),
                        Text('${c.resourceValues[name] ?? 0} / ${c.resourceMaxValues[name] ?? 0}', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      ]),
                      const SizedBox(height: 3),
                      AbyssResourceBar(
                        value: (c.resourceMaxValues[name] ?? 0) <= 0 ? 0 : ((c.resourceValues[name] ?? 0) / c.resourceMaxValues[name]!).clamp(0.0, 1.0),
                        secondary: name.toLowerCase() != 'vida',
                        colors: abyssResourceBarColors(name),
                      ),
                    ]),
                  ),
                const SizedBox(height: 14),
                Text('CONDIÇÕES', style: section),
                const SizedBox(height: 6),
                if (conditions.isEmpty)
                  Text('Nenhuma condição', style: secondary)
                else
                  Wrap(spacing: 10, runSpacing: 6, children: [
                    for (final name in conditions)
                      Row(key: ValueKey('player-summary-condition-$name'), mainAxisSize: MainAxisSize.min, children: [
                        ConditionIcon(name, size: 16, color: conditionPresetFor(name)?.positive == true ? p.goldLight : p.cream),
                        const SizedBox(width: 4),
                        Text(name, style: theme.textTheme.bodyMedium),
                      ]),
                  ]),
                const SizedBox(height: 14),
                Text('HABILIDADES INICIAIS', style: section),
                const SizedBox(height: 6),
                if (start.isEmpty) Text('Nenhuma habilidade inicial', style: secondary),
                for (final a in start)
                  Padding(
                    key: ValueKey('player-summary-ability-${a.name}'),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      if (a.detail.isNotEmpty) Text(a.detail, style: secondary),
                      if (a.description != null) Text(a.description!, style: secondary, maxLines: 3, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Fechar')),
            ),
          ),
        ]),
      ),
    );
  }
}
