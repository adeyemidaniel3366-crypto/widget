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
      jsonEncode({'total': 0, 'totalHits': 0, 'hits': <Object>[]}),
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

  testWidgets('connecting a key loads wallpapers and remembers it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await SharedPrefsStorage.create();
    final server = _Pixabay();
    final dio = Dio()..httpClientAdapter = server;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageProvider.overrideWithValue(storage),
          pixabayFactoryProvider.overrideWithValue(
            (key) => PixabaySource(storage, dio: dio, apiKey: key),
          ),
        ],
        child: const MaterialApp(home: WallpapersScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Connect Pixabay'), findsOneWidget);
    expect(server.requests, isEmpty);

    await tester.enterText(find.byType(TextField), 'wrong');
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(find.textContaining('did not accept this key'), findsOneWidget);
    expect(await storage.loadPixabayKey(), '');

    await tester.enterText(find.byType(TextField), '  good-key ');
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(find.text('Connect Pixabay'), findsNothing);
    expect(find.text('Nature'), findsOneWidget);
    expect(await storage.loadPixabayKey(), 'good-key');
    expect(server.requests.last.queryParameters['orientation'], 'vertical');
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
    expect(result.message, contains('did not accept this key'));
  });
}
