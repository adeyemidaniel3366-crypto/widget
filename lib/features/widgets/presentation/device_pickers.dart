import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/nav_tiles.dart' show aboveTabs;
import '../../../core/platform/device_data.dart';
import '../../../core/platform/platform_actions.dart';
import 'device_sources.dart';

/// Most apps or contacts a widget can show.
const kMaxTiles = 4;

/// Most photos a slideshow can hold.
const kMaxSlides = 10;

void _say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Opens the phone's gallery. Empty when nothing was chosen.
Future<List<String>> choosePhotos(BuildContext context, {int max = 1}) async {
  final picked = await PlatformActions.pickImages(max: max);
  if (picked == null && context.mounted) {
    _say(context, 'Your photo gallery opens in the Android app.');
  }
  return picked ?? const [];
}

/// Opens the phone's contacts and returns the person chosen.
Future<({String name, String phone})?> chooseContact(
  BuildContext context,
) async {
  if (!DeviceDataBridge.isAndroid) {
    _say(context, 'Your contacts open in the Android app.');
    return null;
  }
  return DeviceDataBridge.pickContact();
}

/// Lets the user tick up to [kMaxTiles] installed apps. Null when the
/// sheet was dismissed without saving.
Future<List<InstalledApp>?> chooseApps(
  BuildContext context,
  List<InstalledApp> current,
) async {
  if (!DeviceDataBridge.isAndroid) {
    _say(context, 'Your installed apps are listed in the Android app.');
    return null;
  }
  return showModalBottomSheet<List<InstalledApp>>(
    context: aboveTabs(context),
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _AppPickerSheet(current: current),
  );
}

class _AppPickerSheet extends ConsumerStatefulWidget {
  const _AppPickerSheet({required this.current});
  final List<InstalledApp> current;

  @override
  ConsumerState<_AppPickerSheet> createState() => _AppPickerSheetState();
}

class _AppPickerSheetState extends ConsumerState<_AppPickerSheet> {
  late final List<InstalledApp> _chosen = [...widget.current];
  String _query = '';

  bool _isChosen(InstalledApp a) =>
      _chosen.any((c) => c.packageName == a.packageName);

  void _toggle(InstalledApp app) => setState(() {
    if (_isChosen(app)) {
      _chosen.removeWhere((c) => c.packageName == app.packageName);
    } else if (_chosen.length < kMaxTiles) {
      _chosen.add(app);
    }
  });

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(installedAppsProvider);
    final q = _query.trim().toLowerCase();
    final apps = [
      for (final a in async.value ?? const <InstalledApp>[])
        if (q.isEmpty || a.label.toLowerCase().contains(q)) a,
    ];
    final full = _chosen.length >= kMaxTiles;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: (media.size.height - media.viewInsets.bottom) * 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_chosen.length} of $kMaxTiles apps',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, _chosen),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Find an app',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: async.isLoading && async.value == null
                  ? const Center(child: CircularProgressIndicator())
                  : apps.isEmpty
                  ? const Center(child: Text('No apps found.'))
                  : ListView.builder(
                      itemCount: apps.length,
                      itemBuilder: (_, i) {
                        final app = apps[i];
                        final on = _isChosen(app);
                        return CheckboxListTile(
                          value: on,
                          enabled: on || !full,
                          secondary: AppIconImage(app, size: 40),
                          title: Text(app.label),
                          onChanged: (_) => _toggle(app),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
