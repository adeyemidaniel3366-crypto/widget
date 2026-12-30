import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../domain/wallpaper.dart';

/// Plays a clip silently in a loop, the way a moving wallpaper would.
/// Its still picture shows until it is ready, and a tap pauses it.
class WallpaperVideo extends StatefulWidget {
  const WallpaperVideo({super.key, required this.item});
  final WallpaperItem item;

  @override
  State<WallpaperVideo> createState() => _WallpaperVideoState();
}

class _WallpaperVideoState extends State<WallpaperVideo> {
  late VideoPlayerController _player;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _initPlayer(widget.item.videoUrl);
  }

  void _initPlayer(String url) {
    _failed = false;
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(url),
      // Leaves the user's music alone.
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _player = controller;
    unawaited(_start(controller));
  }

  @override
  void didUpdateWidget(WallpaperVideo old) {
    super.didUpdateWidget(old);
    if (old.item.videoUrl != widget.item.videoUrl) {
      unawaited(_player.dispose());
      _initPlayer(widget.item.videoUrl);
    }
  }

  Future<void> _start(VideoPlayerController controller) async {
    try {
      await controller.initialize();
      if (!mounted || controller != _player) return;
      await controller.setVolume(0);
      if (!mounted || controller != _player) return;
      await controller.setLooping(true);
      if (!mounted || controller != _player) return;
      setState(() {});
      if (!MediaQuery.disableAnimationsOf(context)) await controller.play();
    } catch (_) {
      if (mounted && controller == _player) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: AspectRatio(
        aspectRatio: item.width > 0 && item.height > 0
            ? item.width / item.height
            : 16 / 9,
        child: ValueListenableBuilder(
          valueListenable: _player,
          builder: (context, video, _) => Semantics(
            button: true,
            label: video.isPlaying ? 'Pause video' : 'Play video',
            child: GestureDetector(
              onTap: !video.isInitialized
                  ? null
                  : video.isPlaying
                  ? _player.pause
                  : _player.play,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (video.isInitialized)
                    VideoPlayer(_player)
                  else
                    CachedNetworkImage(
                      imageUrl: item.imageUrl,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) =>
                          const ColoredBox(color: Color(0xFF1C1B19)),
                    ),
                  if (_failed || video.hasError)
                    const Center(
                      child: Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'This video could not be played. '
                            'Check your connection.',
                          ),
                        ),
                      ),
                    )
                  else if (!video.isInitialized)
                    const Center(child: CircularProgressIndicator())
                  else if (!video.isPlaying)
                    const Center(
                      child: Icon(
                        Icons.play_circle,
                        size: 64,
                        color: Colors.white,
                        shadows: [Shadow(blurRadius: 16)],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
