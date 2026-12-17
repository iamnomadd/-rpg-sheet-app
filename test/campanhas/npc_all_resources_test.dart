import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/screens/character/character_screen.dart';
import 'package:rpg_sheet_app/screens/character/resource_quick_adjust.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // 2.16.0: npcSecondaryResourceNames saiu (sem uso); os recursos extras do
  // NPC agora vêm de sheetResourceNames (test/tema/visual_2_16_0_test.dart).
  testWidgets('ficha do NPC mostra todos os recursos do sistema e tocar abre o diálogo', (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'auto_sync': false});
    final state = AppState();
    state.systems.insert(0, RpgSystem(id: 'sys', name: 'Sistema', resources: ['Vida', 'PV temporarios', 'Energia']));
    final npc = Character.fromJson(Character(
      id: 'o1',
      name: 'Orc',
      systemId: 'sys',
      resourceValues: {'Vida': 8, 'PV temporarios': 2, 'Energia': 4},
      resourceMaxValues: {'Vida': 10, 'PV temporarios': 5, 'Energia': 6},
    ).toJson());
    state.campaigns.add(Campaign(id: 'c1', name: 'Mesa', npcSheets: [
      {'id': 'o1', 'name': 'Orc', 'kind': 'NPC', 'sheet': npc.toJson()},
    ]));
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(home: CharacterScreen.npc(campaignId: 'c1', npcId: 'o1')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('PV temporarios'), findsOneWidget);
    expect(find.text('2 / 5'), findsOneWidget);
    expect(find.text('Energia'), findsOneWidget);
    expect(find.text('4 / 6'), findsOneWidget);
    expect(find.text('8 / 10'), findsOneWidget);

    await tester.tap(find.byWidgetPredicate((w) => w is ResourceBarTapTarget && w.label == 'PV temporarios'));
    await tester.pumpAndSettle();
    // 2.15.0: o NPC abre na ficha do jogador; tocar abre o ajuste rápido.
    expect(find.widgetWithText(TextField, 'Quantidade'), findsOneWidget);
    // Fecha a tela sem passar pelo descarte dos campos do diálogo (bug antigo,
    // fora do escopo deste PR).
    await tester.pumpWidget(const SizedBox());
  });
}
