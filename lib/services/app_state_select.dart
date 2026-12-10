// 2.9.0 — "select" das telas que mostram os dados do app (fichas, sistemas e
// campanhas), no lugar do `context.watch<AppState>()`. A tela reconstrói
// quando os dados mudam (as listas trocadas no carregamento/restauração ou
// uma gravação: [AppState.dataRevision], já que os objetos mudam no lugar) e
// não com os outros avisos do AppState (status da sincronização, falha de
// gravação, preferências que a tela não usa).
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../models/campaign.dart';
import '../models/character.dart';
import '../models/rpg_system.dart';
import 'app_state.dart';

/// Chave dos dados: as 3 listas (identidade), a revisão das gravações e o
/// "carregado".
typedef AppDataKey = (List<Character>, List<RpgSystem>, List<Campaign>, int, bool);

/// A chave dos dados de [s] (compare com ==).
AppDataKey appDataKey(AppState s) => (s.characters, s.systems, s.campaigns, s.dataRevision, s.loaded);

extension AppStateDataWatch on BuildContext {
  /// Observa só os dados do app ([appDataKey]) e devolve o AppState (sem
  /// observar o resto). Para observar também outros campos, use
  /// `select` com um registro que inclua [appDataKey].
  AppState watchAppData() {
    select<AppState, AppDataKey>(appDataKey);
    return read<AppState>();
  }
}
