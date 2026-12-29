import 'package:material_ui/material_ui.dart';

import '../../domain/widget_content.dart';
import 'face_shared.dart';

Widget tasksFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  FaceUpdate update,
) {
  final items = cMaps(c, 'items');
  if (items.isEmpty) {
    return Center(
      child: Text(
        'No tasks yet.\nAdd some in the editor.',
        textAlign: TextAlign.center,
        style: faceStyle(muted, 14),
      ),
    );
  }
  final doneCount = items.where((i) => i['done'] == true).length;
  final maxVisible = size == '2x2' ? 3 : (size == '4x4' ? 8 : 4);
  final visible = items.take(maxVisible).toList();
  final overflow = items.length - visible.length;

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Tasks · $doneCount/${items.length} done',
              style: faceStyle(muted, 12, FontWeight.w800),
            ),
          ),
          if (doneCount > 0 && size != '2x2')
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => update({
                'items': [
                  for (final item in items)
                    if (item['done'] != true) item,
                ],
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  'Clear done',
                  style: faceStyle(accentInk(accent, fg), 12, FontWeight.w800),
                ),
              ),
            ),
        ],
      ),
      if (size == '4x4') ...[
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: items.isEmpty ? 0 : doneCount / items.length,
            minHeight: 5,
            backgroundColor: fg.withValues(alpha: 0.12),
            color: accent,
          ),
        ),
      ],
      const SizedBox(height: 4),
      Expanded(
        child: ListView.builder(
          padding: EdgeInsets.zero,
          itemCount: visible.length,
          itemBuilder: (context, i) {
            final item = visible[i];
            final done = item['done'] == true;
            return Semantics(
              checked: done,
              label: '${item['text'] ?? 'Task'}',
              child: InkWell(
                onTap: () {
                  final next = [
                    for (var j = 0; j < items.length; j++)
                      j == i ? {...items[j], 'done': !done} : items[j],
                  ];
                  update({'items': next});
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: done ? accent : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: done ? accent : muted,
                              width: 1.6,
                            ),
                          ),
                          child: done
                              ? Icon(
                                  Icons.check,
                                  size: 15,
                                  color: onColor(accent),
                                )
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${item['text'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: done ? muted : fg,
                              fontWeight: FontWeight.w700,
                              decoration: done
                                  ? TextDecoration.lineThrough
                                  : null,
                              decorationColor: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      if (overflow > 0) Text('+$overflow more', style: faceStyle(muted, 11)),
    ],
  );
}

Widget pinnedNoteFace(ContentMap c, String size) {
  final paper = cStr(c, 'paper', 'cream');
  final textSize = cStr(c, 'textSize', 'medium');
  final (bg, titleColor, bodyColor) = switch (paper) {
    'white' => (
      const Color(0xFFFFFFFF),
      const Color(0xFF6B655B),
      const Color(0xFF1C1B19),
    ),
    'kraft' => (
      const Color(0xFFE0C49A),
      const Color(0xFF5D4220),
      const Color(0xFF2D1E0C),
    ),
    'slate' => (
      const Color(0xFF242830),
      const Color(0xFF9EA7B8),
      const Color(0xFFF1F3F7),
    ),
    _ => (
      const Color(0xFFF6E7C1),
      const Color(0xFF8A6232),
      const Color(0xFF3A2A16),
    ),
  };

  final fontSize = switch (textSize) {
    'small' => 14.0,
    'large' => 22.0,
    _ => 18.0,
  };
  final rawBody = cStr(c, 'body');
  final body = rawBody.trim().isEmpty ? 'Tap to add your note' : rawBody;
  final isPlaceholder = rawBody.trim().isEmpty;

  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    color: bg,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          cStr(c, 'title', 'NOTE').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: titleColor,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.6,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 6),
        Flexible(
          child: Text(
            body,
            overflow: TextOverflow.ellipsis,
            maxLines: size == '4x4' ? 10 : (size == '2x2' ? 4 : 5),
            style: TextStyle(
              color: isPlaceholder ? titleColor : bodyColor,
              fontWeight: FontWeight.w700,
              fontStyle: isPlaceholder ? FontStyle.italic : FontStyle.normal,
              fontSize: fontSize,
              height: 1.2,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Five minutes, or fifteen after every fourth session.
int breakSeconds(int sessions) =>
    (sessions > 0 && sessions % 4 == 0 ? 15 : 5) * 60;

/// How many of the four session dots are lit.
int pomodoroDots(int sessions, {required bool onBreak}) =>
    onBreak && sessions > 0 && sessions % 4 == 0 ? 4 : sessions % 4;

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

Widget pomodoroFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  FaceUpdate update,
) {
  final minutes = cNum(c, 'minutes', 25).round().clamp(1, 180);
  final running = cBool(c, 'running');
  final sessions = cNum(c, 'sessions').round().clamp(0, 1 << 20);
  var remaining = cNum(c, 'remaining', minutes * 60).round();
  if (running) {
    final endsAt = cNum(c, 'endsAt').toInt();
    if (endsAt > 0) {
      remaining = ((endsAt - DateTime.now().millisecondsSinceEpoch) / 1000)
          .ceil()
          .clamp(0, 180 * 60);
    }
  }
  final label = '${two(remaining ~/ 60)}:${two(remaining % 60)}';
  final onBreak = cBool(c, 'onBreak');
  final total = onBreak ? breakSeconds(sessions) : minutes * 60;
  final fraction = remaining / total;
  // The break has its own colour, so a glance says which one it is.
  final tone = onBreak ? const Color(0xFF2FA58E) : accent;

  void toggleRun() {
    if (running) {
      update({'running': false, 'remaining': remaining, 'endsAt': 0});
    } else {
      final startFrom = remaining == 0 ? total : remaining;
      update({
        'running': true,
        'remaining': startFrom,
        'endsAt': DateTime.now().millisecondsSinceEpoch + startFrom * 1000,
      });
    }
  }

  void reset([int? newMinutes]) {
    final m = newMinutes ?? minutes;
    update({
      'minutes': m,
      'running': false,
      'remaining': m * 60,
      'endsAt': 0,
      'onBreak': false,
    });
  }

  if (size == '2x2') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Ring(
          fraction: fraction,
          color: tone,
          track: fg.withValues(alpha: 0.12),
          label: label,
          fg: fg,
          labelSize: 20,
          size: 92,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filled(
              icon: Icon(
                running ? Icons.pause_rounded : Icons.play_arrow_rounded,
              ),
              tooltip: running ? 'Pause' : 'Start',
              visualDensity: VisualDensity.compact,
              onPressed: toggleRun,
            ),
            const SizedBox(width: 4),
            IconButton.outlined(
              icon: const Icon(Icons.restart_alt),
              tooltip: 'Reset',
              visualDensity: VisualDensity.compact,
              onPressed: () => reset(),
            ),
          ],
        ),
      ],
    );
  }

  final controls = Row(
    children: [
      Ring(
        fraction: fraction,
        color: tone,
        track: fg.withValues(alpha: 0.12),
        label: label,
        fg: fg,
        labelSize: 26,
        size: 124,
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              onBreak ? 'Break, ${total ~/ 60} min' : 'Focus, $minutes min',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(fg, 18, FontWeight.w800),
            ),
            Row(
              children: [
                Flexible(
                  child: Text(
                    running
                        ? 'Running'
                        : remaining == total
                        ? 'Ready'
                        : 'Paused',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: faceStyle(muted, 13),
                  ),
                ),
                ...[
                  const SizedBox(width: 10),
                  // Four sessions, then the long break.
                  for (var i = 0; i < 4; i++)
                    Container(
                      margin: const EdgeInsets.only(right: 3),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i < pomodoroDots(sessions, onBreak: onBreak)
                            ? tone
                            : fg.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton.filled(
                  icon: Icon(
                    running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  tooltip: running ? 'Pause' : 'Start',
                  onPressed: toggleRun,
                ),
                const SizedBox(width: 6),
                IconButton.outlined(
                  icon: const Icon(Icons.restart_alt),
                  tooltip: 'Reset',
                  onPressed: () => reset(),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );

  if (size != '4x4') return controls;

  return Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      controls,
      const SizedBox(height: 18),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final preset in const [15, 25, 50]) ...[
            if (preset != 15) const SizedBox(width: 8),
            ActionChip(
              label: Text('${preset}m'),
              backgroundColor: minutes == preset
                  ? accent.withValues(alpha: 0.22)
                  : fg.withValues(alpha: 0.08),
              side: BorderSide(
                color: minutes == preset ? accent : fg.withValues(alpha: 0.14),
              ),
              labelStyle: faceStyle(
                minutes == preset ? accentInk(accent, fg) : fg,
                12,
                FontWeight.w800,
              ),
              onPressed: () => reset(preset),
            ),
          ],
        ],
      ),
    ],
  );
}
