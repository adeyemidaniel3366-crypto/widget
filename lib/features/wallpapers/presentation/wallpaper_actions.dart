import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/platform/platform_actions.dart';
import '../domain/wallpaper.dart';

/// Fetches one photo the user asked for.
final photoBytesProvider = Provider<Future<Uint8List> Function(String url)>((
  ref,
) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  ref.onDispose(dio.close);
  return (url) async {
    final response = await dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    final data = response.data;
    if (data == null) throw StateError('Empty image response');
    return Uint8List.fromList(data);
  };
});

enum _Screen { home, lock, both }

/// Download and set-as-wallpaper for one Pixabay item.
///
/// Public domain photos are saved and set right here. Pixabay's terms do
/// not let an app hand out the others unchanged, so those are downloaded
/// from Pixabay itself, and then set from the phone's gallery.
class WallpaperActions extends ConsumerStatefulWidget {
  const WallpaperActions({super.key, required this.item});
  final WallpaperItem item;

  @override
  ConsumerState<WallpaperActions> createState() => _WallpaperActionsState();
}

class _WallpaperActionsState extends ConsumerState<WallpaperActions> {
  bool _busy = false;
  bool _picking = false;

  WallpaperItem get item => widget.item;
  bool get _direct => item.publicDomain && !item.isVideo;

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() work) async {
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await work();
    } on DioException {
      _say('Could not download the photo. Check your connection.');
    } catch (_) {
      _say('That did not work. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPixabay() async {
    if (await PlatformActions.openWebPage(item.pageUrl)) return;
    await Clipboard.setData(ClipboardData(text: item.pageUrl));
    _say('Link copied. Paste it in your browser to download from Pixabay.');
  }

  Future<void> _save() async {
    final bytes = await ref.read(photoBytesProvider)(item.imageUrl);
    if (await PlatformActions.savePicture(bytes, 'pixabay-${item.id}')) {
      _say('Saved to your gallery, in the Material 0 album.');
    } else {
      // Android 9 and older, and the web preview.
      await _openPixabay();
    }
  }

  Future<void> _setDirect() async {
    if (_busy || _picking) return;
    _picking = true;
    final _Screen? screen;
    try {
      screen = await _askScreen();
    } finally {
      _picking = false;
    }
    if (screen == null || !mounted) return;
    final chosen = screen;
    await _run(() async {
      final bytes = await ref.read(photoBytesProvider)(item.imageUrl);
      if (!mounted) return;
      await _apply(chosen, bytes: bytes);
    });
  }

  Future<void> _setFromGallery() async {
    if (_busy || _picking) return;
    _picking = true;
    List<String>? picked;
    _Screen? screen;
    try {
      picked = await PlatformActions.pickImages(maxSide: 3200);
      if (picked == null || picked.isEmpty || !mounted) return;
      screen = await _askScreen();
    } finally {
      _picking = false;
    }
    final chosen = screen;
    final path = picked.firstOrNull;
    try {
      if (chosen != null && path != null && mounted) {
        await _run(() => _apply(chosen, path: path));
      }
    } finally {
      // Android keeps its own copy of the wallpaper.
      if (path != null) {
        await File(path).delete().catchError((_) => File(''));
      }
    }
  }

  Future<void> _apply(_Screen screen, {Uint8List? bytes, String? path}) async {
    final done = await PlatformActions.setWallpaper(
      bytes: bytes,
      path: path,
      home: screen != _Screen.lock,
      lock: screen != _Screen.home,
    );
    _say(done ? 'Wallpaper set.' : 'Your phone did not accept the wallpaper.');
  }

  Future<_Screen?> _askScreen() async {
    if (!mounted) return null;
    return showDialog<_Screen>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Set as wallpaper'),
        children: [
          for (final (screen, icon, label) in const [
            (_Screen.home, Icons.home, 'Home screen'),
            (_Screen.lock, Icons.lock, 'Lock screen'),
            (_Screen.both, Icons.smartphone, 'Both'),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () => Navigator.pop(context, screen),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final onPhone = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: _busy ? null : () => _run(_direct ? _save : _openPixabay),
          icon: Icon(_direct ? Icons.download : Icons.open_in_new),
          label: Text(_direct ? 'Download' : 'Download from Pixabay'),
        ),
        if (onPhone && !item.isVideo) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : (_direct ? _setDirect : _setFromGallery),
            icon: const Icon(Icons.wallpaper),
            label: const Text('Set as wallpaper'),
          ),
        ],
        const SizedBox(height: 12),
        Text(switch ((_direct, item.isVideo, onPhone)) {
          (true, _, _) => 'Public domain: free to save and use.',
          (_, false, true) =>
            'The free download opens on Pixabay in your browser. Come back '
                'and tap Set as wallpaper to choose the photo you saved.',
          _ => 'The free download opens on Pixabay in your browser.',
        }, style: Theme.of(context).textTheme.bodySmall),
        if (_busy) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
      ],
    );
  }
}
