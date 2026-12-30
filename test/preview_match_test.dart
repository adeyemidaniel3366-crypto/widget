import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/core/device/device_info.dart';
import 'package:widget/core/device/device_info_provider.dart';
import 'package:widget/core/platform/device_data.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/core/weather/open_meteo_weather_service.dart';
import 'package:widget/features/widgets/domain/widget_catalog.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/domain/widget_content.dart';
import 'package:widget/features/widgets/presentation/device_sources.dart';
import 'package:widget/features/widgets/presentation/widget_preview.dart';

// The previews in the app must look like the widgets on the home screen.
// Android's own drawings of those are in res/drawable-nodpi (see
// HomeScreenWidgetsTest.renderPreviews); this draws each preview with the
// same content and compares the two.
//
// PREVIEW_SHOTS=<dir> keeps the drawings.

const _native = 'android/app/src/main/res/drawable-nodpi';
final _today = todayKey(DateTime.now());

final _content = <String, ContentMap>{
  'tasks': {
    'items': [
      {'text': 'Reply to Ada', 'done': true},
      {'text': 'Pick up parcel'},
      {'text': 'Water the plants'},
    ],
  },
  'pinned_note': {'title': 'NOTE', 'body': 'Buy plant milk'},
  'habit_streak': {
    'name': 'Read 10 pages',
    'checkins': [
      for (var i = 1; i < 5; i++)
        todayKey(DateTime.now().subtract(Duration(days: i))),
    ],
  },
  'daily_quote': {'quote': 'Small steps, every day.', 'author': 'Daily quote'},
  'countdown': {
    'title': 'Trip to Accra',
    'start': todayKey(DateTime.now().subtract(const Duration(days: 24))),
    'target': todayKey(DateTime.now().add(const Duration(days: 36))),
  },
  'water_tracker': {'goal': 8, 'day': _today, 'count': 5},
  'expense_snapshot': {
    'currency': '₦',
    'weeklyBudget': 50000,
    'expenses': [
      {'amount': 12500, 'date': _today},
    ],
  },
  'favourite_contacts': {
    'contacts': [
      for (final name in ['Ada Obi', 'Tunde', 'Chioma Eze'])
        {'name': name, 'phone': '+234 800 000 0000'},
    ],
  },
};

class _Phone implements DeviceInfoService {
  @override
  Future<DeviceInfo> fetch() async => const DeviceInfo(
    source: DeviceInfoSource.android,
    batteryLevel: 78,
    isCharging: true,
    storageFreeBytes: 42000000000,
    storageTotalBytes: 64000000000,
    androidVersion: '14',
    deviceModel: 'robolectric',
    chip: 'unknown',
  );
}

Future<void> _loadFonts() async {
  final flutter =
      Platform.environment['FLUTTER_ROOT'] ??
      Platform.resolvedExecutable.split('/bin/cache/').first;
  final fonts = '$flutter/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(File('$fonts/$name').readAsBytesSync());
  final roboto = FontLoader('Roboto');
  for (final style in ['Regular', 'Medium', 'Bold', 'BoldItalic']) {
    roboto.addFont(read('Roboto-$style.ttf'));
  }
  await roboto.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(read('MaterialIcons-Regular.otf'))).load();
}

/// The preview of [id] at its home-screen size, two pixels to the dp.
Future<ui.Image> _draw(WidgetTester tester, String id, String size) async {
  final key = GlobalKey();
  final now = DateTime.now();
  final day = DateTime(now.year, now.month, now.day);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        deviceInfoServiceProvider.overrideWithValue(_Phone()),
        deviceStepsProvider.overrideWith((ref) async => 6240),
        // Like the native pictures: the phone can listen.
        canVoiceSearchProvider.overrideWith((ref) async => true),
        deviceMediaProvider.overrideWith(
          (ref) async => const DeviceMediaState(
            hasAccess: true,
            hasSession: true,
            title: 'Song title',
            artist: 'Artist',
            playing: true,
          ),
        ),
        deviceCalendarProvider.overrideWith(
          (ref) async => [
            DeviceCalendarEvent(
              title: 'Stand-up',
              start: now.subtract(const Duration(minutes: 5)),
              end: now.add(const Duration(minutes: 25)),
            ),
            DeviceCalendarEvent(
              title: 'Football',
              start: day.add(const Duration(days: 3, hours: 18)),
              end: day.add(const Duration(days: 3, hours: 20)),
            ),
          ],
        ),
        weatherProvider.overrideWith(
          (ref, place) async => DetailedWeatherReading(
            temperatureC: 29.4,
            condition: 'Partly cloudy',
            fetchedAt: now,
            place: 'Lagos',
            highC: 32,
            lowC: 24,
            hourly: const [
              'Now|29.4',
              '15:00|30',
              '16:00|29',
              '17:00|28',
              '18:00|27',
            ],
          ),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Material(
          type: MaterialType.transparency,
          child: Center(
            child: SizedBox(
              width: 352,
              child: RepaintBoundary(
                key: key,
                child: WidgetPreview(
                  design: widgetById(id),
                  config: WidgetConfig(
                    widgetId: id,
                    size: size,
                    mode: AppearanceMode.oled,
                    content:
                        _content[id] ??
                        (id == 'sun_moon' ? {'place': 'Lagos'} : const {}),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() => box.toImage(pixelRatio: 2)))!;
}

/// The part of the picture, 0 to 1, that differs after softening, so
/// edges drawn a pixel apart do not count.
Future<double> _difference(ui.Image a, ui.Image b) async {
  Future<ByteData> small(ui.Image image) async {
    final recorder = ui.PictureRecorder();
    const w = 88.0;
    final h = w * b.height / b.width;
    Canvas(recorder)
      ..drawColor(const Color(0xFF607882), BlendMode.src)
      ..drawImageRect(
        image,
        // A 2x2 preview is centred in its row.
        Rect.fromCenter(
          center: Offset(image.width / 2, image.height / 2),
          width: b.width.toDouble(),
          height: b.height.toDouble(),
        ),
        Rect.fromLTWH(0, 0, w, h),
        Paint()..filterQuality = FilterQuality.medium,
      );
    final out = await recorder.endRecording().toImage(w.round(), h.round());
    return (await out.toByteData())!;
  }

  final x = await small(a);
  final y = await small(b);
  var off = 0.0;
  for (var i = 0; i < x.lengthInBytes; i++) {
    off += (x.getUint8(i) - y.getUint8(i)).abs() / 255;
  }
  return off / x.lengthInBytes;
}

void main() {
  setUpAll(_loadFonts);
  final folder = Platform.environment['PREVIEW_SHOTS'];

  Future<void> keep(ui.Image image, String name) async {
    if (folder == null) return;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  }

  // These look the same whatever the date and phone are.
  const steady = {
    'battery_ring',
    'countdown',
    'expense_snapshot',
    'favourite_contacts',
    'habit_streak',
    'pinned_note',
    'pomodoro',
    'quick_toggles',
    'search_bar',
    'steps_activity',
    'tasks',
    'water_tracker',
    'weather_now',
  };

  for (final design in kWidgetCatalog) {
    if (folder == null && !steady.contains(design.id)) continue;
    testWidgets('${design.id} looks like it does on the home screen', (
      tester,
    ) async {
      final image = await _draw(tester, design.id, design.sizes.first);
      final difference = await tester.runAsync(() async {
        await keep(image, design.id);
        final bytes = File('$_native/preview_${design.id}.png')
            .readAsBytesSync();
        final codec = await ui.instantiateImageCodec(bytes);
        final native = (await codec.getNextFrame()).image;
        return _difference(image, native);
      });
      if (folder != null) {
        // ignore: avoid_print
        print('${design.id} ${(difference! * 100).toStringAsFixed(2)}');
        for (final size in design.sizes.skip(1)) {
          final other = await _draw(tester, design.id, size);
          await tester.runAsync(() => keep(other, '${design.id}_$size'));
        }
      } else {
        expect(difference, lessThan(0.01));
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
