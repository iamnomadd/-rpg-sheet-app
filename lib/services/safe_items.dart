// 1.3.95 — leitura item por item das listas de fichas, sistemas e campanhas
// (dados salvos, backup da nuvem e arquivos importados). Um item num formato
// inesperado é pulado sem derrubar os outros; quem chama decide o que fazer
// com os itens pulados (guardar uma cópia, contar e avisar).

/// Resultado da leitura: os itens lidos e os itens originais que não puderam
/// ser lidos (como vieram, para guardar uma cópia).
class DecodedItems<T> {
  final List<T> items;
  final List<Object?> skipped;

  const DecodedItems(this.items, this.skipped);
}

/// Lê cada item de [raw] com [parse]. Itens que não são um mapa, ou cujo
/// [parse] lança erro, vão para [DecodedItems.skipped]. [raw] que não é uma
/// lista (ou nulo) não tem itens.
DecodedItems<T> decodeItems<T>(Object? raw, T Function(Map<String, dynamic> json) parse) {
  final items = <T>[];
  final skipped = <Object?>[];
  if (raw is! List) return DecodedItems(items, skipped);
  for (final entry in raw) {
    if (entry is Map) {
      try {
        items.add(parse(Map<String, dynamic>.from(entry)));
        continue;
      } catch (_) {
        // Formato inesperado: pula o item.
      }
    }
    skipped.add(entry);
  }
  return DecodedItems(items, skipped);
}

/// Rótulo de cada lista de dados (chave salva / do backup).
const dataListLabels = <String, String>{
  'characters': 'Fichas',
  'systems': 'Sistemas',
  'campaigns': 'Campanhas',
};

/// O que não pôde ser lido ao abrir os dados salvos (ver AppState.loadWarning).
class LoadWarning {
  /// Itens pulados por lista ('characters', 'systems', 'campaigns').
  final Map<String, int> skipped;

  /// Listas cujo texto salvo inteiro não pôde ser lido.
  final Set<String> unreadableLists;

  /// Chaves onde as cópias foram guardadas.
  final Set<String> backupKeys;

  /// Listas que não serão gravadas nesta sessão (a cópia não pôde ser
  /// guardada; gravar apagaria os dados originais).
  final Set<String> saveBlocked;

  /// Erros inesperados (texto técnico, só para os detalhes).
  final List<String> errors;

  LoadWarning({
    Map<String, int>? skipped,
    Set<String>? unreadableLists,
    Set<String>? backupKeys,
    Set<String>? saveBlocked,
    List<String>? errors,
  })  : skipped = skipped ?? {},
        unreadableLists = unreadableLists ?? {},
        backupKeys = backupKeys ?? {},
        saveBlocked = saveBlocked ?? {},
        errors = errors ?? [];

  bool get isEmpty => skipped.isEmpty && unreadableLists.isEmpty && errors.isEmpty && saveBlocked.isEmpty;

  /// Linhas do "Detalhes": quantos itens de cada tipo foram pulados.
  List<String> get detailLines => [
        for (final entry in dataListLabels.entries) ...[
          if (unreadableLists.contains(entry.key))
            '${entry.value}: o texto salvo não pôde ser lido (nenhum item carregado).'
          else if ((skipped[entry.key] ?? 0) > 0)
            '${entry.value}: ${skipped[entry.key]} ${skipped[entry.key] == 1 ? 'item pulado' : 'itens pulados'}.',
        ],
        if (errors.isNotEmpty) 'Erro inesperado ao abrir: ${errors.join('; ')}',
      ];
}
