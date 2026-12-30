import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/features/wallpapers/domain/wallpaper.dart';
import 'package:widget/features/wallpapers/presentation/wallpaper_actions.dart';

const _page = 'https://pixabay.com/photos/lake-1/';

void main() {
  late List<MethodCall> calls;
  late List<String> fetched;
  var canSave = true;
  var picked = <String>[];

  Future<void> show(
    WidgetTester tester, {
    bool publicDomain = false,
    bool video = false,
  }) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    calls = [];
    fetched = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('material0/actions'),
      (call) async {
        calls.add(call);
        return switch (call.method) {
          'pickImages' => picked,
          'savePicture' => canSave,
          _ => true,
        };
      },
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          photoBytesProvider.overrideWithValue((url) async {
            fetched.add(url);
            return Uint8List.fromList([1, 2, 3]);
          }),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: WallpaperActions(
              item: WallpaperItem(
                id: '1',
                previewUrl: '',
                imageUrl: 'https://pixabay.com/get/large.jpg',
                pageUrl: _page,
                contributor: 'Ada',
                tags: 'lake',
                width: 1,
                height: 2,
                videoUrl: video ? 'https://cdn.pixabay.com/a.mp4' : '',
                publicDomain: publicDomain,
              ),
            ),
          ),
        ),
      ),
    );
  }

  tearDown(() {
    canSave = true;
    picked = [];
  });

  testWidgets('a public domain photo is saved and set in the app', (
    tester,
  ) async {
    await show(tester, publicDomain: true);
    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'savePicture');
    expect(find.textContaining('Saved to your gallery'), findsOneWidget);

    await tester.tap(find.text('Set as wallpaper'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lock screen'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'setWallpaper');
    expect(calls.last.arguments, containsPair('lock', true));
    expect(calls.last.arguments, containsPair('home', false));
    expect(find.text('Wallpaper set.'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a phone that cannot save gets the Pixabay page', (tester) async {
    canSave = false;
    await show(tester, publicDomain: true);
    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'openWebPage');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a newer photo comes from Pixabay, then the gallery', (
    tester,
  ) async {
    final photo = File('${Directory.systemTemp.path}/picked_wallpaper.jpg')
      ..writeAsBytesSync([1]);
    picked = [photo.path];
    await show(tester);
    await tester.tap(find.text('Download from Pixabay'));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'openWebPage');
    expect(calls.single.arguments, {'url': _page});

    await tester.tap(find.text('Set as wallpaper'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() async {
      await tester.tap(find.text('Both'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(calls.last.method, 'setWallpaper');
    expect(calls.last.arguments, containsPair('path', photo.path));
    expect(calls.last.arguments, containsPair('home', true));
    expect(calls.last.arguments, containsPair('lock', true));
    // The app never fetches these itself, and leaves no copy behind.
    expect(fetched, isEmpty);
    expect(photo.existsSync(), isFalse);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a video can be downloaded but not set', (tester) async {
    await show(tester, video: true);
    expect(find.text('Download from Pixabay'), findsOneWidget);
    expect(find.text('Set as wallpaper'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
