import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import '../widgets/tap_page_target.dart';
import '../widgets/save_failed_banner.dart';
import 'abyss_theme.dart';
import 'app_precache.dart';
import 'wide_layout.dart';
import '../services/app_state.dart';
import '../services/cloud_service.dart';
import '../services/error_reporter.dart';
import '../services/password_recovery.dart';
import '../services/web_platform.dart';

import '../screens/home/home_screen.dart';
import '../screens/auth/access_gate.dart';
import '../screens/systems/systems_screen.dart';
import '../screens/campaigns/campaigns_screen.dart';
import '../screens/settings/settings_screen.dart';
import 'theme.dart';
import '../widgets/flush_on_background.dart';
import '../widgets/update_available_listener.dart';
import '../widgets/keep_alive_page.dart';
import '../widgets/page_ticker_mode.dart';
import '../widgets/grimorio_notice.dart';

/// Parâmetros que só aparecem num retorno de autenticação (confirmação de
/// e-mail, login por link, erro do link), na query ou no fragment.
const authCallbackParameterNames = {'access_token', 'refresh_token', 'code', 'token_hash', 'type', 'error', 'error_description'};

/// O endereço é um retorno de autenticação de verdade (1.3.109). Sem nenhum
/// desses parâmetros (por exemplo, o endereço normal do app no navegador),
/// não é.
bool isAuthCallbackUri(Uri uri) {
  final params = CloudService.authLinkParameters(uri);
  return params.keys.any(authCallbackParameterNames.contains);
}

class RpgSheetApp extends StatefulWidget {
  const RpgSheetApp({super.key});

  @override
  State<RpgSheetApp> createState() => _RpgSheetAppState();
}

class _RpgSheetAppState extends State<RpgSheetApp> {
  final _tabIndex = ValueNotifier<int>(0);
  final _themeCache = AppThemeCache();
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;
  late final PageController _pageController;

  /// 2.14.0: o splash do index.html fica até os dados carregarem.
  bool _splashHidden = false;

  void _hideSplashWhenLoaded(bool loaded) {
    if (!loaded || _splashHidden) return;
    _splashHidden = true;
    // Depois do quadro com a tela pronta, para não piscar o fundo vazio.
    WidgetsBinding.instance.addPostFrameCallback((_) => WebPlatform.instance.hideSplash());
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _tabIndex.value);
    _listenForAuthLinks();
  }

  Future<void> _listenForAuthLinks() async {
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) await _handleIncomingLink(initial);
    } catch (_) {}
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) => _handleIncomingLink(uri), onError: (_) {});
  }

  Future<void> _handleIncomingLink(Uri uri) async {
    if (!kIsWeb && (uri.scheme != 'rpgsheet' || uri.host != 'auth-callback')) return;
    // Link de recuperação de senha (1.3.74): a tela de entrada abre "Criar
    // nova senha". Os links de confirmação de e-mail seguem abaixo, como antes.
    if (await PasswordRecovery.isRecoveryLink(uri)) {
      await PasswordRecovery.handleLink(uri);
      return;
    }
    // 1.3.109: só um retorno de autenticação de verdade (com parâmetros de
    // callback) renova a sessão, troca de aba e mostra o aviso. O endereço
    // comum da página (web) abre o app normalmente, em Fichas.
    if (!isAuthCallbackUri(uri)) return;
    try {
      final result = await CloudService.handleAuthCallback(uri);
      if (!mounted || result == null) return;
      final target = mainTabIndex('settings', masterToolsEnabled: context.read<AppState>().masterToolsEnabled);
      _tabIndex.value = target;
      if (_pageController.hasClients) _pageController.jumpToPage(target);
      showGrimorioNotice(context, result.isAnonymous ? 'Confirmação recebida. Atualizando sua conta...' : 'E-mail confirmado. Sua nuvem está protegida.', kind: GrimorioNoticeKind.success);
    } catch (e) {
      if (!mounted) return;
      showGrimorioNotice(context, e.toString().replaceFirst('Exception: ', ''), kind: GrimorioNoticeKind.error);
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    _pageController.dispose();
    _tabIndex.dispose();
    super.dispose();
  }

  static Widget _mainPage(String role) => switch (role) {
        'characters' => const HomeScreen(),
        'systems' => const SystemsScreen(),
        'campaigns' => const MasterScreen(),
        _ => const SettingsScreen(),
      };

  @override
  Widget build(BuildContext context) {
    // Observa só o que o MaterialApp usa. A aba atual fica no _tabIndex e não
    // reconstrói o app.
    final themeId = context.select<AppState, String>((s) => s.themeId);
    final compact = context.select<AppState, bool>((s) => s.compactMode);
    final largeText = context.select<AppState, bool>((s) => s.largeText);
    final oled = context.select<AppState, bool>((s) => s.oledBackground);
    _hideSplashWhenLoaded(context.select<AppState, bool>((s) => s.loaded));
    // 2.9.0: celular (< 600 px) = margem lateral de 24 px nos diálogos. Só o
    // tamanho da tela (não o teclado) reconstrói aqui.
    final width = MediaQuery.maybeSizeOf(context)?.width;
    final narrow = width == null || width < kAbyssDialogNarrowWidth;
    return FlushOnBackground(child: MaterialApp(
      title: 'Grimório',
      debugShowCheckedModeBanner: false,
      theme: _themeCache.resolve(themeId, compact, oled: oled, narrow: narrow),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final content = child ?? const SizedBox.shrink();
        // 2.9.0: pré-carrega as imagens mais usadas depois do primeiro frame.
        final themedContent = AppImagePrecache(themeId: themeId, child: AbyssBackground(child: SaveFailedBanner(child: content)));
        final userScale = largeText ? 1.15 : (compact ? 0.90 : 1.0);
        final systemScale = media.textScaler.scale(1.0);
        final combinedScale = (systemScale * userScale).clamp(0.85, 2.0).toDouble();
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(combinedScale)),
          child: themedContent,
        );
      },
      home: AccessGate(child: MainTabsShell(
        controller: _pageController,
        index: _tabIndex,
        pageBuilder: _mainPage,
      )),
    ));
  }
}

/// Tema do app (buildTheme + ajustes de densidade), guardado enquanto o tema e
/// o modo compacto não mudam. Devolver sempre a mesma instância evita que o
/// AnimatedTheme do MaterialApp anime e reconstrua o app a cada build.
class AppThemeCache {
  String? _themeId;
  bool? _compact;
  bool? _oled;
  bool? _narrow;
  ThemeData? _theme;

  ThemeData resolve(String themeId, bool compact, {bool oled = false, bool narrow = true}) {
    final cached = _theme;
    if (cached != null && _themeId == themeId && _compact == compact && _oled == oled && _narrow == narrow) return cached;
    _themeId = themeId;
    _compact = compact;
    _oled = oled;
    _narrow = narrow;
    return _theme = buildAppTheme(themeId, compact, oled: oled, narrow: narrow);
  }
}

/// [narrow] (2.9.0): tela de celular, com a margem lateral de 24 px nos
/// diálogos comuns.
ThemeData buildAppTheme(String themeId, bool compact, {bool oled = false, bool narrow = true}) => buildAbyssAppTheme(buildTheme(themeId, oled, narrow), compact);

typedef MainTab = ({String role, String label});

/// Fonte única das abas principais, na ordem da barra: Fichas, Sistemas,
/// [Mestre], Config. A barra e o PageView saem desta lista, então botões e
/// páginas nunca divergem. (1.3.78: a "Árvore" saiu da barra; ela continua
/// dentro de cada ficha.)
List<MainTab> mainTabs({required bool masterToolsEnabled}) => [
      (role: 'characters', label: 'Fichas'),
      (role: 'systems', label: 'Sistemas'),
      if (masterToolsEnabled) (role: 'campaigns', label: 'Mestre'),
      (role: 'settings', label: 'Config.'),
    ];

/// Posição de uma aba na barra atual; 0 (Fichas) se ela não estiver ativa.
int mainTabIndex(String role, {required bool masterToolsEnabled}) {
  final index = mainTabs(masterToolsEnabled: masterToolsEnabled).indexWhere((tab) => tab.role == role);
  return index < 0 ? 0 : index;
}

/// Abas principais: PageView + barra inferior. Trocar de aba só atualiza o
/// [index]; apenas a barra reconstrói (ValueListenableBuilder), e as páginas e
/// o MaterialApp ficam como estão. 1.3.93: tocar numa aba distante marca só o
/// destino durante a animação ([TapPageTarget], o mesmo da ficha).
class MainTabsShell extends StatefulWidget {
  final PageController controller;
  final ValueNotifier<int> index;
  /// Página de cada aba, pelo papel (`role`) de [mainTabs].
  final Widget Function(String role) pageBuilder;

  const MainTabsShell({
    super.key,
    required this.controller,
    required this.index,
    required this.pageBuilder,
  });

  @override
  State<MainTabsShell> createState() => _MainTabsShellState();
}

class _MainTabsShellState extends State<MainTabsShell> {
  final _tapTarget = TapPageTarget();

  PageController get controller => widget.controller;
  ValueNotifier<int> get index => widget.index;

  /// A aba marcada igual à página realmente atual.
  void _syncWithPage() {
    if (!mounted || !controller.hasClients) return;
    final page = controller.page?.round();
    if (page != null) index.value = page;
  }

  Future<void> _goTo(int value, int current, bool reduceMotion) async {
    index.value = value;
    if (reduceMotion) {
      _tapTarget.cancel();
      controller.jumpToPage(value);
      return;
    }
    final distance = (value - current).abs();
    final duration = Duration(milliseconds: (380 + (distance - 1).clamp(0, 3) * 45).toInt());
    if (await _tapTarget.animate(controller, value, duration: duration)) _syncWithPage();
  }

  @override
  Widget build(BuildContext context) {
    final themeId = context.select<AppState, String>((s) => s.themeId);
    final masterToolsEnabled = context.select<AppState, bool>((s) => s.masterToolsEnabled);
    final reduceAnimations = context.select<AppState, bool>((s) => s.reduceAnimations);
    final destinations = mainTabs(masterToolsEnabled: masterToolsEnabled);
    final pages = [for (final tab in destinations) widget.pageBuilder(tab.role)];
    final reduceMotion = reduceAnimations || MediaQuery.maybeDisableAnimationsOf(context) == true;
    // 2.16.0: no desktop (≥ 1100), menu lateral fixo no lugar da barra
    // inferior. A estrutura do corpo não muda entre as faixas (o PageView
    // fica no mesmo lugar), então as páginas e a aba aberta continuam.
    final desktop = isDesktopWidth(MediaQuery.sizeOf(context).width);
    Widget cell(int value, int safeIndex, {required bool side}) {
      final item = destinations[value];
      return InkWell(
        key: side ? ValueKey('side-menu-${item.role}') : null,
        onTap: () => _goTo(value, safeIndex, reduceMotion),
        child: AbyssTabCell(
          selected: value == safeIndex,
          reduceMotion: reduceMotion,
          fill: !side,
          margin: side ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4) : const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
          padding: side ? const EdgeInsets.symmetric(vertical: 10) : EdgeInsets.zero,
          icon: (color, _) => Icon(themedMainIcon(themeId, item.role), size: 24, color: color),
          label: item.label,
          labelStyle: Theme.of(context).textTheme.labelSmall,
        ),
      );
    }
    final pageView = NotificationListener<ScrollStartNotification>(
        onNotification: (notification) => _tapTarget.handleScrollStart(notification, _syncWithPage),
        child: PageView(
          controller: controller,
          allowImplicitScrolling: true,
          // Durante a animação de um toque, as páginas do meio não mudam a
          // aba marcada (ela já está no destino).
          onPageChanged: (value) {
            if (_tapTarget.acceptsPageChange) index.value = value;
          },
          // 2.0.0: páginas fora da tela com as animações pausadas.
          children: [
            // 2.0.1: páginas vivas depois de construídas.
            for (var i = 0; i < pages.length; i++) PageTickerMode(controller: controller, index: i, child: KeepAlivePage(child: RepaintBoundary(child: pages[i]))),
          ],
        ),
      );
    return UpdateAvailableListener(child: Scaffold(
      body: Row(children: [
        if (desktop)
          Material(
            key: const ValueKey('main-side-menu'),
            color: AbyssPalette.of(context).bar,
            child: SafeArea(
              right: false,
              child: Container(
                width: kSideMenuWidth,
                decoration: BoxDecoration(border: Border(right: BorderSide(color: AbyssPalette.of(context).gold.withValues(alpha: .8)))),
                child: ValueListenableBuilder<int>(
                  valueListenable: index,
                  builder: (context, current, _) {
                    final safeIndex = current >= pages.length ? pages.length - 1 : current;
                    ErrorReporter.currentScreen = destinations[safeIndex].role;
                    return ListView(padding: const EdgeInsets.symmetric(vertical: 12), children: [
                      for (var value = 0; value < destinations.length; value++) cell(value, safeIndex, side: true),
                    ]);
                  },
                ),
              ),
            ),
          ),
        // A página fica sempre na mesma posição (chave fixa).
        Expanded(key: const ValueKey('main-pages'), child: pageView),
      ]),
      bottomNavigationBar: desktop ? null : Material(
        color: Theme.of(context).navigationBarTheme.backgroundColor ?? Theme.of(context).colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Container(
            height: 78,
            decoration: AbyssNavBarDecoration(palette: AbyssPalette.of(context)),
            // 1.3.103: em tela larga, os itens ficam centralizados (largura
            // máxima do conteúdo), sem esticar.
            child: CenteredContent(child: ValueListenableBuilder<int>(
              valueListenable: index,
              builder: (context, current, _) {
                final safeIndex = current >= pages.length ? pages.length - 1 : current;
                // 2.0.0: tela atual para o monitoramento de erros (só o papel da aba).
                ErrorReporter.currentScreen = destinations[safeIndex].role;
                return Row(
                  children: List.generate(destinations.length, (value) => Expanded(child: cell(value, safeIndex, side: false))),
                );
              },
            )),
          ),
        ),
      ),
    ));
  }
}
