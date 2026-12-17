import 'package:flutter/material.dart';
import '../../widgets/abyss_dropdown.dart';
import 'package:provider/provider.dart';

import '../../app/abyss_art_icon.dart';
import '../../app/abyss_attribute_art.dart';
import '../../app/abyss_resource_art.dart';
import '../../app/abyss_tab_art.dart';
import '../../app/abyss_theme.dart';
import '../../app/condition_presets.dart';
import '../../models/campaign.dart';
import '../../models/character.dart';
import '../../services/app_state.dart';
import '../../services/app_state_select.dart';
import '../../utils/resource_math.dart';
import '../../utils/action_art.dart';
import '../character/resource_quick_adjust.dart';
import 'initiative_tools.dart';
import '../../widgets/attribute_dice.dart';
import '../../widgets/card_spacing.dart';
import '../../widgets/dispose_on_removed.dart';
import '../../app/wide_layout.dart';
import '../../widgets/grimorio_notice.dart';
import '../../widgets/danger_button.dart';
import '../../widgets/short_buttons.dart';
import '../../widgets/keyboard_form.dart';
import '../../widgets/lazy_list.dart';
import '../../widgets/surge_dialog.dart';

part 'npc_sheet_summary.dart';
part 'npc_sheet_tabs.dart';
part 'npc_sheet_dialogs.dart';

class NpcSheetScreen extends StatefulWidget {
  final String campaignId;
  final String npcId;
  const NpcSheetScreen(
      {super.key, required this.campaignId, required this.npcId});

  @override
  State<NpcSheetScreen> createState() => _NpcSheetScreenState();
}

class _NpcSheetScreenState extends State<NpcSheetScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 6, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Campaign? _campaign(AppState state) {
    final matches = state.campaigns.where((c) => c.id == widget.campaignId);
    return matches.isEmpty ? null : matches.first;
  }

  Map<String, dynamic>? _npc(Campaign c) {
    final matches = c.npcSheets.where((n) => '${n['id']}' == widget.npcId);
    return matches.isEmpty ? null : matches.first;
  }

  Character? _sheet(Map<String, dynamic> npc) {
    final raw = npc['sheet'];
    if (raw is! Map) return null;
    return Character.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<void> _save(
      Campaign campaign, Map<String, dynamic> npc, Character sheet) async {
    npc['name'] = sheet.name;
    npc['sheet'] = sheet.toJson();
    await context.read<AppState>().updateCampaign(campaign);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // 2.9.0: observa só os dados do app (ver app_state_select.dart).
    final state = context.watchAppData();
    final campaign = _campaign(state);
    if (campaign == null) {
      return const Scaffold(
          body: Center(child: Text('Campanha não encontrada.')));
    }
    final npc = _npc(campaign);
    if (npc == null) {
      return const Scaffold(body: Center(child: Text('NPC não encontrado.')));
    }
    final sheet = _sheet(npc);
    if (sheet == null) {
      return const Scaffold(
          body: Center(child: Text('Ficha do NPC inválida.')));
    }
    final kind = '${npc['kind'] ?? 'NPC'}';

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(sheet.name),
          Text(kind, style: Theme.of(context).textTheme.labelSmall),
        ]),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          // 1.3.86: as mesmas ilustrações das abas da ficha do jogador.
          tabs: [
            for (final (i, (label, role, icon)) in <(String, String, IconData)>[
              ('Resumo', 'general', Icons.dashboard_outlined),
              ('Status', 'attributesResources', Icons.favorite_outline),
              ('Ações', 'actions', Icons.sports_martial_arts_outlined),
              ('Habilidades', 'abilities', Icons.auto_awesome_outlined),
              ('Inventário', 'inventory', Icons.inventory_2_outlined),
              ('Notas', 'sections', Icons.notes_outlined),
            ].indexed)
              Tab(
                  icon: AbyssTabBarArt(
                      controller: _tabs,
                      index: i,
                      path: abyssTabArt(role)!,
                      id: role,
                      fallbackIcon: icon),
                  text: label),
          ],
        ),
      ),
      body: CenteredContent(child: TabBarView(
        controller: _tabs,
        children: [
          _summary(campaign, npc, sheet),
          _status(campaign, npc, sheet),
          _actions(campaign, npc, sheet),
          _stringList(campaign, npc, sheet,
              title: 'Habilidades',
              items: sheet.abilities,
              descriptions: sheet.abilityDescriptions),
          _stringList(campaign, npc, sheet,
              title: 'Inventário',
              items: sheet.inventory,
              descriptions: sheet.inventoryDescriptions),
          _notes(campaign, npc, sheet),
        ],
      )),
    );
  }

  /// Nome para comparar repetidos (sem maiúsculas/minúsculas e espaços nas pontas).
  static String _normName(String value) => value.trim().toLowerCase();

  Future<void> _addAction(
          Campaign campaign, Map<String, dynamic> npc, Character sheet,
          {required bool weapon}) async =>
      _editAction(campaign, npc, sheet, '', weapon: weapon);
  Future<void> _editAction(Campaign campaign, Map<String, dynamic> npc,
      Character sheet, String oldName,
      {required bool weapon}) async {
    final details = weapon ? sheet.inventoryDetails : sheet.abilityDetails;
    final descriptions =
        weapon ? sheet.inventoryDescriptions : sheet.abilityDescriptions;
    final items = weapon ? sheet.inventory : sheet.abilities;
    final raw = details[oldName] ?? <String, dynamic>{};
    final name = TextEditingController(text: oldName);
    final damage = TextEditingController(text: '${raw['damage'] ?? ''}');
    final desc = TextEditingController(text: descriptions[oldName] ?? '');
    // Valida antes de fechar: nome vazio ou repetido na mesma lista.
    String? nameError;
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (d) => DisposeOnRemoved(
            onRemoved: () {
              name.dispose();
              damage.dispose();
              desc.dispose();
            },
            child: StatefulBuilder(
                builder: (_, setD) => AlertDialog(
                        actionsOverflowDirection: VerticalDirection.up,
                        title:
                            Text(oldName.isEmpty ? 'Nova ação' : 'Editar ação'),
                        contentPadding: kKeyboardFormDialogPadding,
                        content:
                            KeyboardFormContent(child: Column(mainAxisSize: MainAxisSize.min, children: [
                          TextField(
                              controller: name,
                              decoration: InputDecoration(
                                  labelText: 'Nome',
                                  errorText: nameError,
                                  errorMaxLines: 3),
                              onChanged: (_) {
                                if (nameError != null) {
                                  setD(() => nameError = null);
                                }
                              }),
                          TextField(
                              controller: damage,
                              decoration: const InputDecoration(
                                  labelText: 'Dano (ex.: 1d8+3)')),
                          TextField(
                              controller: desc,
                              minLines: 3,
                              maxLines: 4,
                              decoration:
                                  const InputDecoration(labelText: 'Descrição'))
                        ])),
                        actions: abyssDialogActions([
                          OutlinedButton(
                              onPressed: () => Navigator.pop(d, false),
                              child: const Text('Cancelar')),
                          FilledButton(
                              onPressed: () {
                                final n = name.text.trim();
                                if (n.isEmpty) {
                                  setD(() => nameError = 'Dê um nome.');
                                  return;
                                }
                                final own = oldName.isNotEmpty &&
                                    _normName(n) == _normName(oldName);
                                if (!own &&
                                    items.any(
                                        (i) => _normName(i) == _normName(n))) {
                                  setD(() => nameError =
                                      'Já existe um item com esse nome. Use outro nome.');
                                  return;
                                }
                                Navigator.pop(d, true);
                              },
                              child: const Text('Salvar'))
                        ])))));
    // Lidos antes de o diálogo sair da árvore (os campos são liberados depois).
    final n = name.text.trim();
    final damageText = damage.text.trim();
    final descText = desc.text.trim();
    if (ok != true || n.isEmpty) return;
    if (oldName.isNotEmpty && oldName != n) {
      items.remove(oldName);
      details.remove(oldName);
      descriptions.remove(oldName);
    }
    if (!items.contains(n)) items.add(n);
    details[n] = {...raw, 'damage': damageText};
    descriptions[n] = descText;
    await _save(campaign, npc, sheet);
  }

  Future<void> _addSimpleItem(
          Campaign campaign,
          Map<String, dynamic> npc,
          Character sheet,
          String title,
          List<String> items,
          Map<String, String> descriptions) async =>
      _editSimpleItem(campaign, npc, sheet, '', items, descriptions);
  Future<void> _editSimpleItem(
      Campaign campaign,
      Map<String, dynamic> npc,
      Character sheet,
      String oldName,
      List<String> items,
      Map<String, String> descriptions) async {
    // Valida antes de fechar: nome vazio ou repetido na mesma lista.
    String? nameError;
    final name = TextEditingController(text: oldName);
    final desc = TextEditingController(text: descriptions[oldName] ?? '');
    final ok = await showSurgeDialog<bool>(
        context: context,
        builder: (d) => DisposeOnRemoved(
            onRemoved: () {
              name.dispose();
              desc.dispose();
            },
            child: StatefulBuilder(
                builder: (_, setD) => AlertDialog(
                        actionsOverflowDirection: VerticalDirection.up,
                        title: Text(oldName.isEmpty ? 'Adicionar' : 'Editar'),
                        contentPadding: kKeyboardFormDialogPadding,
                        content:
                            KeyboardFormContent(child: Column(mainAxisSize: MainAxisSize.min, children: [
                          TextField(
                              controller: name,
                              decoration: InputDecoration(
                                  labelText: 'Nome',
                                  errorText: nameError,
                                  errorMaxLines: 3),
                              onChanged: (_) {
                                if (nameError != null) {
                                  setD(() => nameError = null);
                                }
                              }),
                          TextField(
                              controller: desc,
                              minLines: 3,
                              maxLines: 4,
                              decoration:
                                  const InputDecoration(labelText: 'Descrição'))
                        ])),
                        actions: abyssDialogActions([
                          OutlinedButton(
                              onPressed: () => Navigator.pop(d, false),
                              child: const Text('Cancelar')),
                          FilledButton(
                              onPressed: () {
                                final n = name.text.trim();
                                if (n.isEmpty) {
                                  setD(() => nameError = 'Dê um nome.');
                                  return;
                                }
                                final own = oldName.isNotEmpty &&
                                    _normName(n) == _normName(oldName);
                                if (!own &&
                                    items.any(
                                        (i) => _normName(i) == _normName(n))) {
                                  setD(() => nameError =
                                      'Já existe um item com esse nome. Use outro nome.');
                                  return;
                                }
                                Navigator.pop(d, true);
                              },
                              child: const Text('Salvar'))
                        ])))));
    // Lidos antes de o diálogo sair da árvore (os campos são liberados depois).
    final n = name.text.trim();
    final descText = desc.text.trim();
    if (ok != true || n.isEmpty) return;
    if (oldName.isNotEmpty && oldName != n) {
      items.remove(oldName);
      descriptions.remove(oldName);
    }
    if (!items.contains(n)) items.add(n);
    descriptions[n] = descText;
    await _save(campaign, npc, sheet);
  }
}
