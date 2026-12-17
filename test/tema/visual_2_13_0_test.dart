// 2.13.0+234 — Feérico no lugar do Gelo (id 'ice' mantido), título "Codex"
// nos Codex de Inventário e Habilidades e remoção das telas antigas de
// campanha (CampaignsScreen e CampaignDetailScreen) e do resumo de campanha.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_sheet_app/app/abyss_theme.dart';
import 'package:rpg_sheet_app/app/theme.dart';
import 'package:rpg_sheet_app/models/campaign.dart';
import 'package:rpg_sheet_app/models/character.dart';
import 'package:rpg_sheet_app/models/rpg_system.dart';
import 'package:rpg_sheet_app/services/app_state.dart';
import 'package:rpg_sheet_app/services/rpg_file_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _luminance(Color c) {
  double ch(double v) => v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return ((la > lb ? la : lb) + .05) / ((la > lb ? lb : la) + .05);
}

class _FakePicker extends FilePicker {
  final List<int> bytes;
  _FakePicker(this.bytes);

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async =>
      FilePickerResult([PlatformFile(name: 'mesa.rpg', size: bytes.length, bytes: Uint8List.fromList(bytes))]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('1) Feérico no lugar do Gelo', () {
    test("id 'ice' mantido, na mesma posição; nenhum id novo", () {
      expect(appThemes.map((t) => t.id).toList(), ['classic', 'parchment', 'medieval', 'arcane', 'vampire', 'forest', 'ocean', 'cyberpunk', 'infernal', 'ice', 'abyss']);
      expect(abyssPalettes.keys.toSet(), appThemes.map((t) => t.id).toSet());
      expect(themePreset('ice').id, 'ice');
    });

    test('preset: nome, descrição, seed, fundo, card e ícone', () {
      final t = themePreset('ice');
      expect(t.name, 'Feérico');
      expect(t.description, 'Magenta-orquídea sobre ameixa escura, com o encanto das fadas.');
      expect(t.seed, const Color(0xFFD65DB1));
      expect(t.background, const Color(0xFF0C080B));
      expect(t.card, const Color(0xFF1C121A));
      expect(t.icon, Icons.local_florist);
      expect(appThemes.where((o) => o.id != 'ice').map((o) => o.icon), isNot(contains(Icons.local_florist)));
    });

    test('paleta do pedido; alerta vermelho padrão; overlay pela regra', () {
      final p = abyssPaletteFor('ice');
      expect(p.gold, const Color(0xFFD65DB1));
      expect(p.goldLight, const Color(0xFFF0A6D8));
      expect(p.goldDim, const Color(0xFF5A2350));
      expect(p.cream, const Color(0xFFF5E8F0));
      expect(p.creamMuted, const Color(0xFFB8A3B2));
      expect(p.backgroundTop, const Color(0xFF0C080B));
      expect(p.backgroundMiddle, const Color(0xFF110B10));
      expect(p.backgroundBottom, const Color(0xFF160E15));
      expect(p.bar, const Color(0xFF0A0609));
      expect(p.card, const Color(0xFF1C121A));
      expect(p.raised, const Color(0xFF241722));
      expect(p.track, const Color(0xFF0D080C));
      expect(p.smoke, const Color(0xFF5E2552));
      expect(p.danger, kAlertRed);
      expect(kAlertRed, const Color(0xFFE24B4A));
      final exact = Color.alphaBlend(Colors.black.withValues(alpha: .25), Color.alphaBlend(p.gold.withValues(alpha: .03), p.card));
      for (final (a, b) in [(p.overlay.r, exact.r), (p.overlay.g, exact.g), (p.overlay.b, exact.b)]) {
        expect((a - b).abs(), lessThanOrEqualTo(1 / 255 + 1e-6));
      }
      expect(buildTheme('ice').colorScheme.primary, const Color(0xFFD65DB1));
    });

    test('contraste ≥ 4,5:1 (cream, creamMuted, goldLight, gold e alerta) sobre card e overlay, com e sem Fundo OLED', () {
      for (final oled in [false, true]) {
        final base = abyssPaletteFor('ice');
        final p = oled ? base.oled() : base;
        for (final (name, fg) in [('cream', p.cream), ('creamMuted', p.creamMuted), ('goldLight', p.goldLight), ('gold', p.gold), ('alerta', p.danger)]) {
          for (final (bgName, bg) in [('card', p.card), ('overlay', p.overlay), if (oled) ('fundo OLED', p.backgroundTop)]) {
            expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: '$name sobre $bgName (OLED $oled)');
          }
        }
      }
    });

    test('ícones florais no lugar dos de gelo; menu principal sem repetir ícones de outros temas', () {
      const roles = ['general', 'attributes', 'attributesResources', 'actions', 'skills', 'resources', 'sections', 'extras', 'inventory', 'abilities', 'skillTree'];
      for (final role in roles) {
        expect(themedIcon('ice', role), isNot(anyOf(Icons.ac_unit, Icons.severe_cold)), reason: role);
      }
      expect(themedIcon('ice', 'general'), Icons.local_florist);
      const mainRoles = ['characters', 'systems', 'tree', 'campaigns', 'settings'];
      final others = <IconData>{
        for (final t in appThemes.where((t) => t.id != 'ice'))
          for (final role in [...mainRoles, 'dice']) themedMainIcon(t.id, role),
      };
      for (final role in mainRoles) {
        final icon = themedMainIcon('ice', role);
        expect(icon, isNot(anyOf(Icons.ac_unit, Icons.severe_cold)), reason: role);
        expect(others, isNot(contains(icon)), reason: role);
      }
      expect(mainRoles.map((r) => themedMainIcon('ice', r)).toSet(), hasLength(mainRoles.length));
      // O teste de ícones diferentes entre os temas continua valendo.
      final ids = appThemes.map((t) => t.id).toList();
      expect(ids.map((id) => themedIcon(id, 'general')).toSet(), hasLength(ids.length));
      expect(ids.map((id) => themedMainIcon(id, 'characters')).toSet(), hasLength(ids.length));
    });

    test('nenhuma menção ao Gelo como tema na interface; CLAUDE.md com Feérico', () {
      final theme = File('lib/app/theme.dart').readAsStringSync();
      expect(theme, isNot(contains("name: 'Gelo'")));
      expect(theme, isNot(contains('Azul glacial')));
      expect(appThemes.map((t) => t.name), isNot(contains('Gelo')));
      final claude = File('CLAUDE.md').readAsStringSync();
      expect(claude, contains("Feérico = 'ice'"));
      expect(claude, isNot(contains("Gelo = 'ice'")));
    });
  });

  test('2) Codex do Inventário e das Habilidades com o título "Codex"', () {
    final src = File('lib/screens/character/character_items_codex.dart').readAsStringSync();
    expect(src, contains("title: 'Codex',"));
    expect(src, isNot(contains('Codex · ')));
    expect(src, contains('seal: ability ? TarotSeal.bolt : TarotSeal.backpack,'));
  });

  group('3) telas antigas de campanha removidas', () {
    test('arquivos e referências apagados; Modo Mestre continua no app', () {
      expect(File('lib/screens/campaigns/campaigns_list_screen.dart').existsSync(), isFalse);
      expect(File('lib/screens/campaigns/campaign_detail_screen.dart').existsSync(), isFalse);
      final lib = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
      for (final f in lib) {
        final s = f.readAsStringSync();
        expect(s, isNot(contains('CampaignsScreen')), reason: f.path);
        expect(s, isNot(contains('CampaignDetailScreen')), reason: f.path);
        expect(s, isNot(contains('shareCampaignSummary')), reason: f.path);
      }
      final lib2 = File('lib/screens/campaigns/campaigns_screen.dart').readAsStringSync();
      // 2.15.0: o Painel e a tela de sessão viraram abas (master_combat e
      // master_conditions guardam o que vinha de session_initiative/conditions).
      for (final part in ['master_screen', 'master_summary', 'master_players', 'master_npcs', 'master_session', 'master_combat', 'master_conditions']) {
        expect(lib2, contains("part '$part.dart';"), reason: part);
      }
      expect(File('lib/app/app.dart').readAsStringSync(), contains('MasterScreen()'));
      // A exportação da tela Importar/Exportar continua (não era só das telas antigas).
      expect(File('lib/services/rpg_file_service.dart').readAsStringSync(), contains('static Future<void> exportCampaign('));
    });

    test('importação de pacote de campanha continua funcionando', () async {
      SharedPreferences.setMockInitialValues({'auto_sync': false});
      final state = AppState();
      await state.load();
      final file = {
        'format': RpgFileService.format,
        'formatVersion': RpgFileService.formatVersion,
        'type': 'campaign',
        'exportedAt': '2026-01-01T00:00:00Z',
        'data': {
          'shareMode': 'player',
          'campaign': Campaign(id: 'c-orig', name: 'Mesa', characterIds: ['p-orig'], locations: ['Porto']).toJson(),
          'characters': [Character(id: 'p-orig', name: 'Lyra', systemId: 's-orig').toJson()],
          'systems': [RpgSystem(id: 's-orig', name: 'Sis Mesa').toJson()],
        },
      };
      FilePicker.platform = _FakePicker(utf8.encode(jsonEncode(file)));
      final report = await RpgFileService.importWithReport(state);
      expect(report.type, 'campaign');
      expect(report.skipped, 0);
      final campaign = state.campaigns.singleWhere((c) => c.name == 'Mesa');
      expect(campaign.locations, ['Porto']);
      final lyra = state.characters.singleWhere((c) => c.name == 'Lyra');
      expect(lyra.id, isNot('p-orig'));
      expect(campaign.characterIds, [lyra.id]);
      expect(state.systems.where((s) => s.name == 'Sis Mesa'), hasLength(1));
    });
  });

  test('versão 2.15.0+236 nos 4 arquivos', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: 2.15.0+236'));
    expect(File('lib/core/app_version.dart').readAsStringSync(), allOf(contains("appVersion = '2.15.0'"), contains('appBuildNumber = 236')));
    expect(File('web/version.json').readAsStringSync(), allOf(contains('"version": "2.15.0"'), contains('"build": 236'), contains('"fullVersion": "2.15.0+236"')));
    expect(File('web/rpg_service_worker.js').readAsStringSync(), contains("const VERSION='2.15.0+236';"));
    expect(File('web/_headers').existsSync(), isFalse);
  });
}
