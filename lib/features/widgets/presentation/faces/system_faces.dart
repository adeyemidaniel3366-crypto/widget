import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/nav_tiles.dart' show aboveTabs;
import '../../../../core/device/device_info.dart';
import '../../../../core/platform/device_data.dart';
import '../../domain/widget_catalog.dart';
import '../../domain/widget_content.dart';
import '../device_sources.dart';
import 'face_shared.dart';

/// "45 min", "2 h" or "2 h 5 min".
String durationLabel(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

Widget batteryRingFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  DeviceInfo device,
) {
  // Real battery from the device only. When the platform cannot
  // report it (e.g. web without the Battery API) show an honest
  // unavailable state instead of invented preview values.
  final level = device.batteryLevel;
  final charging = device.isCharging ?? false;
  final minutes = device.chargeTimeRemainingMinutes ?? 0;
  final ringColor = (level != null && !charging && level <= 15)
      ? const Color(0xFFE53935)
      : accent;
  final statusText = level == null
      ? 'Battery unavailable'
      : level >= 100
      ? 'Fully charged'
      : charging
      ? 'Charging'
      : level <= 20
      ? 'Low battery'
      : 'On battery';

  if (size == '2x2') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Ring(
          fraction: (level ?? 0) / 100,
          color: ringColor,
          track: fg.withValues(alpha: 0.12),
          label: device.batteryLabel,
          fg: fg,
          labelSize: 24,
          size: 108,
        ),
        const SizedBox(height: 8),
        if (cBool(c, 'showCharging', true))
          Text(
            statusText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: faceStyle(muted, 12, FontWeight.w800),
          ),
      ],
    );
  }

  return Row(
    children: [
      Ring(
        fraction: (level ?? 0) / 100,
        color: ringColor,
        track: fg.withValues(alpha: 0.12),
        label: device.batteryLabel,
        fg: fg,
        labelSize: 26,
        size: size == '4x4' ? 150 : 124,
      ),
      const SizedBox(width: 18),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cBool(c, 'showCharging', true))
              Text(statusText, style: faceStyle(fg, 22, FontWeight.w800)),
            if (cBool(c, 'showRemaining', true) && minutes > 0) ...[
              const SizedBox(height: 4),
              Text(
                '${durationLabel(minutes)} ${charging ? 'to full' : 'left'}',
                style: faceStyle(muted, 15),
              ),
            ],
            if (!device.hasBattery) ...[
              const SizedBox(height: 6),
              Text(
                'Shows in the Android app',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: faceStyle(muted, 12),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

Widget quickTogglesFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  bool onLight,
  String size,
  DateTime now,
  DeviceInfo device, {
  required DeviceSystemToggles systemToggles,
  required void Function(String panel) onOpenSettings,
}) {
  final tile = onLight
      ? fg.withValues(alpha: 0.06)
      : Colors.black.withValues(alpha: 0.45);
  // Storage/battery/device/Android/chip come from the device only;
  // unavailable platforms show dashes, never typed/sample values.
  final battery = device.batteryLevel;
  // Nothing known about the phone: say so once, not in four dashes.
  final noDetails =
      device.chipLabel == '—' &&
      device.deviceLabel == '—' &&
      !device.hasStorage;

  Widget box(
    Widget child, {
    Color? color,
    Gradient? gradient,
    bool active = false,
    double side = 8,
  }) => Container(
    margin: const EdgeInsets.all(2.5),
    padding: EdgeInsets.symmetric(horizontal: side, vertical: 4),
    decoration: BoxDecoration(
      color: gradient == null
          ? (active ? accent.withValues(alpha: 0.18) : (color ?? tile))
          : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(18),
      border: active ? Border.all(color: accent.withValues(alpha: 0.6)) : null,
    ),
    child: child,
  );

  // Android lets only the system flip these, so a tap opens the
  // matching settings panel; the tile always shows the real state.
  Widget toggle(String key, IconData icon, String label, bool? state) {
    final on = state ?? false;
    return Expanded(
      child: Semantics(
        button: true,
        toggled: state,
        label: label,
        excludeSemantics: true,
        onTap: () => onOpenSettings(key),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => onOpenSettings(key),
          child: box(
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 22, color: on ? accent : muted),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    style: faceStyle(on ? fg : muted, 10, FontWeight.w800),
                  ),
                ],
              ),
            ),
            active: on,
            side: 3,
          ),
        ),
      ),
    );
  }

  if (size == '2x2') {
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              toggle('wifi', Icons.wifi, 'Wi-Fi', systemToggles.wifi),
              toggle(
                'data',
                Icons.signal_cellular_alt,
                'Data',
                systemToggles.data,
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              toggle(
                'bluetooth',
                Icons.bluetooth,
                'Bluetooth',
                systemToggles.bluetooth,
              ),
              toggle(
                'location',
                Icons.location_on_outlined,
                'Location',
                systemToggles.location,
              ),
            ],
          ),
        ),
      ],
    );
  }

  return Column(
    children: [
      Expanded(
        flex: 3,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            toggle('wifi', Icons.wifi, 'Wi-Fi', systemToggles.wifi),
            toggle(
              'data',
              Icons.signal_cellular_alt,
              'Data',
              systemToggles.data,
            ),
            Expanded(
              flex: 2,
              child: box(
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${dayLong[now.weekday - 1]}\n${now.day} ${monthLong[now.month - 1].substring(0, 3)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: faceStyle(fg, 14),
                  ),
                ),
              ),
            ),
            if (!noDetails)
              Expanded(
                flex: 2,
                child: box(
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 90,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Storage free', style: faceStyle(muted, 11)),
                          Text(
                            device.storageFreeLabel,
                            style: faceStyle(fg, 18, FontWeight.w900, const [
                              FontFeature.tabularFigures(),
                            ]),
                          ),
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: device.storageFreeFraction,
                              minHeight: 7,
                              backgroundColor: fg.withValues(alpha: 0.18),
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        flex: 3,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            toggle(
              'bluetooth',
              Icons.bluetooth,
              'Bluetooth',
              systemToggles.bluetooth,
            ),
            toggle(
              'location',
              Icons.location_on_outlined,
              'Location',
              systemToggles.location,
            ),
            if (noDetails)
              Expanded(
                flex: 4,
                child: box(
                  Center(
                    child: Text(
                      'Storage, chip and model show in the Android app',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: faceStyle(muted, 12),
                    ),
                  ),
                ),
              ),
            if (!noDetails)
              Expanded(
                flex: 2,
                child: box(
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Chip', style: faceStyle(Colors.white, 12)),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.25),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.memory,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              device.chipLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: faceStyle(
                                Colors.white,
                                15,
                                FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(accent, Colors.black, 0.45)!,
                      Color.lerp(accent, Colors.black, 0.8)!,
                    ],
                  ),
                ),
              ),
            if (!noDetails)
              Expanded(
                flex: 2,
                child: box(
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.smartphone, color: muted, size: 20),
                        const SizedBox(height: 2),
                        Text(
                          device.deviceLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: faceStyle(fg, 13, FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        flex: 2,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 2,
              child: box(
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Ring(
                        fraction: (battery ?? 0) / 100,
                        color: accent,
                        track: fg.withValues(alpha: 0.15),
                        label: '',
                        fg: fg,
                        size: 38,
                        icon: Icons.battery_std,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        device.batteryLabel,
                        style: faceStyle(fg, 18, FontWeight.w800, const [
                          FontFeature.tabularFigures(),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: box(
                Center(
                  child: Text(
                    device.source == DeviceInfoSource.web
                        ? 'Web preview'
                        : device.androidLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: faceStyle(fg, 14),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: box(
                Center(
                  child: Text(
                    '${dayShort[now.weekday - 1]} ${two(now.hour)}:${two(now.minute)}',
                    style: faceStyle(muted, 13, FontWeight.w800, const [
                      FontFeature.tabularFigures(),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

/// Apps saved for the widget. Labels typed in older versions have no
/// app behind them and are skipped.
List<InstalledApp> savedShortcuts(ContentMap c) {
  final labels = cStrings(c, 'apps');
  final packages = cStrings(c, 'packages');
  return [
    for (var i = 0; i < labels.length && i < packages.length; i++)
      if (packages[i].trim().isNotEmpty)
        InstalledApp(label: labels[i], packageName: packages[i].trim()),
  ];
}

/// Real installed apps with their own icons; a tap opens the app.
Widget appShortcutsFace(
  BuildContext context,
  Color fg,
  Color accent,
  Color muted,
  String size, {
  required List<InstalledApp> shown,
  required VoidCallback onChoose,
}) {
  if (shown.isEmpty) {
    return ConnectFace(
      icon: Icons.apps,
      title: 'Your apps, one tap away',
      body: 'Choose up to four apps installed on your phone.',
      action: 'Choose apps',
      onAction: onChoose,
      fg: fg,
      accent: accent,
      muted: muted,
      size: size,
    );
  }

  Widget tile(int i) {
    final app = shown[i];
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        final launched = await DeviceDataBridge.launchApp(app.packageName);
        if (launched || !context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Could not open ${app.label}. It may have been uninstalled.',
              ),
            ),
          );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIconImage(app, size: 50),
            const SizedBox(height: 6),
            Text(
              app.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(fg, 11, FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  if (size == '2x2' || size == '4x4') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            for (var i = 0; i < 2 && i < shown.length; i++)
              Expanded(child: tile(i)),
          ],
        ),
        if (shown.length > 2) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 2; i < 4 && i < shown.length; i++)
                Expanded(child: tile(i)),
            ],
          ),
        ],
      ],
    );
  }

  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (var i = 0; i < shown.length && i < 4; i++) Expanded(child: tile(i)),
    ],
  );
}

/// Searches the phone's apps and the web, then this app's widgets.
class SearchFace extends StatefulWidget {
  const SearchFace({
    super.key,
    required this.hint,
    required this.fg,
    required this.accent,
    required this.onLight,
    required this.size,
  });
  final String hint;
  final Color fg;
  final Color accent;
  final bool onLight;
  final String size;

  @override
  State<SearchFace> createState() => _SearchFaceState();
}

class _SearchFaceState extends State<SearchFace> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(
      showModalBottomSheet<void>(
        context: aboveTabs(context),
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _SearchResults(
          query: q,
          onOpenWidget: (id) => context.push('/editor/$id'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: widget.fg.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: widget.fg.withValues(alpha: 0.12)),
          ),
          child: Row(
            children: [
              Icon(Icons.search, color: widget.accent),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.search,
                  style: TextStyle(
                    color: widget.fg,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: widget.hint,
                    hintStyle: TextStyle(
                      color: widget.fg.withValues(alpha: 0.55),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onSubmitted: _submit,
                ),
              ),
              IconButton(
                icon: Icon(Icons.arrow_forward, color: widget.accent),
                tooltip: 'Search',
                visualDensity: VisualDensity.compact,
                onPressed: () => _submit(_controller.text),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          DeviceDataBridge.isAndroid
              ? 'Your apps and the web'
              : 'Finds your apps and the web in the Android app',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(widget.fg.withValues(alpha: 0.68), 12),
        ),
      ],
    );
  }
}

class _SearchResults extends ConsumerWidget {
  const _SearchResults({required this.query, required this.onOpenWidget});
  final String query;
  final void Function(String id) onOpenWidget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = query.toLowerCase();
    final apps = [
      for (final a
          in ref.watch(installedAppsProvider).value ?? const <InstalledApp>[])
        if (a.label.toLowerCase().contains(q)) a,
    ];
    final widgets = [
      for (final d in kWidgetCatalog)
        if (d.name.toLowerCase().contains(q) ||
            d.tagline.toLowerCase().contains(q) ||
            d.category.label.toLowerCase().contains(q))
          d,
    ];
    final heading = Theme.of(context).textTheme.titleSmall;
    Widget section(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(text, style: heading),
    );
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            if (DeviceDataBridge.isAndroid)
              ListTile(
                leading: const Icon(Icons.public),
                title: Text('Search the web for “$query”'),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(DeviceDataBridge.webSearch(query));
                },
              ),
            if (apps.isNotEmpty) section('Apps'),
            for (final app in apps.take(12))
              ListTile(
                leading: AppIconImage(app, size: 40),
                title: Text(app.label),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(DeviceDataBridge.launchApp(app.packageName));
                },
              ),
            if (widgets.isNotEmpty) section('Widgets in Material 0'),
            for (final d in widgets.take(6))
              ListTile(
                leading: Icon(d.icon),
                title: Text(d.name),
                onTap: () {
                  Navigator.pop(context);
                  onOpenWidget(d.id);
                },
              ),
            if (apps.isEmpty && widgets.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Text(
                  DeviceDataBridge.isAndroid
                      ? 'No apps or widgets match “$query”.'
                      : 'No widgets match “$query”. App and web results '
                            'work in the Android app.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
