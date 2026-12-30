import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart'
    hide CornerRounding, RoundedPolygon;

import '../core/platform/device_data.dart';
import '../core/platform/platform_actions.dart';
import '../core/theme/appearance.dart';
import '../core/theme/expressive_theme.dart';
import '../features/native_widgets/native_widget_bridge.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/wallpapers/domain/wallpaper.dart';
import '../features/wallpapers/presentation/wallpapers_screen.dart';
import '../features/widgets/domain/widget_catalog.dart';
import '../features/widgets/presentation/chooser_screen.dart';
import '../features/widgets/presentation/editor_screen.dart';
import '../features/widgets/presentation/gallery_screen.dart';
import '../features/widgets/presentation/my_widgets_screen.dart';
import 'nav_tiles.dart';
import 'providers.dart';
import 'top_bar.dart';

/// App shell: M3EMaterialApp (Material 3 Expressive) + go_router.
/// M3EMaterialApp has no routerConfig constructor in 1.2.5, so the
/// GoRouter is hosted with Router.withConfig inside its home.
class WidgetApp extends ConsumerStatefulWidget {
  const WidgetApp({super.key});
  @override
  ConsumerState<WidgetApp> createState() => _WidgetAppState();
}

class _WidgetAppState extends ConsumerState<WidgetApp> {
  late final GoRouter _router = GoRouter(
    initialLocation: ref.read(initialOnboardedProvider) ? '/' : '/onboarding',
    routes: [
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _Shell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/', builder: (_, _) => const GalleryScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/wallpapers',
                builder: (_, _) => const WallpapersScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/my', builder: (_, _) => const MyWidgetsScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (_, _) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/editor/:id',
        builder: (_, state) => EditorScreen(
          // Unknown ids fall back inside the editor (see widgetById);
          // the path parameter is always present for a matched route.
          widgetId: state.pathParameters['id'] ?? 'stacked_clock',
          size: state.uri.queryParameters['size'],
          slot: int.tryParse(state.uri.queryParameters['slot'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/choose/:size/:slot',
        redirect: (_, state) =>
            kWidgetSizes.contains(state.pathParameters['size']) &&
                int.tryParse(state.pathParameters['slot']!) != null
            ? null
            : '/',
        builder: (_, state) => ChooserScreen(
          size: state.pathParameters['size']!,
          slot: int.parse(state.pathParameters['slot']!),
        ),
      ),
      GoRoute(
        path: '/wallpaper',
        builder: (_, state) {
          // Detail is reached via in-memory `extra`; a web refresh or
          // deep link arrives without it. Show a recoverable state
          // instead of crashing on a force-unwrap.
          final item = state.extra;
          if (item is WallpaperItem) {
            return WallpaperDetailScreen(item: item);
          }
          return const _WallpaperFallbackScreen();
        },
      ),
      GoRoute(path: '/favourites', builder: (_, _) => const FavouritesScreen()),
    ],
  );

  @override
  void initState() {
    super.initState();
    // Create the router now, not lazily inside the app's Builder: by
    // then MaterialApp's own navigator has reported '/' to the browser
    // and every deep link or refresh would open the gallery.
    _router;
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(_syncHomeScreen()),
    );
    unawaited(_syncHomeScreen(restyle: true));
  }

  late final AppLifecycleListener _lifecycle;
  Future<void>? _syncing;

  /// Reads back what was ticked on the home screen, then refreshes it.
  Future<void> _syncHomeScreen({bool restyle = false}) {
    final active = _syncing;
    if (active != null) return active;
    final run = _runSyncHomeScreen(restyle: restyle).whenComplete(() {
      _syncing = null;
    });
    _syncing = run;
    return run;
  }

  Future<void> _runSyncHomeScreen({required bool restyle}) async {
    await ref.read(widgetConfigsProvider.notifier).syncFromHomeScreen();
    final opened = await PlatformActions.takeOpenedSlot();
    if (!mounted) return;
    if (opened != null) _openSlot(opened);
    // Widgets already placed pick up changes made by an app update.
    await (restyle
        ? restyleNativeWidgets(
            ref.read(widgetConfigsProvider),
            ref.read(appearanceProvider),
          )
        : refreshPhoneWidgets());
  }

  /// The app was opened by tapping a widget on the home screen: a blank
  /// one is filled, any other is edited.
  void _openSlot(OpenedSlot opened) {
    final (:slot, :size, :instanceId) = opened;
    final path = instanceId == null
        ? chooserPath(size, slot)
        : editorPath(instanceId, size, slot);
    // The chooser of another widget is of no use any more.
    final top = _router.routerDelegate.currentConfiguration;
    unawaited(
      top.isNotEmpty && top.last.matchedLocation.startsWith('/choose/')
          ? _router.pushReplacement(path)
          : _router.push(path),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appearanceProvider);
    final accent = settings.seedColor;
    final themed = settings.copyWith(seedColor: accent);
    final followsSystem = settings.mode == AppearanceMode.system;
    final m3eData = settings.isDarkMode
        ? M3EThemeData.dark(seedColor: accent)
        : M3EThemeData.light(seedColor: accent);
    return M3EMaterialApp(
      title: 'Material 0',
      data: m3eData,
      // Auto theming only follows light/dark in System mode; the
      // accent is exactly the colour the user picked.
      autoTheming: followsSystem,
      dynamicColoring: false,
      initialTheme: switch (settings.mode) {
        AppearanceMode.white => Brightness.light,
        AppearanceMode.oled || AppearanceMode.translucent => Brightness.dark,
        AppearanceMode.system => null,
      },
      drawUnderSystemBars: true,
      theme: expressiveTheme(themed, dark: false),
      darkTheme: expressiveTheme(themed, dark: true),
      appBuilder: (context, child) =>
          _Backdrop(settings: themed, child: child!),
      // M3EMaterialApp projects its own tonal scheme over [theme],
      // which turned the chosen accent into a different colour (amber
      // became brown). Re-apply the app's scheme below it so Material
      // and M3E components both use the accent the user picked.
      home: Builder(
        builder: (context) {
          final dark = followsSystem
              ? MediaQuery.platformBrightnessOf(context) == Brightness.dark
              : settings.isDarkMode;
          final theme = expressiveTheme(themed, dark: dark);
          final base = dark
              ? M3EThemeData.dark(seedColor: accent)
              : M3EThemeData.light(seedColor: accent);
          // M3EResolvedTheme copies the nearest Theme once, without
          // listening to it. The one above is mid-fade when the mode
          // changes, which left the old page colour behind the new
          // text, so give it the finished theme to copy.
          return Theme(
            data: theme,
            child: M3EResolvedTheme(
              data: base.copyWith(
                colorScheme: M3EColorScheme.fromColorScheme(theme.colorScheme),
              ),
              child: _SystemBars(
                dark: dark,
                child: Router.withConfig(config: _router),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Shown when the wallpaper detail route is opened without an item
/// (browser refresh / deep link — `extra` does not survive either).
class _WallpaperFallbackScreen extends StatelessWidget {
  const _WallpaperFallbackScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: 'Wallpaper'),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.wallpaper_outlined,
                size: 44,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 14),
              const Text(
                'This wallpaper link has expired. Browse the gallery '
                'to pick a photo.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/wallpapers'),
                child: const Text('Browse wallpapers'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Matches the status and navigation bar icons to the page, and gives
/// back the bottom safe area M3EMaterialApp removes when it draws under
/// the system bars, so nothing sits beneath the gesture bar.
class _SystemBars extends StatelessWidget {
  const _SystemBars({required this.dark, required this.child});
  final bool dark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final icons = dark ? Brightness.light : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: icons,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: icons,
        systemNavigationBarContrastEnforced: false,
      ),
      child: MediaQuery(
        data: media.copyWith(
          padding: media.padding.copyWith(
            bottom: math.max(
              0,
              media.viewPadding.bottom - media.viewInsets.bottom,
            ),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// What translucent panels sit on. On Android the window shows the
/// phone's real wallpaper; elsewhere a soft painted one stands in.
/// Either way a scrim keeps text readable on any picture.
class _Backdrop extends ConsumerStatefulWidget {
  const _Backdrop({required this.settings, required this.child});
  final AppearanceSettings settings;
  final Widget child;

  @override
  ConsumerState<_Backdrop> createState() => _BackdropState();
}

class _BackdropState extends ConsumerState<_Backdrop>
    with WidgetsBindingObserver {
  bool get _on => widget.settings.mode == AppearanceMode.translucent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_on) unawaited(_sync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The wallpaper, or whether the phone allows blur (battery saver
  /// turns it off), may have changed while the app was away.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _on) unawaited(_sync());
  }

  @override
  void didUpdateWidget(_Backdrop old) {
    super.didUpdateWidget(old);
    if (old.settings.mode != widget.settings.mode ||
        (_on &&
            old.settings.translucentBlur != widget.settings.translucentBlur)) {
      unawaited(_sync());
    }
  }

  int _syncSeq = 0;

  Future<void> _sync() async {
    final seq = ++_syncSeq;
    final phone = await DeviceDataBridge.setBackdrop(
      enabled: _on,
      blur: widget.settings.translucentBlur,
    );
    if (!mounted || !_on || seq != _syncSeq) return;
    ref.read(backdropSupportProvider.notifier).set((
      real: phone != null,
      // The painted stand-in is blurred by the app itself.
      blur: phone?.blur ?? true,
      wallpaper: phone?.wallpaper ?? const Color(0xFFFFFFFF),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final support = ref.watch(backdropSupportProvider);
    final blur = widget.settings.translucentBlur;
    final painted = SampleWallpaperPainter(widget.settings.seedColor);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_on && support?.real == false)
          // Oversized, so the blur's pale edge falls off screen.
          Positioned.fill(
            left: -120,
            top: -120,
            right: -120,
            bottom: -120,
            child: RepaintBoundary(
              child: ImageFiltered(
                enabled: blur > 0,
                imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: CustomPaint(painter: painted, size: Size.infinite),
              ),
            ),
          ),
        if (_on)
          ColoredBox(
            color: kBackdropInk.withValues(
              alpha: support == null
                  // Plain ink until the phone answers.
                  ? 1
                  : widget.settings.scrimOver(
                      support.real ? support.wallpaper : painted.brightest,
                    ),
            ),
          ),
        // Keyed, so changing the appearance keeps the screen's state.
        KeyedSubtree(key: const ValueKey('app'), child: widget.child),
      ],
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    // Pages run behind the tiles and pad their lists by the same
    // amount (see pagePadding), so the last item can scroll clear.
    extendBody: true,
    body: ContentWidth(child: shell),
    bottomNavigationBar: NavTiles(
      selected: shell.currentIndex,
      onSelected: (i) =>
          shell.goBranch(i, initialLocation: i == shell.currentIndex),
      items: const [
        NavTileItem('Widgets', Icons.widgets_outlined, Icons.widgets),
        NavTileItem('Wallpapers', Icons.wallpaper_outlined, Icons.wallpaper),
        NavTileItem('My widgets', Icons.push_pin_outlined, Icons.push_pin),
        NavTileItem('Settings', Icons.settings_outlined, Icons.settings),
      ],
    ),
  );
}
