// 2.0.8 — resumo dos ramos da árvore para o Códice. O ramo pode ter um
// 'description' salvo (opcional); sem ele, um texto padrão pelo nome do ramo
// (sem acento e sem maiúsculas). Outro nome sem descrição: sem resumo.

/// Resumos padrão pelo nome do ramo (já sem acento e em minúsculas).
const branchDefaultDescriptions = <String, String>{
  'ataque': 'Combate direto e força bruta. Causar dano, derrubar e pressionar o inimigo.',
  'defesa': 'Resistir e proteger. Aguentar golpes, reduzir dano e cobrir os aliados.',
  'utilidade': 'Apoio e controle. Ajudar o grupo, atrapalhar inimigos e resolver situações fora do combate.',
};

/// Nome sem acento, em minúsculas e sem espaços nas pontas.
String branchNameKey(String name) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final out = StringBuffer();
  for (final ch in name.trim().toLowerCase().split('')) {
    final i = from.indexOf(ch);
    out.write(i < 0 ? ch : to[i]);
  }
  return out.toString();
}

/// Resumo do ramo: o 'description' salvo; sem ele, o padrão pelo nome
/// (Ataque, Defesa, Utilidade); senão, null (só nome e cor).
String? branchDescription(Map<String, dynamic> branch) {
  final saved = (branch['description']?.toString() ?? '').trim();
  if (saved.isNotEmpty) return saved;
  return branchDefaultDescriptions[branchNameKey(branch['name']?.toString() ?? '')];
}
