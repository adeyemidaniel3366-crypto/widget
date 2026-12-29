import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/appearance.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appearanceProvider);
    final notifier = ref.read(appearanceProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('Appearance', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          RadioGroup<AppearanceMode>(
            groupValue: settings.mode,
            onChanged: (v) {
              if (v != null) notifier.update(settings.copyWith(mode: v));
            },
            child: Column(
              children: [
                for (final mode in AppearanceMode.values)
                  RadioListTile<AppearanceMode>(
                    title: Text(mode.label),
                    subtitle: Text(mode.description),
                    value: mode,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text('Accent colour', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            children: [
              for (final c in kAccentSeeds)
                InkWell(
                  onTap: () => notifier.update(settings.copyWith(seedColor: c)),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: settings.seedColor == c
                            ? Theme.of(context).colorScheme.onSurface
                            : Colors.transparent,
                        width: 3,
                      ),
                    ),
                    child: settings.seedColor == c
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                  ),
                ),
            ],
          ),
          SwitchListTile(
            title: const Text('Dynamic colour'),
            subtitle: const Text('Seed from your wallpaper in System mode'),
            value: settings.dynamicColor,
            onChanged: (v) =>
                notifier.update(settings.copyWith(dynamicColor: v)),
          ),
          if (settings.mode == AppearanceMode.translucent) ...[
            Text(
              'Panel opacity  ${(settings.translucentOpacity * 100).round()}%',
            ),
            M3ESlider(
              value: settings.translucentOpacity,
              min: 0.4,
              max: 0.95,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(translucentOpacity: v)),
            ),
            Text('Blur  ${settings.translucentBlur.round()}'),
            M3ESlider(
              value: settings.translucentBlur,
              min: 0,
              max: 40,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(translucentBlur: v)),
            ),
            const Text(
              'Blur applies in the app. Home-screen widgets cannot blur '
              'the wallpaper, so they simulate translucency with a tinted fill and border.',
            ),
          ],
          const Divider(height: 40),
          Text('Data', style: Theme.of(context).textTheme.titleLarge),
          ListTile(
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
            leading: const Icon(Icons.favorite_border),
            title: const Text('Favourites & downloads'),
            onTap: () => context.push('/favourites'),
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
            'Permissions are requested only when a widget needs one. '
            'Weather provider is not configured yet, so weather widgets show an '
            'unavailable state instead of invented data.',
          ),
        ],
      ),
    );
  }
}
