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
    final accent = settings.seedColor;
    final themed = settings.copyWith(seedColor: accent);
    final followsSystem = settings.mode == AppearanceMode.system;
    final m3eData = settings.isDarkMode
        ? M3EThemeData.dark(seedColor: accent)
        : M3EThemeData.light(seedColor: accent);
    return M3EMaterialApp(
      title: 'Widget',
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
      home: Router.withConfig(config: _router),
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
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF2A241C),
                  Color(0xFF1A2422),
                  Color(0xFF101114),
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
      bottomNavigationBar: ContentWidth(
        child: M3ENavigationBar(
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
    );
  }
}
