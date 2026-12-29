import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart'
    hide CornerRounding, RoundedPolygon;

import '../core/theme/appearance.dart';
import '../core/theme/expressive_theme.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/wallpapers/domain/wallpaper.dart';
import '../features/wallpapers/presentation/wallpapers_screen.dart';
import '../features/widgets/presentation/editor_screen.dart';
import '../features/widgets/presentation/gallery_screen.dart';
import '../features/widgets/presentation/my_widgets_screen.dart';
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
  }

  @override
  void dispose() {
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
          final dark = Theme.of(context).brightness == Brightness.dark;
          final base = dark
              ? M3EThemeData.dark(seedColor: accent)
              : M3EThemeData.light(seedColor: accent);
          return M3EResolvedTheme(
            data: base.copyWith(
              colorScheme: M3EColorScheme.fromColorScheme(
                expressiveTheme(themed, dark: dark).colorScheme,
              ),
            ),
            child: Router.withConfig(config: _router),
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

/// Translucent mode backdrop: warm ink wash, not a purple gradient.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.settings, required this.child});
  final AppearanceSettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (settings.mode != AppearanceMode.translucent) return child;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(
                    const Color(0xFF2A241C),
                    settings.seedColor,
                    0.18,
                  )!,
                  const Color(0xFF1A2422),
                  const Color(0xFF101114),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: settings.translucentBlur,
              sigmaY: settings.translucentBlur,
            ),
            child: ColoredBox(
              color: const Color(0xFF101114)
                  .withValues(alpha: settings.translucentOpacity * 0.55),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ContentWidth(child: shell),
      // The bar's surface spans the window; only its items are centred.
      bottomNavigationBar: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: ContentWidth(
          child: M3ENavigationBar(
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            indicatorColor: Theme.of(context).colorScheme.primaryContainer,
            selectedIndex: shell.currentIndex,
            onDestinationSelected: (i) =>
                shell.goBranch(i, initialLocation: i == shell.currentIndex),
            destinations: const [
              M3ENavigationBarDestination(
                icon: Icon(Icons.widgets_outlined),
                selectedIcon: Icon(Icons.widgets),
                label: 'Widgets',
              ),
              M3ENavigationBarDestination(
                icon: Icon(Icons.wallpaper_outlined),
                selectedIcon: Icon(Icons.wallpaper),
                label: 'Wallpapers',
              ),
              M3ENavigationBarDestination(
                icon: Icon(Icons.push_pin_outlined),
                selectedIcon: Icon(Icons.push_pin),
                label: 'My widgets',
              ),
              M3ENavigationBarDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
