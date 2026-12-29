import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/device/device_info.dart';
import '../../domain/widget_catalog.dart';
import '../../domain/widget_content.dart';
import 'face_shared.dart';

Widget batteryRingFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  DeviceInfo device,
) {
  // Real battery from the device when available; typed preview
  // values otherwise (never invented on platforms that cannot
  // report it).
  final level =
      device.batteryLevel ?? cNum(c, 'level', 82).round().clamp(0, 100);
  final charging = device.isCharging ?? cBool(c, 'charging');
  final minutes =
      device.chargeTimeRemainingMinutes ?? cNum(c, 'minutes', 42).round();
  final ringColor = (!charging && level <= 15)
      ? const Color(0xFFE53935)
      : accent;
  final statusText = level >= 100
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
          fraction: level / 100,
          color: ringColor,
          track: fg.withValues(alpha: 0.12),
          label: device.hasBattery ? device.batteryLabel : '$level%',
          fg: fg,
          size: 80,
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
        fraction: level / 100,
        color: ringColor,
        track: fg.withValues(alpha: 0.12),
        label: device.hasBattery ? device.batteryLabel : '$level%',
        fg: fg,
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cBool(c, 'showCharging', true))
              Text(statusText, style: faceStyle(fg, 22, FontWeight.w800)),
            if (cBool(c, 'showRemaining', true) && minutes > 0)
              Text(
                charging ? '${minutes}m to full' : '${minutes}m left',
                style: faceStyle(muted, 14),
              ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: level / 100,
                minHeight: 8,
                backgroundColor: fg.withValues(alpha: 0.12),
                color: ringColor,
              ),
            ),
            const SizedBox(height: 6),
            SampleFootnote(
              device.hasBattery ? 'Live from your device.' : 'Preview values — the pinned Android widget reads the real battery.',
              color: muted,
            ),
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
  FaceUpdate update,
  DateTime now,
  DeviceInfo device,
) {
  final tile = onLight
      ? Colors.white.withValues(alpha: 0.55)
      : Colors.black.withValues(alpha: 0.45);
  final free = cNum(c, 'storageFree', 34.01);
  final total = cNum(c, 'storageTotal', 64);
  final battery =
      device.batteryLevel ?? cNum(c, 'battery', 60).round().clamp(0, 100);

  Widget box(
    Widget child, {
    Color? color,
    Gradient? gradient,
    bool active = false,
  }) => Container(
    margin: const EdgeInsets.all(2.5),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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

  Widget toggle(String key, IconData icon, String label) {
    final on = cBool(c, key);
    return Expanded(
      child: Semantics(
        toggled: on,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => update({key: !on}),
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
              toggle('wifi', Icons.wifi, 'Wi-Fi'),
              toggle('data', Icons.signal_cellular_alt, 'Data'),
            ],
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              toggle('bluetooth', Icons.bluetooth, 'Bluetooth'),
              toggle('location', Icons.location_on_outlined, 'Location'),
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
            toggle('wifi', Icons.wifi, 'Wi-Fi'),
            toggle('data', Icons.signal_cellular_alt, 'Data'),
            Expanded(
              flex: 2,
              child: box(
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${dayLong[now.weekday - 1]}, ${monthLong[now.month - 1]} ${now.day}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: faceStyle(fg, 14),
                  ),
                ),
              ),
            ),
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
                        Text('Storage Free', style: faceStyle(fg, 11)),
                        Text(
                          device.hasStorage
                              ? device.storageFreeLabel
                              : '${free.toStringAsFixed(2)}G',
                          style: faceStyle(fg, 18, FontWeight.w900, const [
                            FontFeature.tabularFigures(),
                          ]),
                        ),
                        const SizedBox(height: 3),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: device.hasStorage
                                ? device.storageFreeFraction
                                : (total > 0 ? (free / total).clamp(0, 1) : 0),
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
            toggle('bluetooth', Icons.bluetooth, 'Bluetooth'),
            toggle('location', Icons.location_on_outlined, 'Location'),
            Expanded(
              flex: 2,
              child: box(
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('DevInfo', style: faceStyle(fg, 14)),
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
                            child: Icon(Icons.memory, size: 14, color: accent),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            (device.chip != null
                                ? device.chipLabel
                                : cStr(c, 'chip', '—')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: faceStyle(fg, 15, FontWeight.w900),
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
                        (device.deviceModel != null
                            ? device.deviceLabel
                            : cStr(c, 'device', '—')),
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
                        fraction: battery / 100,
                        color: accent,
                        track: fg.withValues(alpha: 0.15),
                        label: '',
                        fg: fg,
                        size: 38,
                        icon: Icons.battery_std,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$battery%',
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
                    (device.androidVersion != null
                        ? device.androidLabel
                        : cStr(c, 'android', 'Android')),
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
      const SizedBox(height: 2),
      SampleFootnote(
        device.hasBattery || device.hasStorage
            ? 'Live from your device.'
            : 'Sample device details — values you type',
        color: muted,
      ),
    ],
  );
}

const Map<String, IconData> kShortcutIconMap = {
  'phone': Icons.phone,
  'map': Icons.map,
  'camera': Icons.photo_camera,
  'notes': Icons.edit_note,
  'mail': Icons.mail,
  'music': Icons.music_note,
  'shop': Icons.shopping_bag,
  'fitness': Icons.fitness_center,
  'browser': Icons.public,
  'chat': Icons.chat_bubble_outline,
};

Widget appShortcutsFace(
  BuildContext context,
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
) {
  final apps = cStrings(c, 'apps');
  final icons = cStrings(c, 'icons');
  final shown = apps.isEmpty ? ['Phone'] : apps;
  final fallbackIcons = kShortcutIconMap.values.toList();

  Widget tile(int i) {
    final iconKey = i < icons.length ? icons[i] : '';
    final iconData =
        kShortcutIconMap[iconKey] ?? fallbackIcons[i % fallbackIcons.length];
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '“${shown[i]}” is a visual shortcut preview. App launching is not connected yet.',
              ),
            ),
          );
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Color.lerp(accent, Colors.black, i * 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(iconData, color: onColor(accent), size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            shown[i],
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: faceStyle(fg, 11, FontWeight.w800),
          ),
        ],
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
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return;
    final matches = kWidgetCatalog
        .where(
          (d) =>
              d.name.toLowerCase().contains(q) ||
              d.tagline.toLowerCase().contains(q) ||
              d.category.label.toLowerCase().contains(q),
        )
        .toList();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Results for “$query”'),
        content: SizedBox(
          width: double.maxFinite,
          child: matches.isEmpty
              ? const Text('No widgets match. Try “clock”, “photo” or “tasks”.')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: matches.length,
                  itemBuilder: (_, i) => ListTile(
                    leading: Icon(matches[i].icon),
                    title: Text(matches[i].name),
                    subtitle: Text(matches[i].tagline),
                    onTap: () {
                      Navigator.pop(dialogContext);
                      unawaited(context.push('/editor/${matches[i].id}'));
                    },
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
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
            color: widget.onLight
                ? const Color(0xFFF4EFE6)
                : const Color(0xFF0E0F12),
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
        if (widget.size == '4x4')
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final term in const ['Clock', 'Tasks', 'Photo', 'Battery'])
                ActionChip(
                  label: Text(term),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    _controller.text = term;
                    _submit(term);
                  },
                ),
            ],
          )
        else
          SampleFootnote(
            'Searches this app\'s widgets and opens the editor.',
            color: widget.fg.withValues(alpha: 0.6),
          ),
      ],
    );
  }
}
