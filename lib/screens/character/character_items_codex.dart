part of 'character_screen.dart';

// 2.10.0 — Codex das abas Inventário e Habilidades, na carta de tarô (como o
// Codex de Seções): abertura, caixas com as linhas de ajuda e uma faixa
// lateral (exemplo ou nota). Os nomes dos recursos vêm do sistema da ficha.

/// Nome do recurso de vida do sistema ("Vida", "PV"...) ou null.
String? itemsCodexLifeResource(List<String> resources) {
  for (final name in resources) {
    if (isLifeResourceKey(name)) return name;
  }
  return null;
}

/// Até dois recursos para os exemplos: primeiro os que não são vida.
List<String> itemsCodexExampleResources(List<String> resources) {
  final unique = <String>[];
  for (final name in resources) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty && !unique.contains(trimmed)) unique.add(trimmed);
  }
  return [...unique.where((r) => !isLifeResourceKey(r)), ...unique.where(isLifeResourceKey)].take(2).toList();
}

/// Linha "Custo e recurso" do Codex das Habilidades: "como 1 X ou 2 Y" com
/// os recursos da ficha; com um só, "como 1 X"; sem recursos, "quanto gasta
/// e de qual recurso".
String abilityCodexCostLine(List<String> resources) {
  final picked = itemsCodexExampleResources(resources);
  return switch (picked.length) {
    0 => 'Custo e recurso: quanto gasta e de qual recurso.',
    1 => 'Custo e recurso: quanto gasta e de onde sai, como 1 ${picked[0]}.',
    _ => 'Custo e recurso: quanto gasta e de onde sai, como 1 ${picked[0]} ou 2 ${picked[1]}.',
  };
}

/// Linha "Usar" do Codex do Inventário (o nome do recurso de vida da ficha
/// no lugar de "PV", quando existe).
String inventoryCodexUseLine(List<String> resources) =>
    'Usar gasta 1 unidade e aplica o efeito, como recuperar ${itemsCodexLifeResource(resources) ?? 'PV'}.';

const inventoryCodexOpening = 'Tudo o que o personagem carrega: armas, munição, consumíveis e equipamentos.';
const inventoryCodexAdd = [
  'Toque no + ao lado da busca. Dê um nome, escolha a categoria e a quantidade.',
  'Item repetido? Em vez de criar outro, aumente a quantidade do que já existe.',
  // O toque no item abre direto o editor (não há lápis na linha).
  'Para editar, toque no item.',
];
const inventoryCodexWeapons = [
  // "Atacar" gasta a munição; o dano da arma aparece no card (o app não
  // rola o dano ao atacar).
  'Atacar mostra o dano da arma no card. Se ela usa munição, cada ataque gasta 1.',
  'Estoque vinculado: ligue a arma a um item do inventário, como "Balas". A recarga puxa desse estoque.',
  'Recarregar enche a arma até o máximo com o que tiver no estoque. Sem vínculo, a recarga é livre.',
];
const inventoryCodexExample = 'Exemplo: pistola com munição 2/6 e 10 balas no estoque. Ao recarregar, a pistola fica com 6/6 e o estoque com 6 balas.';
const inventoryCodexShortcutsTail = [
  '★ Fixar: o item aparece no Em Cena, pronto para usar na hora.',
  'Filtros e busca separam por categoria quando a mochila enche.',
];

const abilitiesCodexOpening = 'Magias, técnicas e habilidades do personagem, criadas aqui ou desbloqueadas na árvore.';
const abilitiesCodexAddFirst = 'Toque no + ao lado da busca. Dê um nome, escolha a categoria e escreva a descrição.';
const abilitiesCodexDuration = 'Duração: instantânea, ou por turnos, informando quantos.';
const abilitiesCodexTree = 'Da árvore: ao desbloquear um nó marcado para entrar nas Habilidades, ela aparece aqui sozinha. Ela acompanha o nó: se o nó sobe de nível ou é editado, a habilidade muda junto; se ele volta a ser bloqueado, ela sai.';
const abilitiesCodexUse = [
  'Usar desconta o custo do recurso. Se faltar recurso, o app avisa e não gasta nada.',
  '★ Fixar: a habilidade aparece no Em Cena.',
  // A carta de detalhes abre pelos cards do Em Cena (na aba Habilidades o
  // toque abre o editor).
  'No Em Cena, toque no card para ver a carta com todos os detalhes.',
];
const abilitiesCodexTreeNote = 'Para desbloquear ou aprimorar habilidades da árvore, use a aba Árvore, que tem o Codex dela.';

/// Abre o Codex do Inventário ([ability] falso) ou das Habilidades.
Future<void> _showItemsCodex(BuildContext context, {required bool ability, required Character character, required RpgSystem system}) {
  final resources = system.resources;
  final tree = characterTabApplies('skillTree', character, system);
  final prefix = ability ? 'abilities' : 'inventory';
  Widget lines(String id, List<String> texts) => CodexBox(
        key: ValueKey('$prefix-codex-$id'),
        title: switch (id) {
          'add' => 'COMO ADICIONAR',
          'weapons' => 'ARMAS E MUNIÇÃO',
          'consumables' => 'CONSUMÍVEIS E ATALHOS',
          _ => 'NA HORA DE USAR',
        },
        rows: [for (final (i, text) in texts.indexed) Text(text, key: ValueKey('$prefix-codex-$id-$i'))],
      );
  final children = ability
      ? <Widget>[
          const Text(abilitiesCodexOpening, key: ValueKey('abilities-codex-opening')),
          const SizedBox(height: 14),
          lines('add', [
            abilitiesCodexAddFirst,
            abilityCodexCostLine(resources),
            abilitiesCodexDuration,
            if (tree) abilitiesCodexTree,
          ]),
          const SizedBox(height: 14),
          lines('use', abilitiesCodexUse),
          if (tree) ...[
            const SizedBox(height: 14),
            const DetailDescription(key: ValueKey('abilities-codex-note'), child: Text(abilitiesCodexTreeNote)),
          ],
        ]
      : <Widget>[
          const Text(inventoryCodexOpening, key: ValueKey('inventory-codex-opening')),
          const SizedBox(height: 14),
          lines('add', inventoryCodexAdd),
          const SizedBox(height: 14),
          lines('weapons', inventoryCodexWeapons),
          const SizedBox(height: 10),
          const DetailDescription(key: ValueKey('inventory-codex-example'), child: Text(inventoryCodexExample)),
          const SizedBox(height: 14),
          lines('consumables', [inventoryCodexUseLine(resources), ...inventoryCodexShortcutsTail]),
        ];
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => TarotDialog(
      key: ValueKey('$prefix-codex-dialog'),
      reduceMotion: context.read<AppState>().reduceAnimations,
      card: TarotCard(
        seal: ability ? TarotSeal.bolt : TarotSeal.backpack,
        title: ability ? 'Codex · Habilidades' : 'Codex · Inventário',
        children: [
          Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ],
      ),
    ),
  );
}
