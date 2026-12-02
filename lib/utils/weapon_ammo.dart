// 1.3.99 — arma de disparo × arma branca: só a de disparo usa munição.

/// Termos (sem acento, minúsculas) de armas de disparo.
const weaponAmmoTerms = <String>[
  'pistola', 'pistolas', 'mosquete', 'arcabuz', 'bacamarte', 'escopeta', 'espingarda', 'rifle', 'revolver',
  'garrucha', 'canhao', 'fuzil', 'carabina', 'arma de fogo', 'arco', 'besta', 'funda', 'zarabatana',
];

const _accents = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n',
};

/// Minúsculas e sem acento.
String _normalize(String value) {
  final lower = value.toLowerCase();
  final out = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    out.write(_accents[char] ?? char);
  }
  return out.toString();
}

final _termPatterns = [
  for (final term in weaponAmmoTerms) RegExp('(^|[^a-z0-9])${RegExp.escape(term)}(\$|[^a-z0-9])'),
];

/// O nome é de uma arma de disparo (usa munição)? Casa por palavra inteira,
/// sem diferenciar maiúsculas e acentos: "Pistola de pederneira" e "Besta
/// pesada" sim; "Sabre" e "Arcoíris" não.
bool weaponUsesAmmo(String name) {
  final normalized = _normalize(name);
  return _termPatterns.any((pattern) => pattern.hasMatch(normalized));
}

/// A arma [name] com os detalhes [details] usa munição? Com 'usesAmmo'
/// gravado (1.3.99), vale ele. Armas antigas sem o campo: usa munição se tiver
/// munição máxima ou estoque vinculado; senão, pelo nome ([weaponUsesAmmo]).
bool itemUsesAmmo(String name, Map<String, dynamic>? details) {
  final saved = details?['usesAmmo'];
  if (saved is bool) return saved;
  final ammoMax = (details?['ammoMax'] as num?)?.toInt() ?? 0;
  final ammoItem = details?['ammoItem']?.toString() ?? '';
  if (ammoMax > 0 || ammoItem.isNotEmpty) return true;
  return weaponUsesAmmo(name);
}
