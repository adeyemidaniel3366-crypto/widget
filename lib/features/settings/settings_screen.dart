import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/nav_tiles.dart';
import '../../app/providers.dart';
import '../../app/top_bar.dart';
import '../../core/theme/appearance.dart';
import '../../core/theme/color_picker.dart';
import '../../core/theme/material0_icon.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appearanceProvider);
    final notifier = ref.read(appearanceProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final backdrop = ref.watch(backdropSupportProvider);
    final canBlur = backdrop?.blur ?? true;
    return Scaffold(
      appBar: const AppTopBar(
        title: 'Settings',
        subtitle: 'Appearance, accent and data',
      ),
      body: ListView(
        padding: pagePadding(context),
        children: [
          Text('Appearance', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final mode in AppearanceMode.values) ...[
            _ModeCard(
              mode: mode,
              selected: settings.mode == mode,
              onTap: () => notifier.update(settings.copyWith(mode: mode)),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          AnyColorPicker(
            label: 'App accent colour',
            color: settings.seedColor,
            onChanged: (c) => notifier.update(settings.copyWith(seedColor: c)),
          ),
          Text(
            'Pick any colour — swatches, sliders, or type a hex code. '
            'Widgets change with it, except those you gave their own '
            'accent in the editor.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (settings.mode == AppearanceMode.translucent) ...[
            const SizedBox(height: 16),
            Text(
              'Panel opacity  ${(settings.translucentOpacity * 100).round()}%',
            ),
            M3ESlider(
              value: settings.translucentOpacity,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(translucentOpacity: v)),
            ),
            Text(
              canBlur
                  ? 'Wallpaper blur  ${settings.translucentBlur.round()}'
                  : 'Wallpaper blur  (off on this phone)',
            ),
            M3ESlider(
              value: settings.translucentBlur,
              min: 0,
              max: 40,
              onChanged: canBlur
                  ? (v) =>
                        notifier.update(settings.copyWith(translucentBlur: v))
                  : null,
            ),
            Text(
              switch (backdrop) {
                null || (real: false, blur: _, wallpaper: _) =>
                  'This is a sample picture. On your Android phone the app '
                      'shows your own wallpaper.',
                (real: true, blur: true, wallpaper: _) =>
                  'Behind the app is your own wallpaper. Text gets a little '
                      'shade on bright wallpapers so it stays readable. '
                      'Home-screen widgets are see-through but cannot blur.',
                (real: true, blur: false, wallpaper: _) =>
                  'Your phone has window blur turned off, so the wallpaper '
                      'stays sharp. It needs Android 12 or later, and battery '
                      'saver or "Reduce transparency" also turn it off. Some '
                      'phone makers leave it out.',
              },
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          const Divider(height: 40),
          Text('Data', style: Theme.of(context).textTheme.titleLarge),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cached),
            title: const Text('Clear wallpaper cache'),
            subtitle: const Text('Pixabay responses are cached for 24 hours'),
            onTap: () async {
              await ref.read(storageProvider).clearCache();
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Cache cleared')));
              }
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.favorite_border),
            title: const Text('Favourites & downloads'),
            subtitle: Text('${ref.watch(favouritesProvider).length} saved'),
            onTap: () => context.push('/favourites'),
          ),
          if (ref.watch(pixabayKeyProvider).isNotEmpty)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.link_off),
              title: const Text('Disconnect Pixabay'),
              subtitle: const Text('Removes your key from the app'),
              onTap: () {
                final keys = ref.read(pixabayKeyProvider.notifier);
                final key = ref.read(pixabayKeyProvider);
                keys.set('');
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      persist: false,
                      content: const Text('Pixabay disconnected'),
                      action: SnackBarAction(
                        label: 'Undo',
                        onPressed: () => keys.set(key),
                      ),
                    ),
                  );
              },
            ),
          const Divider(height: 40),
          Text(
            'Credits & privacy',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Wallpaper images are provided by Pixabay contributors; '
            'each detail screen credits the contributor and links to the source page. '
            'Download and set-wallpaper stay off until written permission is confirmed.\n\n'
            'Your widget settings, favourites and cache stay on this device. '
            'Permissions are asked for only when you connect a widget that '
            'needs one. Steps, calendar events, music and app lists are read '
            'on your phone and never sent anywhere. Weather sends your '
            'approximate location, or the city you enter, to Open-Meteo.',
          ),
          const Divider(height: 40),
          Text('About', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Row(
            children: [
              const Material0Icon(size: 56),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Material 0',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Version 1.4.0',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Expressive Android home-screen widgets and wallpapers.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.mode,
    required this.selected,
    required this.onTap,
  });
  final AppearanceMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '${mode.label}. ${mode.description}',
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        // A shadow would show through a see-through card.
        elevation: selected || isFrosted(context) ? 0 : 2,
        shadowColor: const Color(0x55000000),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mode.label,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mode.description,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle, color: scheme.onPrimaryContainer),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
