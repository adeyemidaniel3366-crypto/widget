import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/device_data.dart';
import '../../domain/widget_content.dart';
import 'face_shared.dart';

const _photoGradients = [
  [Color(0xFFF2C14E), Color(0xFFE4572E), Color(0xFF1E3A4C)],
  [Color(0xFF1E3A4C), Color(0xFF0E8A86)],
  [Color(0xFF3A2E14), Color(0xFFF0A202)],
  [Color(0xFF14332E), Color(0xFF57A773)],
];

/// Shown until photos are chosen; the whole face opens the gallery.
class _ChoosePhotos extends StatelessWidget {
  const _ChoosePhotos({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          PhotoBox(url: '', caption: '', gradient: _photoGradients.first),
          Center(
            child: Container(
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xB3101114),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.add_photo_alternate_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: faceStyle(Colors.white, 14, FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget photoFrameFace(ContentMap c, {required VoidCallback onChoose}) {
  final url = cStr(c, 'url');
  if (url.trim().isEmpty) {
    return _ChoosePhotos(label: 'Choose a photo', onTap: onChoose);
  }
  return PhotoBox(
    url: url,
    caption: cStr(c, 'caption'),
    shape: PhotoShape.fromName(cStr(c, 'shape', 'rounded')),
    gradient: _photoGradients.first,
  );
}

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

Widget photoSlideshowFace(
  ContentMap c,
  Color accent,
  FaceUpdate update, {
  required VoidCallback onChoose,
}) {
  final photos = slideshowPhotos(c);
  if (photos.isEmpty) {
    return _ChoosePhotos(label: 'Choose photos', onTap: onChoose);
  }
  final count = photos.length;
  final index = cNum(c, 'index').toInt() % count;
  return InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: () => update({'index': (index + 1) % count}),
    child: Stack(
      fit: StackFit.expand,
      children: [
        PhotoBox(
          url: photos[index].url,
          caption: photos[index].caption,
          shape: PhotoShape.fromName(cStr(c, 'shape', 'rounded')),
          gradient: _photoGradients[index % _photoGradients.length],
        ),
        if (count > 1)
          Positioned(
            right: 10,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '${index + 1} of $count',
                style: faceStyle(Colors.white, 12, FontWeight.w800),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Whatever is playing on the phone, with working controls.
Widget nowPlayingFace(
  Color fg,
  Color accent,
  Color muted,
  String size, {
  required DeviceMediaState media,
  required Uint8List? art,
  required VoidCallback onConnect,
  required VoidCallback onOpenMusic,
  required void Function(String command) onCommand,
}) {
  if (!media.hasSession) {
    final connected = media.hasAccess;
    return ConnectFace(
      icon: connected ? Icons.music_off_outlined : Icons.library_music_outlined,
      title: connected ? 'Nothing playing' : 'Music from any app',
      body: connected
          ? 'Start a song and it shows up here.'
          : 'Android calls this notification access. Only the current '
                'track is read.',
      action: connected ? 'Open music' : 'Connect',
      onAction: connected ? onOpenMusic : onConnect,
      fg: fg,
      accent: accent,
      muted: muted,
      size: size,
    );
  }
  final trackTitle = media.title;
  final trackArtist = media.artist.isEmpty ? media.app : media.artist;
  final playing = media.playing;
  // Live streams report no duration, so there is no bar to draw.
  final total = media.durationSeconds;
  final progress = total > 0
      ? media.positionSeconds.clamp(0, total)
      : media.positionSeconds;
  final sourceLabel = media.app;
  void togglePlay() => onCommand(playing ? 'pause' : 'play');

  Widget cover(double side, double radius) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: art != null
        ? Image.memory(
            art,
            width: side,
            height: side,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            excludeFromSemantics: true,
          )
        : Container(
            width: side,
            height: side,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(accent, Colors.black, 0.4)!, accent],
              ),
            ),
            child: Icon(
              Icons.music_note,
              color: onColor(accent),
              size: side * 0.42,
            ),
          ),
  );

  Widget playButton({double? iconSize}) => IconButton.filled(
    style: IconButton.styleFrom(
      backgroundColor: accent,
      foregroundColor: onColor(accent),
    ),
    icon: Icon(
      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
      size: iconSize,
    ),
    tooltip: playing ? 'Pause' : 'Play',
    onPressed: togglePlay,
  );

  String clock(int s) => '${two(s ~/ 60)}:${two(s % 60)}';

  final artwork = size == '4x4' ? cover(120, 24) : cover(76, 18);

  if (size == '2x2') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [cover(52, 14), const Spacer(), playButton()]),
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
        if (total > 0) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress / total,
              minHeight: 6,
              backgroundColor: fg.withValues(alpha: 0.12),
              color: accent,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              clock(progress),
              style: faceStyle(muted, 11, FontWeight.w700, const [
                FontFeature.tabularFigures(),
              ]),
            ),
            Flexible(child: SampleFootnote(sourceLabel, color: muted)),
            Text(
              total > 0 ? clock(total) : 'Live',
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
              onPressed: () => onCommand('previous'),
            ),
            const SizedBox(width: 12),
            playButton(iconSize: 30),
            const SizedBox(width: 12),
            IconButton(
              icon: Icon(Icons.skip_next_rounded, color: fg, size: 30),
              tooltip: 'Next',
              onPressed: () => onCommand('next'),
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
            if (total > 0) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress / total,
                  minHeight: 5,
                  backgroundColor: fg.withValues(alpha: 0.12),
                  color: accent,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${clock(progress)} / ${clock(total)}',
                style: faceStyle(muted, 11, FontWeight.w600, const [
                  FontFeature.tabularFigures(),
                ]),
              ),
            ],
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.skip_previous_rounded, color: fg),
                  tooltip: 'Previous',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onCommand('previous'),
                ),
                playButton(),
                IconButton(
                  icon: Icon(Icons.skip_next_rounded, color: fg),
                  tooltip: 'Next',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onCommand('next'),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}
