import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:widget/app/providers.dart';
import 'package:widget/core/storage/app_storage.dart';
import 'package:widget/features/wallpapers/data/pixabay_source.dart';
import 'package:widget/features/wallpapers/domain/wallpaper.dart';
import 'package:widget/features/wallpapers/presentation/wallpapers_screen.dart';

/// Answers like Pixabay: one accepted key, listed categories only.
class _Pixabay implements HttpClientAdapter {
  final requests = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options.uri);
    if (options.uri.queryParameters['key'] != 'good-key') {
      return ResponseBody.fromString(
        '[ERROR 400] Invalid or missing API key '
        '(https://pixabay.com/api/docs/).',
        400,
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'totalHits': 1,
        'hits': [
          if (options.uri.path == '/api/videos/')
            {
              'id': 7,
              'user': 'Ada',
              'tags': 'sea, waves',
              'pageURL': 'https://pixabay.com/videos/7/',
              'videos': {
                'medium': {'url': '', 'width': 0, 'height': 0},
                'small': {
                  'url': 'https://cdn.pixabay.com/small.mp4',
                  'thumbnail': 'https://cdn.pixabay.com/small.jpg',
                  'width': 1280,
                  'height': 720,
                },
              },
            },
        ],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Every value the API documentation accepts.
const _accepted = {
  'backgrounds', 'fashion', 'nature', 'science', 'education', 'feelings', //
  'health', 'people', 'religion', 'places', 'animals', 'industry',
  'computer', 'food', 'sports', 'transportation', 'travel', 'buildings',
  'business', 'music',
};

void main() {
  test('only offers categories Pixabay accepts', () {
    expect(_accepted, containsAll(kWallpaperCategories.keys));
  });

  testWidgets('photos and videos load without asking for a key', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await SharedPrefsStorage.create();
    final server = _Pixabay();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageProvider.overrideWithValue(storage),
          wallpaperSourceProvider.overrideWithValue(
            PixabaySource(
              storage,
              dio: Dio()..httpClientAdapter = server,
              apiKey: 'good-key',
            ),
          ),
        ],
        child: const MaterialApp(home: WallpapersScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('key'), findsNothing);
    expect(server.requests.single.path, '/api/');
    expect(server.requests.single.queryParameters['orientation'], 'vertical');

    await tester.tap(find.text('Videos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(server.requests.last.path, '/api/videos/');
    expect(find.text('by Ada'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle), findsOneWidget);
  });

  test('the app has a key of its own', () async {
    SharedPreferences.setMockInitialValues({});
    final server = _Pixabay();
    await PixabaySource(
      await SharedPrefsStorage.create(),
      dio: Dio()..httpClientAdapter = server,
    ).search();
    expect(server.requests.single.queryParameters['key'], isNotEmpty);
  });

  test('a video uses a size that exists', () async {
    SharedPreferences.setMockInitialValues({});
    final result = await PixabaySource(
      await SharedPrefsStorage.create(),
      dio: Dio()..httpClientAdapter = _Pixabay(),
      apiKey: 'good-key',
    ).search(kind: WallpaperKind.videos);
    final video = (result as WallpaperSuccess).page.items.single;
    expect(video.isVideo, isTrue);
    expect(video.videoUrl, 'https://cdn.pixabay.com/small.mp4');
    expect(video.previewUrl, 'https://cdn.pixabay.com/small.jpg');
    expect((video.width, video.height), (1280, 720));
    // Links expire, so favourites never keep them.
    expect(jsonEncode(video.toJson()), isNot(contains('cdn.pixabay')));
  });

  test('a rejected key is explained, not shown as a server error', () async {
    SharedPreferences.setMockInitialValues({});
    final source = PixabaySource(
      await SharedPrefsStorage.create(),
      dio: Dio()..httpClientAdapter = _Pixabay(),
      apiKey: 'old',
    );
    final result = await source.search();
    expect(result, isA<WallpaperFailure>());
    expect((result as WallpaperFailure).message, isNot(contains('old')));
    expect(result.message, contains('did not accept the app'));
  });
}
