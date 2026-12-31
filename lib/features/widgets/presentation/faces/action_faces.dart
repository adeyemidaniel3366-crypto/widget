import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../core/device/device_info.dart';
import '../../../../core/platform/device_data.dart';
import '../../domain/widget_content.dart';
import '../device_sources.dart';
import 'face_shared.dart';

// Photos, music, timer, people, apps, phone controls, money and health,
// as ActionWidgets.kt draws them.

/// Chosen slideshow photos with their captions; blank slots saved by
/// older versions are skipped.
List<({String url, String caption})> slideshowPhotos(ContentMap c) {
  final urls = cStrings(c, 'urls');
  final captions = cStrings(c, 'captions');
  return [
    for (var i = 0; i < urls.length; i++)
      if (urls[i].trim().isNotEmpty)
        (url: urls[i], caption: i < captions.length ? captions[i] : ''),
  ];
}

Widget photoFace(
  Face f, {
  required String url,
  required String caption,
  required VoidCallback onChoose,
  VoidCallback? onNext,
}) {
  // The home screen cannot load the links older versions could save.
  if (url.trim().isEmpty || isValidImageUrl(url)) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Prompt(
        f,
        Icons.photo_library,
        'Choose a photo',
        'Tap to pick one.',
        onTap: onChoose,
      ),
    );
  }
  final shape = PhotoShape.fromName(cStr(f.content, 'shape', 'rounded'));
  final picture = Semantics(
    image: true,
    label: caption.trim().isEmpty ? 'Photo' : caption,
    child: photoImage(url),
  );
  final hasCaption = caption.trim().isNotEmpty;
  if (shape == PhotoShape.rounded) {
    return Tappable(
      onTap: onNext,
      child: Stack(
        fit: StackFit.expand,
        children: [
          picture,
          if (hasCaption)
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                color: const Color(0x88000000),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                child: Line(caption, Colors.white, 13),
              ),
            ),
        ],
      ),
    );
  }
  return Tappable(
    onTap: onNext,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: shape == PhotoShape.squircle && f.wide
                    ? 720 / 420
                    : 1,
                child: LayoutBuilder(
                  builder: (context, box) => ClipRRect(
                    borderRadius: switch (shape) {
                      PhotoShape.squircle => BorderRadius.circular(
                        box.maxHeight * 96 / 420,
                      ),
                      PhotoShape.arch => BorderRadius.vertical(
                        top: Radius.circular(box.maxWidth / 2),
                      ),
                      _ => BorderRadius.circular(box.maxWidth / 2),
                    },
                    child: SizedBox.expand(child: picture),
                  ),
                ),
              ),
            ),
          ),
          if (hasCaption) ...[
            const SizedBox(height: 6),
            Line(caption, f.fg, 13),
          ],
        ],
      ),
    ),
  );
}

/// A new photo every half hour, and the next one on a tap.
Widget photoSlideshowFace(
  Face f,
  DateTime now,
  FaceUpdate update, {
  required VoidCallback onChoose,
}) {
  final photos = slideshowPhotos(f.content);
  final index = cNum(f.content, 'index').toInt();
  final step = now.millisecondsSinceEpoch ~/ 1800000 + index;
  final photo = photos.isEmpty ? null : photos[step % photos.length];
  return photoFace(
    f,
    url: photo?.url ?? '',
    caption: photo?.caption ?? '',
    onChoose: onChoose,
    onNext: photos.length > 1
        ? () => update({'index': (index + 1) % photos.length})
        : null,
  );
}

/// What the phone is playing, with controls.
Widget nowPlayingFace(
  Face f, {
  required DeviceMediaState media,
  required Uint8List? art,
  required VoidCallback onConnect,
  required VoidCallback onOpenMusic,
  required void Function(String command) onCommand,
}) {
  if (!media.hasAccess) {
    return Prompt(
      f,
      Icons.music_note,
      'Your music here',
      'Tap to connect it.',
      onTap: onConnect,
    );
  }
  if (!media.hasSession || media.title.trim().isEmpty) {
    return Prompt(
      f,
      Icons.music_note,
      'Nothing playing',
      'Start a song in your music app.',
      onTap: onOpenMusic,
    );
  }
  final side = f.tall ? 96.0 : 52.0;
  return FillColumn(
    children: [
      Row(
        children: [
          if (art != null && f.wide) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.memory(
                art,
                width: side,
                height: side,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Line(media.title, f.fg, 15, maxLines: f.tall ? 2 : 1),
                Line(media.artist, f.muted, 12),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (f.wide) ...[
            RoundButton(
              Icons.skip_previous,
              'Previous',
              f,
              onTap: () => onCommand('previous'),
            ),
            const SizedBox(width: 12),
          ],
          RoundButton(
            media.playing ? Icons.pause : Icons.play_arrow,
            media.playing ? 'Pause' : 'Play',
            f,
            filled: true,
            onTap: () => onCommand(media.playing ? 'pause' : 'play'),
          ),
          const SizedBox(width: 12),
          RoundButton(
            Icons.skip_next,
            'Next',
            f,
            onTap: () => onCommand('next'),
          ),
        ],
      ),
    ],
  );
}

/// Five minutes, or fifteen after every fourth session.
int breakSeconds(int sessions) =>
    (sessions > 0 && sessions % 4 == 0 ? 15 : 5) * 60;

/// Content after the running timer reaches zero: focus leads to a
/// break and a break leads back to focus, each waiting to be started.
ContentMap pomodoroFinished(ContentMap c) {
  if (cBool(c, 'onBreak')) {
    final minutes = cNum(c, 'minutes', 25).round().clamp(1, 180);
    return {
      'running': false,
      'endsAt': 0,
      'onBreak': false,
      'remaining': minutes * 60,
    };
  }
  final sessions = cNum(c, 'sessions').round() + 1;
  return {
    'running': false,
    'endsAt': 0,
    'onBreak': true,
    'sessions': sessions,
    'remaining': breakSeconds(sessions),
  };
}

Widget pomodoroFace(Face f, DateTime now, FaceUpdate update) {
  final c = f.content;
  final minutes = cNum(c, 'minutes', 25).round().clamp(1, 180);
  final running = cBool(c, 'running');
  final onBreak = cBool(c, 'onBreak');
  final sessions = cNum(c, 'sessions').round().clamp(0, 1 << 20);
  final total = onBreak ? breakSeconds(sessions) : minutes * 60;
  final endsAt = cNum(c, 'endsAt').toInt();
  final left = running
      ? ((endsAt - now.millisecondsSinceEpoch) / 1000).ceil().clamp(0, 180 * 60)
      : cNum(c, 'remaining', total.toDouble()).round();

  void toggle() {
    if (running) {
      update({'running': false, 'remaining': left, 'endsAt': 0});
      return;
    }
    final from = left == 0 ? total : left;
    update({
      'running': true,
      'remaining': from,
      'endsAt': DateTime.now().millisecondsSinceEpoch + from * 1000,
    });
  }

  final buttons = Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      RoundButton(
        running ? Icons.pause : Icons.play_arrow,
        running ? 'Pause' : 'Start',
        f,
        filled: true,
        onTap: toggle,
      ),
      const SizedBox(width: 10),
      RoundButton(
        Icons.restart_alt,
        'Reset',
        f,
        onTap: () => update({
          'running': false,
          'remaining': minutes * 60,
          'endsAt': 0,
          'onBreak': false,
        }),
      ),
    ],
  );
  final clock = Line(
    '${two(left ~/ 60)}:${two(left % 60)}',
    f.fg,
    f.wide ? 40 : 28,
    clock: running,
  );
  if (!f.wide) {
    return FillColumn(
      alignment: Alignment.center,
      centred: true,
      children: [clock, const SizedBox(height: 6), buttons],
    );
  }
  return Fill(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Line(
                onBreak
                    ? (running ? 'On a break' : 'Time for a break')
                    : (running ? 'Focusing' : 'Ready to focus'),
                f.muted,
                13,
              ),
              clock,
              Line(
                sessions == 1 ? '1 session done' : '$sessions sessions done',
                f.muted,
                12,
              ),
            ],
          ),
        ),
        buttons,
      ],
    ),
  );
}

Widget favouriteContactsFace(
  Face f, {
  required VoidCallback onChoose,
  required void Function(String name, String phone) onOpen,
}) {
  // A contact without a number cannot be called or messaged.
  final people = [
    for (final p in cMaps(f.content, 'contacts'))
      if ('${p['phone'] ?? ''}'.trim().isNotEmpty)
        ('${p['name'] ?? ''}'.trim(), '${p['phone']}'.trim()),
  ];
  if (people.isEmpty) {
    return Prompt(
      f,
      Icons.people,
      'Your favourite people',
      'Tap to choose them.',
      onTap: onChoose,
    );
  }
  return Tiles(
    f,
    people,
    tile: (person) {
      final (name, phone) = person;
      final words = name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
      final initials = words.take(2).map((w) => w.characters.first).join();
      return NamedTile(
        f,
        words.firstOrNull ?? phone,
        onTap: () => onOpen(name, phone),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: f.accent),
          child: Line(
            initials.isEmpty ? '?' : initials.toUpperCase(),
            f.onAccent,
            17,
          ),
        ),
      );
    },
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
  Face f, {
  required List<InstalledApp> shown,
  required VoidCallback onChoose,
  required void Function(InstalledApp app) onOpen,
}) => shown.isEmpty
    ? Prompt(
        f,
        Icons.apps,
        'Your apps, one tap away',
        'Tap to choose them.',
        onTap: onChoose,
      )
    : Tiles(
        f,
        shown,
        tile: (app) => NamedTile(
          f,
          app.label,
          onTap: () => onOpen(app),
          child: AppIconImage(app),
        ),
      );

/// The phone's switches, and what it says about itself.
Widget quickTogglesFace(
  Face f,
  DeviceInfo device, {
  required bool torch,
  bool wifi = false,
  bool bluetooth = false,
  bool data = false,
  bool location = false,
  required VoidCallback onTorch,
  required void Function(String panel) onOpenSettings,
}) {
  Widget panels(List<(String, String)> all) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      children: [
        for (final (i, (label, value)) in all.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: f.tint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Line(label, f.muted, 10), Line(value, f.fg, 13)],
              ),
            ),
          ),
        ],
      ],
    ),
  );

  return Tiles(
    f,
    [
      ('torch', 'Torch', Icons.flashlight_on, torch),
      ('wifi', 'Wi-Fi', Icons.wifi, wifi),
      ('bluetooth', 'Bluetooth', Icons.bluetooth, bluetooth),
      ('data', 'Data', Icons.signal_cellular_alt, data),
      ('location', 'Location', Icons.location_on, location),
    ],
    tile: (item) {
      final (key, label, icon, active) = item;
      // Android lets only the system flip the others, so a tap opens the
      // matching settings panel.
      void tap() => key == 'torch' ? onTorch() : onOpenSettings(key);
      return NamedTile(
        f,
        label,
        onTap: tap,
        child: RoundButton(
          icon,
          label,
          f,
          size: 48,
          filled: active,
          onTap: tap,
        ),
      );
    },
    below: [
      if (f.wide)
        panels([
          ('Storage free', device.storageFreeLabel),
          ('Battery', device.hasBattery ? device.batteryLabel : '—'),
          ('System', device.androidLabel),
        ]),
      if (f.tall)
        panels([('Phone', device.deviceLabel), ('Chip', device.chipLabel)]),
    ],
  );
}

/// Search engines the Search Bar can use. WebSearch.kt keeps the same.
const kSearchEngines = {
  'google': 'Google',
  'bing': 'Bing',
  'duckduckgo': 'DuckDuckGo',
  'brave': 'Brave',
  'ecosia': 'Ecosia',
  'yahoo': 'Yahoo',
};

/// The Google app, which searches by itself.
const kGoogleApp = 'com.google.android.googlequicksearchbox';

/// The engine a Search Bar uses, by name.
String searchEngineName(ContentMap c) => cStr(c, 'browser') == kGoogleApp
    ? 'Google'
    : kSearchEngines[cStr(c, 'engine')] ?? 'Google';

/// What the bar says before anything is typed.
String searchHint(ContentMap c) {
  final hint = cStr(c, 'hint').trim();
  // The default before it searched the phone.
  return hint.isEmpty || hint == 'Search widgets…'
      ? 'Search ${searchEngineName(c)}'
      : hint;
}

final _address = RegExp(
  r'^(https?://)?([\w-]+\.)+[a-z]{2,}(:\d+)?([/?#]\S*)?$',
  caseSensitive: false,
);

/// Whether [text] is a web address to open rather than words to look up.
bool looksLikeAddress(String text) => _address.hasMatch(text.trim());

Widget searchBarFace(
  Face f, {
  required VoidCallback onSearch,
  VoidCallback? onVoice,
}) {
  return Center(
    child: Tappable(
      onTap: onSearch,
      child: Container(
        height: 48,
        padding: const EdgeInsets.only(left: 16, right: 4),
        decoration: ShapeDecoration(
          color: f.tint,
          shape: const StadiumBorder(),
        ),
        child: Row(
          children: [
            Icon(Icons.search, size: 24, color: f.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Line(
                searchHint(f.content),
                f.muted,
                15,
                weight: FontWeight.w500,
              ),
            ),
            if (onVoice != null)
              Tappable(
                onTap: onVoice,
                child: Semantics(
                  label: 'Voice search',
                  child: SizedBox.square(
                    dimension: 40,
                    child: Icon(Icons.mic, size: 24, color: f.accent),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

Widget expenseSnapshotFace(
  Face f,
  DateTime now, {
  required VoidCallback onAdd,
}) {
  final expenses = cMaps(f.content, 'expenses');
  final totals = expenseTotals(expenses, now);
  final budget = cNum(f.content, 'weeklyBudget');
  String money(double v) => formatMoney(v, cStr(f.content, 'currency', '₦'));
  final week = money(totals.week);
  return Tappable(
    onTap: onAdd,
    child: FillColumn(
      children: [
        Line('Today', f.muted, 12),
        Line(money(totals.today), f.fg, f.wide ? 32 : 24),
        const SizedBox(height: 6),
        Line(
          expenses.isEmpty
              ? 'Tap to log what you spend'
              : budget > 0
              ? '$week of ${money(budget)} this week'
              : '$week this week',
          f.muted,
          12,
          maxLines: 2,
        ),
        if (budget > 0) ...[
          const SizedBox(height: 6),
          FaceBar(f, totals.week / budget),
        ],
      ],
    ),
  );
}

/// "7,248"
String grouped(int n) => formatMoney(n.toDouble(), '');

/// Today's steps from the phone. [steps] is null when there is no
/// count; [activityOn] says whether that is a missing permission.
Widget stepsActivityFace(
  Face f, {
  required int? steps,
  required bool activityOn,
  required VoidCallback onConnect,
  required VoidCallback onRetry,
}) {
  if (steps == null) {
    return Prompt(
      f,
      Icons.directions_walk,
      activityOn ? 'No steps yet' : 'Your steps today',
      activityOn
          ? 'They appear once you start walking.'
          : 'Tap to connect them.',
      onTap: activityOn ? onRetry : onConnect,
    );
  }
  final goal = cNum(f.content, 'goal', 8000).round().clamp(1, 1 << 30);
  final status = steps < goal
      ? '${grouped(goal - steps)} to go'
      : 'Goal reached';
  if (!f.wide) {
    return FillColumn(
      alignment: Alignment.center,
      centred: true,
      children: [
        Ring(
          f,
          steps / goal,
          74,
          child: Line(
            steps >= 1000 ? '${(steps / 1000).toStringAsFixed(1)}k' : '$steps',
            f.fg,
            16,
          ),
        ),
        const SizedBox(height: 4),
        Line(status, f.muted, 12),
      ],
    );
  }
  return Fill(
    child: Row(
      children: [
        Ring(
          f,
          steps / goal,
          84,
          child: Line('${steps * 100 ~/ goal}%', f.fg, 16),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Line(grouped(steps), f.fg, 32),
              Line('steps today', f.fg, 13),
              Line(status, f.muted, 12),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Glasses of water today against a goal: one tap adds one.
Widget waterTrackerFace(Face f, DateTime now, FaceUpdate update) {
  final goal = cNum(f.content, 'goal', 8).round().clamp(1, 99);
  final count = waterToday(f.content, now);
  void set(int value) =>
      update({'day': todayKey(now), 'count': value.clamp(0, 99)});
  final add = RoundButton(
    Icons.add,
    'Add a glass',
    f,
    filled: true,
    onTap: () => set(count + 1),
  );
  final ring = Ring(
    f,
    count / goal,
    f.wide ? 84 : 64,
    child: Icon(Icons.water_drop, size: f.wide ? 32 : 26, color: f.accent),
  );
  if (!f.wide) {
    return FillColumn(
      children: [
        Row(children: [ring, const Spacer(), add]),
        const SizedBox(height: 6),
        Line('$count of $goal glasses', f.fg, 13),
      ],
    );
  }
  return Fill(
    child: Row(
      children: [
        ring,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Line('$count of $goal', f.fg, 24),
              Line(
                count >= goal ? 'Goal reached' : 'glasses today',
                f.muted,
                12,
              ),
            ],
          ),
        ),
        RoundButton(
          Icons.remove,
          'Remove a glass',
          f,
          onTap: () => set(count - 1),
        ),
        const SizedBox(width: 8),
        add,
      ],
    ),
  );
}
