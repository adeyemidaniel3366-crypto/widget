import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart'
    hide CornerRounding, RoundedPolygon;

import '../core/theme/appearance.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/wallpapers/domain/wallpaper.dart';
import '../features/wallpapers/presentation/wallpapers_screen.dart';
import '../features/widgets/presentation/editor_screen.dart';
import '../features/widgets/presentation/gallery_screen.dart';
import '../features/widgets/presentation/my_widgets_screen.dart';
import 'providers.dart';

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
        builder: (_, state) =>
            EditorScreen(widgetId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/wallpaper',
        builder: (_, state) =>
            WallpaperDetailScreen(item: state.extra! as WallpaperItem),
      ),
      GoRoute(path: '/favourites', builder: (_, _) => const FavouritesScreen()),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appearanceProvider);
    final dark = settings.mode == AppearanceMode.oled;
    final m3eData = dark
        ? M3EThemeData.dark(seedColor: settings.seedColor)
        : M3EThemeData.light(seedColor: settings.seedColor);
    final scheme = ColorScheme.fromSeed(
      seedColor: settings.seedColor,
      brightness: dark ? Brightness.dark : Brightness.light,
    );
    final theme = ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: settings.scaffoldBackground,
      useMaterial3: true,
    );
    return M3EMaterialApp(
      title: 'Widget',
      data: m3eData,
      autoTheming: settings.mode == AppearanceMode.system,
      dynamicColoring:
          settings.mode == AppearanceMode.system && settings.dynamicColor,
      drawUnderSystemBars: true,
      theme: theme,
      darkTheme: theme,
      appBuilder: (context, child) =>
          _Backdrop(settings: settings, child: child!),
      home: Router.withConfig(config: _router),
    );
  }
}

/// Translucent mode backdrop: gradient "wallpaper" + frosted blur
/// in-app. Home-screen widgets simulate this without blur.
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
                  settings.seedColor,
                  Color.alphaBlend(
                    Colors.black.withValues(alpha: 0.35),
                    settings.seedColor,
                  ),
                  const Color(0xFF101018),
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
              color: Colors.white.withValues(
                alpha: 1 - settings.translucentOpacity,
              ),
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
      body: shell,
      bottomNavigationBar: M3ENavigationBar(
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
    );
  }
}
