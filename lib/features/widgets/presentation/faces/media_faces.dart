import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/device_data.dart';
import '../../domain/widget_content.dart';
import 'face_shared.dart';

int nowPlayingDuration(ContentMap c) {
  final tracks = cStrings(c, 'tracks');
  if (tracks.isEmpty) return 210;
  final index = cNum(c, 'index').toInt() % tracks.length;
  final safeIndex = index < 0 ? 0 : index;
  return parseTrackEntry(tracks[safeIndex]).durationSeconds;
}

int nowPlayingProgress(ContentMap c) {
  final total = nowPlayingDuration(c);
  var progress = cNum(c, 'progress').toInt();
  if (cBool(c, 'playing')) {
    final startedAt = cNum(c, 'startedAt').toInt();
    if (startedAt > 0) {
      progress += (DateTime.now().millisecondsSinceEpoch - startedAt) ~/ 1000;
    }
  }
  return progress.clamp(0, total);
}

Widget photoFrameFace(ContentMap c) => PhotoBox(
  url: cStr(c, 'url'),
  caption: cStr(c, 'caption'),
  shape: PhotoShape.fromName(cStr(c, 'shape', 'rounded')),
  gradient: const [Color(0xFFF2C14E), Color(0xFFE4572E), Color(0xFF1E3A4C)],
);

Widget photoSlideshowFace(
  ContentMap c,
  Color fg,
  Color accent,
  FaceUpdate update,
) {
  final urls = cStrings(c, 'urls');
  final captions = cStrings(c, 'captions');
  final count = math.max(urls.length, 1);
  final index = cNum(c, 'index').toInt() % count;
  final shape = PhotoShape.fromName(cStr(c, 'shape', 'rounded'));
  final gradients = [
    const [Color(0xFF1E3A4C), Color(0xFF0E8A86)],
    const [Color(0xFFF2C14E), Color(0xFFE4572E)],
    const [Color(0xFF3A2E14), Color(0xFFF0A202)],
    const [Color(0xFF14332E), Color(0xFF57A773)],
  ];
  return InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: () => update({'index': (index + 1) % count}),
    child: Stack(
      fit: StackFit.expand,
      children: [
        PhotoBox(
          url: index < urls.length ? urls[index] : '',
          caption: index < captions.length ? captions[index] : '',
          shape: shape,
          gradient: gradients[index % gradients.length],
        ),
        if (count > 1)
          Positioned(
            right: 10,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < count; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      width: i == index ? 14 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == index
                            ? accent
                            : Colors.white.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

Widget nowPlayingFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  FaceUpdate update, {
  DeviceMediaState deviceMedia = const DeviceMediaState(),
  VoidCallback? onMediaAction,
}) {
  final tracks = cStrings(c, 'tracks');
  final list = tracks.isEmpty ? ['No track|Edit in the editor'] : tracks;
  final index = cNum(c, 'index').toInt() % list.length;
  final localTrack = parseTrackEntry(list[index < 0 ? 0 : index]);
  final useDevice = deviceMedia.hasSession;
  final trackTitle = useDevice ? deviceMedia.title : localTrack.title;
  final trackArtist = useDevice
      ? (deviceMedia.artist.isEmpty ? 'Unknown artist' : deviceMedia.artist)
      : localTrack.artist;
  final playing = useDevice ? deviceMedia.playing : cBool(c, 'playing');
  final total = useDevice
      ? (deviceMedia.durationSeconds > 0 ? deviceMedia.durationSeconds : 210)
      : localTrack.durationSeconds;
  final progress = useDevice
      ? deviceMedia.positionSeconds.clamp(0, total)
      : nowPlayingProgress(c);
  final sourceLabel = useDevice ? 'Device media' : 'Sample playlist';

  void goTo(int i) {
    if (useDevice) {
      unawaited(
        DeviceDataBridge.sendMediaKey(i > index ? 'next' : 'previous')
            .then((_) => onMediaAction?.call()),
      );
      return;
    }
    update({
      'index': (i % list.length + list.length) % list.length,
      'progress': 0,
      'startedAt': playing ? DateTime.now().millisecondsSinceEpoch : 0,
    });
  }

  void togglePlay() {
    if (useDevice) {
      unawaited(
        DeviceDataBridge.sendMediaKey('play_pause')
            .then((_) => onMediaAction?.call()),
      );
      return;
    }
    update(
      playing
          ? {'playing': false, 'progress': progress, 'startedAt': 0}
          : {
              'playing': true,
              'progress': progress >= total ? 0 : progress,
              'startedAt': DateTime.now().millisecondsSinceEpoch,
            },
    );
  }

  final artwork = Container(
    width: size == '4x4' ? 112 : 68,
    height: size == '4x4' ? 112 : 68,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size == '4x4' ? 22 : 16),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(accent, Colors.black, 0.4)!, accent],
      ),
    ),
    child: Icon(
      Icons.music_note,
      color: onColor(accent),
      size: size == '4x4' ? 44 : 28,
    ),
  );

  if (size == '2x2') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  colors: [Color.lerp(accent, Colors.black, 0.4)!, accent],
                ),
              ),
              child: Icon(Icons.music_note, color: onColor(accent), size: 22),
            ),
            const Spacer(),
            IconButton.filled(
              icon: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              ),
              tooltip: playing ? 'Pause' : 'Play',
              visualDensity: VisualDensity.compact,
              onPressed: togglePlay,
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              trackTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(fg, 15, FontWeight.w800),
            ),
            Text(
              trackArtist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(muted, 12),
            ),
          ],
        ),
        SampleFootnote(sourceLabel, color: muted),
      ],
    );
  }

  if (size == '4x4') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        artwork,
        const SizedBox(height: 14),
        Text(
          trackTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(fg, 20, FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          trackArtist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(muted, 14),
        ),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: total > 0 ? progress / total : 0,
            minHeight: 6,
            backgroundColor: fg.withValues(alpha: 0.12),
            color: accent,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${two(progress ~/ 60)}:${two(progress % 60)}',
              style: faceStyle(muted, 11, FontWeight.w700, const [
                FontFeature.tabularFigures(),
              ]),
            ),
            SampleFootnote(sourceLabel, color: muted),
            Text(
              '${two(total ~/ 60)}:${two(total % 60)}',
              style: faceStyle(muted, 11, FontWeight.w700, const [
                FontFeature.tabularFigures(),
              ]),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: Icon(Icons.skip_previous_rounded, color: fg, size: 30),
              tooltip: 'Previous',
              onPressed: () => goTo(index - 1),
            ),
            const SizedBox(width: 12),
            IconButton.filled(
              icon: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 30,
              ),
              tooltip: playing ? 'Pause' : 'Play',
              onPressed: togglePlay,
            ),
            const SizedBox(width: 12),
            IconButton(
              icon: Icon(Icons.skip_next_rounded, color: fg, size: 30),
              tooltip: 'Next',
              onPressed: () => goTo(index + 1),
            ),
          ],
        ),
      ],
    );
  }

  return Row(
    children: [
      artwork,
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              trackTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(fg, 16, FontWeight.w800),
            ),
            Text(
              trackArtist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(muted, 13),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: total > 0 ? progress / total : 0,
                minHeight: 5,
                backgroundColor: fg.withValues(alpha: 0.12),
                color: accent,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${two(progress ~/ 60)}:${two(progress % 60)} / '
                  '${two(total ~/ 60)}:${two(total % 60)}',
                  style: faceStyle(muted, 11, FontWeight.w600, const [
                    FontFeature.tabularFigures(),
                  ]),
                ),
                const SizedBox(width: 6),
                Flexible(child: SampleFootnote(sourceLabel, color: muted)),
              ],
            ),
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.skip_previous_rounded, color: fg),
                  tooltip: 'Previous',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => goTo(index - 1),
                ),
                IconButton.filled(
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  tooltip: playing ? 'Pause' : 'Play',
                  visualDensity: VisualDensity.compact,
                  onPressed: togglePlay,
                ),
                IconButton(
                  icon: Icon(Icons.skip_next_rounded, color: fg),
                  tooltip: 'Next',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => goTo(index + 1),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}
