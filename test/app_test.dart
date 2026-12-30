import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/core/device/device_info.dart';
import 'package:widget/core/device/device_info_provider.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/core/theme/color_picker.dart';
import 'package:widget/core/weather/open_meteo_weather_service.dart';
import 'package:widget/core/weather/weather_service.dart';
import 'package:widget/features/battery/battery_state.dart';
import 'package:widget/features/native_widgets/native_widget_bridge.dart';
import 'package:widget/features/wallpapers/domain/wallpaper.dart';
import 'package:widget/features/widgets/domain/widget_catalog.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/domain/widget_content.dart';
import 'package:widget/features/widgets/presentation/editor_screen.dart';
import 'package:widget/features/widgets/presentation/widget_preview.dart';

void main() {
  group('appearance', () {
    test('white and OLED backgrounds are exact', () {
      expect(
        const AppearanceSettings(mode: AppearanceMode.white).scaffoldBackground,
        const Color(0xFFFFFFFF),
      );
      expect(
        const AppearanceSettings(mode: AppearanceMode.oled).scaffoldBackground,
        const Color(0xFF000000),
      );
      expect(
        const AppearanceSettings(mode: AppearanceMode.system)
            .scaffoldBackground,
        isNull,
      );
    });

    test('settings round-trip and clamp', () {
      const s = AppearanceSettings(
        translucentOpacity: 0.8,
        translucentBlur: 24,
      );
      final back = AppearanceSettings.fromJson(s.toJson());
      expect(back.mode, AppearanceMode.translucent);
      expect(back.translucentOpacity, 0.8);
      expect(back.translucentBlur, 24);
      expect(s.copyWith(translucentOpacity: 2).translucentOpacity, 1);
      expect(s.copyWith(translucentOpacity: 0).translucentOpacity, 0);
      expect(AppearanceMode.fromName('nope'), AppearanceMode.translucent);
    });
  });

  group('catalog', () {
    test('25 widgets with unique ids', () {
      expect(kWidgetCatalog.length, 25);
      expect(kWidgetCatalog.map((w) => w.id).toSet().length, 25);
    });

    // Android's widget list shows what the manifest declares: one empty
    // widget per size, not one per design.
    test('Android offers one widget per size', () {
      const main = 'android/app/src/main';
      final manifest = File('$main/AndroidManifest.xml').readAsStringSync();
      expect(kSizeReceivers.keys, kWidgetSizes);
      for (final MapEntry(key: size, value: receiver)
          in kSizeReceivers.entries) {
        expect(manifest, contains('android:name=".$receiver"'));
        expect(manifest, contains('@xml/slot_${size}_info'));
        final info = File('$main/res/xml/slot_${size}_info.xml')
            .readAsStringSync();
        final [across, down] = size.split('x');
        expect(info, contains('targetCellWidth="$across"'));
        expect(info, contains('targetCellHeight="$down"'));
        expect(info, contains('@drawable/preview_$size'));
        final preview = File('$main/res/drawable-nodpi/preview_$size.png');
        expect(preview.lengthSync(), greaterThan(500));
      }
      expect('APPWIDGET_UPDATE'.allMatches(manifest), hasLength(3));
    });

    // A design Kotlin cannot draw would leave the widget blank.
    test('Kotlin draws every design', () {
      final kotlin = [
        for (final f in Directory(
          'android/app/src/main/kotlin',
        ).listSync(recursive: true))
          if (f is File) f.readAsStringSync(),
      ].join();
      for (final design in kWidgetCatalog) {
        expect(kotlin, contains('CatalogWidget("${design.id}")'));
        for (final size in design.sizes) {
          final drawn = File('test/home_screen/${design.id}_$size.png');
          expect(drawn.existsSync(), isTrue, reason: drawn.path);
        }
      }
    });

    test('every widget offers a supported size', () {
      for (final w in kWidgetCatalog) {
        expect(w.sizes, isNotEmpty);
        expect(w.sizes.every(kWidgetSizes.contains), isTrue, reason: w.id);
        // The gallery starts with this size, so it shows all of them.
        expect(w.sizes, contains('4x2'));
      }
    });
  });

  group('widget config', () {
    test('encode/decode round-trip', () {
      const c = WidgetConfig(
        widgetId: 'battery_ring',
        mode: AppearanceMode.oled,
        accentArgb: 0xFF00696D,
        opacity: 0.85,
        cornerRadius: 32,
        size: '2x2',
        content: {'showRemaining': false},
      );
      final back = WidgetConfig.decode(c.encode(), fallbackId: 'x');
      expect(back.widgetId, 'battery_ring');
      expect(back.mode, AppearanceMode.oled);
      expect(back.accentArgb, 0xFF00696D);
      expect(back.opacity, 0.85);
      expect(back.cornerRadius, 32);
      expect(back.size, '2x2');
      expect(back.content['showRemaining'], false);
    });

    test('bad json falls back, values clamp', () {
      expect(
        WidgetConfig.decode('not json', fallbackId: 'tasks').widgetId,
        'tasks',
      );
      const c = WidgetConfig(widgetId: 'tasks');
      expect(c.copyWith(opacity: 0).opacity, 0);
      expect(c.copyWith(opacity: -1).opacity, 0);
      expect(c.copyWith(cornerRadius: 99).cornerRadius, 40);
    });
  });

  group('widgets follow the app', () {
    const teal = AppearanceSettings(seedColor: Color(0xFF0E8A86));

    test('a new install is translucent at 0% with widgets at 30%', () {
      const app = AppearanceSettings();
      expect(app.mode, AppearanceMode.translucent);
      expect(app.translucentOpacity, 0);
      final c = const WidgetConfig(widgetId: 'tasks').withApp(app);
      expect(c.mode, AppearanceMode.translucent);
      expect(c.opacity, 0.3);
      expect(c.copyWith(mode: AppearanceMode.oled).opacity, 1);
    });

    test('accent changes with the app until the widget has its own', () {
      const c = WidgetConfig(widgetId: 'tasks');
      expect(c.withApp(teal).accentArgb, 0xFF0E8A86);
      final own = c.copyWith(accentArgb: 0xFFE91E63).withApp(teal);
      expect(own.accentArgb, 0xFFE91E63);
      expect(own.copyWith(followAppAccent: true).accentArgb, 0xFF0E8A86);
    });

    test('saving other changes does not freeze the look', () {
      final saved = const WidgetConfig(widgetId: 'tasks')
          .withApp(teal)
          .copyWith(size: '2x2');
      final back = WidgetConfig.decode(saved.encode(), fallbackId: 'x');
      expect(back.customAccentArgb, isNull);
      expect(back.customMode, isNull);
      expect(back.customOpacity, isNull);
      // The home-screen widget is told the actual values.
      expect(saved.toNativeJson()['accent'], 0xFF0E8A86);
      expect(saved.toNativeJson()['opacity'], 0.3);
      expect(saved.toNativeJson()['mode'], 'translucent');
    });
  });

  group('custom colours', () {
    test('purple accent and background round-trip, never remapped', () {
      const c = WidgetConfig(
        widgetId: 'tasks',
        accentArgb: 0xFF6750A4,
        backgroundArgb: 0xFF9C27B0,
      );
      final back = WidgetConfig.decode(c.encode(), fallbackId: 'x');
      expect(back.accentArgb, 0xFF6750A4);
      expect(back.backgroundArgb, 0xFF9C27B0);
      expect(c.copyWith(clearBackground: true).backgroundArgb, isNull);
      // Old saves without a background still decode.
      final old = WidgetConfig.fromJson({
        'widgetId': 'tasks',
        'accent': 0xFF6750A4,
      });
      expect(old.accentArgb, 0xFF6750A4);
      expect(old.backgroundArgb, isNull);
    });

    test('app accent keeps any colour including purple', () {
      const s = AppearanceSettings(seedColor: Color(0xFF7C4DFF));
      expect(s.copyWith().seedColor, const Color(0xFF7C4DFF));
      expect(
        AppearanceSettings.fromJson(s.toJson()).seedColor,
        const Color(0xFF7C4DFF),
      );
    });

    test('hex parsing', () {
      expect(parseHexColor('#6750A4'), 0xFF6750A4);
      expect(parseHexColor('57a773'), 0xFF57A773);
      expect(parseHexColor('#FF57A773'), 0xFF57A773);
      expect(parseHexColor('nope'), isNull);
      expect(hexColor(0xFF6750A4), '#6750A4');
    });
  });

  group('widget content', () {
    test('content persists through config JSON', () {
      const c = WidgetConfig(
        widgetId: 'tasks',
        content: {
          'items': [
            {'text': 'Write tests', 'done': true},
          ],
          'wifi': true,
          'chip': 'MT6858V/ZA',
        },
      );
      final back = WidgetConfig.decode(c.encode(), fallbackId: 'x');
      expect(cMaps(back.content, 'items').single['text'], 'Write tests');
      expect(cBool(back.content, 'wifi'), isTrue);
      expect(cStr(back.content, 'chip'), 'MT6858V/ZA');
    });

    test('defaults merge under saved values', () {
      final merged = contentFor('quick_toggles', {'wifi': true});
      expect(cBool(merged, 'wifi'), isTrue);
      // Device fields are read from the device, never defaulted
      // or stored as content.
      expect(merged.containsKey('chip'), isFalse);
      expect(merged.containsKey('battery'), isFalse);
      expect(merged.containsKey('storageFree'), isFalse);
    });

    test('countdown remaining', () {
      final now = DateTime(2026, 12, 29, 12);
      final r = countdownRemaining(DateTime(2027, 1, 1, 18, 30), now);
      expect(r.days, 3);
      expect(r.hours, 6);
      expect(r.minutes, 30);
      expect(r.passed, isFalse);
      expect(countdownRemaining(now, now).passed, isFalse);
      expect(
        countdownRemaining(now.subtract(const Duration(hours: 1)), now).passed,
        isTrue,
      );
    });

    test('expense totals', () {
      final now = DateTime(2026, 12, 30); // Wednesday
      final totals = expenseTotals([
        {'label': 'Food', 'amount': 2000, 'date': '2026-12-30T10:00:00'},
        {'label': 'Bus', 'amount': 500, 'date': '2026-12-29T09:00:00'},
        {'label': 'Old', 'amount': 9999, 'date': '2026-12-01T09:00:00'},
      ], now);
      expect(totals.today, 2000);
      expect(totals.week, 2500);
      expect(totals.last7.last, 2000);
      expect(formatMoney(12400, '₦'), '₦12,400');
    });

    test('habit streak and week', () {
      final now = DateTime(2026, 12, 30); // Wednesday
      final stats = habitStats(['2026-12-28', '2026-12-29', '2026-12-30'], now);
      expect(stats.streak, 3);
      expect(stats.checkedToday, isTrue);
      expect(stats.week.where((d) => d).length, 3);
      final pending = habitStats(['2026-12-28', '2026-12-29'], now);
      expect(pending.streak, 2);
      expect(pending.checkedToday, isFalse);
    });

    test('moon phase is sane', () {
      final phase = moonPhase(DateTime.utc(2000, 1, 6, 18, 14));
      expect(phase.name, 'New moon');
      expect(phase.illumination, lessThan(0.05));
      final full = moonPhase(
        DateTime.utc(2000, 1, 6, 18, 14).add(const Duration(days: 15)),
      );
      expect(full.illumination, greaterThan(0.9));
    });
  });

  group('battery', () {
    test('labels', () {
      const charging = BatterySnapshot(
        levelPercent: 82,
        isCharging: true,
        minutesRemaining: 42,
      );
      expect(charging.levelLabel, '82%');
      expect(charging.statusLabel, 'Charging');
      expect(charging.remainingLabel, '42m to full');
      expect(charging.fraction, 0.82);

      const low = BatterySnapshot(
        levelPercent: 15,
        isCharging: false,
        minutesRemaining: 95,
      );
      expect(low.isLow, isTrue);
      expect(low.statusLabel, 'Low battery');
      expect(low.remainingLabel, '1h 35m left');

      const full = BatterySnapshot(levelPercent: 100, isCharging: true);
      expect(full.statusLabel, 'Fully charged');

      const unknown = BatterySnapshot(levelPercent: null, isCharging: false);
      expect(unknown.levelLabel, '—');
      expect(unknown.statusLabel, 'Battery unknown');
    });
  });

  group('native widget snapshots', () {
    test('pinned note config snapshot carries title and body', () {
      const c = WidgetConfig(
        widgetId: 'pinned_note',
        content: {'title': 'Shopping', 'body': 'Milk\nEggs'},
      );
      final back = WidgetConfig.decode(c.encode(), fallbackId: 'x');
      expect(back.content['title'], 'Shopping');
      expect(back.content['body'], 'Milk\nEggs');
    });
  });

  group('weather + wallpaper gates', () {
    test('weather is unavailable, not faked', () async {
      const service = UnavailableWeatherService();
      expect(await service.current(), isNull);
      expect(service.providerName, 'Not configured');
    });

    test('only uploads from before the 2019 licence are public domain', () {
      bool free(String date) => isPublicDomainUpload(
        'https://cdn.pixabay.com/photo/$date/09/12/flower-195893_150.jpg',
      );
      expect(free('2013/10/15'), isTrue);
      expect(free('2018/09/30'), isTrue);
      // Uploaded before, but perhaps published after.
      expect(free('2018/12/31'), isFalse);
      expect(free('2026/12/18'), isFalse);
      expect(isPublicDomainUpload(''), isFalse);
    });

    test('page hasMore respects 500 cap', () {
      const page = WallpaperPage(items: [], total: 900, page: 17);
      expect(page.hasMore, isFalse);
      const early = WallpaperPage(items: [], total: 900, page: 2);
      expect(early.hasMore, isTrue);
    });
  });

  group('upgraded widget logic', () {
    test('daily quote rotates by date', () {
      final d1 = dailyQuoteFor({}, DateTime(2026, 12, 29));
      final d2 = dailyQuoteFor({}, DateTime(2026, 12, 30));
      expect(d1.$1, isNot(d2.$1));
      final custom = dailyQuoteFor({
        'quote': 'Hello',
        'author': 'Me',
      }, DateTime(2026, 12, 29));
      expect(custom, ('Hello', 'Me'));
    });

    test('contrastRatio distinguishes low and high contrast', () {
      expect(contrastRatio(0xFF000000, 0xFFFFFFFF), greaterThan(15));
      expect(contrastRatio(0xFF222222, 0xFF111111), lessThan(2));
    });

    test('countdownProgress computes elapsed fraction', () {
      final now = DateTime(2026, 6);
      final start = DateTime(2026, 5);
      final target = DateTime(2026, 7);
      final p = countdownProgress(start, target, now);
      expect(p, greaterThan(0.4));
      expect(p, lessThan(0.6));
      // No start date, no bar.
      expect(countdownProgress(null, target, now), isNull);
      expect(countdownProgress(target, target, now), isNull);
    });

    test('multi-instance WidgetConfig preserves instanceId and label', () {
      const c = WidgetConfig(
        widgetId: 'pinned_note',
        instanceId: 'pinned_note_work',
        label: 'Work Note',
        content: {'title': 'WORK', 'body': 'Standup at 9'},
      );
      final decoded = WidgetConfig.decode(c.encode(), fallbackId: 'x');
      expect(decoded.widgetId, 'pinned_note');
      expect(decoded.instanceId, 'pinned_note_work');
      expect(decoded.label, 'Work Note');
      expect(decoded.content['title'], 'WORK');
    });

    test('WMO weather codes and DetailedWeatherReading round-trip', () {
      expect(wmoCondition(0), 'Clear sky');
      expect(wmoCondition(61), 'Rain');
      expect(wmoCondition(95), 'Thunderstorm');
      final r = DetailedWeatherReading(
        temperatureC: 27.5,
        condition: 'Partly cloudy',
        fetchedAt: DateTime(2026, 12, 29, 12),
        place: 'Lagos',
        highC: 31,
        lowC: 24,
        hourly: const ['Now|28', '14:00|30'],
      );
      final back = DetailedWeatherReading.fromJson(r.toJson());
      expect(back, isNotNull);
      expect(back!.place, 'Lagos');
      expect(back.highC, 31);
      expect(back.hourly.length, 2);
    });

    test('calculateSolarTimes produces sane Lagos sunrise and sunset', () {
      final lagos = kSolarCities['Lagos']!;
      final times = calculateSolarTimes(
        DateTime(2026, 6, 21),
        lagos.lat,
        lagos.lon,
        lagos.tz,
      );
      expect(times.sunrise.startsWith('06:'), isTrue);
      expect(
        times.sunset.startsWith('18:') || times.sunset.startsWith('19:'),
        isTrue,
      );
    });

    testWidgets(
      'all widget faces render in 2x2, 4x2, and 4x4 without overflow',
      (tester) async {
        for (final size in const ['2x2', '4x2', '4x4']) {
          for (final design in kWidgetCatalog) {
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  deviceInfoServiceProvider.overrideWithValue(
                    const _UnavailableDeviceInfo(),
                  ),
                ],
                child: MaterialApp(
                  home: Scaffold(
                    body: Center(
                      child: SizedBox(
                        width: size == '2x2' ? 180 : 360,
                        child: WidgetPreview(
                          key: ValueKey('$size-${design.id}'),
                          design: design,
                          config: WidgetConfig(widgetId: design.id, size: size),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: '${design.id} at $size threw an exception',
            );
          }
        }
      },
    );

    testWidgets(
      'AnyColorPicker opens custom 2D picker modal and applies chosen color',
      (tester) async {
        Color picked = const Color(0xFFF0A202);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: StatefulBuilder(
                  builder: (context, setState) => AnyColorPicker(
                    label: 'Accent colour',
                    modalTitle: 'Custom Accent Color',
                    color: picked,
                    onChanged: (c) => setState(() => picked = c),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Custom colour'));
        await tester.pumpAndSettle();

        expect(find.text('Custom Accent Color'), findsOneWidget);
        expect(find.text('Use color'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);

        // Type a custom hex inside the modal and tap Use color.
        final modalField = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(modalField, '1E88E5');
        await tester.tap(find.text('Use color'));
        await tester.pumpAndSettle();

        expect(picked.toARGB32(), 0xFF1E88E5);
      },
    );
  });
}

/// Faces read device info through Riverpod; tests provide an
/// unavailable source so they render the honest dash state.
class _UnavailableDeviceInfo implements DeviceInfoService {
  const _UnavailableDeviceInfo();

  @override
  Future<DeviceInfo> fetch() async => DeviceInfo.unavailable;
}
