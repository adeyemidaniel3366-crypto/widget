import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/core/weather/weather_service.dart';
import 'package:widget/features/battery/battery_state.dart';
import 'package:widget/features/native_widgets/native_widget_bridge.dart';
import 'package:widget/features/wallpapers/domain/wallpaper.dart';
import 'package:widget/features/widgets/domain/widget_catalog.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/domain/widget_content.dart';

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
      expect(const AppearanceSettings().scaffoldBackground, isNull);
    });

    test('settings round-trip and clamp', () {
      const s = AppearanceSettings(
        mode: AppearanceMode.translucent,
        translucentOpacity: 0.8,
        translucentBlur: 24,
      );
      final back = AppearanceSettings.fromJson(s.toJson());
      expect(back.mode, AppearanceMode.translucent);
      expect(back.translucentOpacity, 0.8);
      expect(back.translucentBlur, 24);
      expect(s.copyWith(translucentOpacity: 2).translucentOpacity, 0.95);
      expect(AppearanceMode.fromName('nope'), AppearanceMode.system);
    });
  });

  group('catalog', () {
    test('22 widgets with unique ids', () {
      expect(kWidgetCatalog.length, 22);
      expect(kWidgetCatalog.map((w) => w.id).toSet().length, 22);
    });

    test('native-ready widgets are exactly the bridged ones', () {
      final ready = kWidgetCatalog.where((w) => w.nativeReady).toList();
      expect(ready.map((w) => w.id), ['battery_ring', 'pinned_note']);
      for (final design in ready) {
        // Catalog, bridge target and Android receiver must agree —
        // the editor pins through nativeWidgetTarget(), so a drift
        // here means a widget claims to pin but cannot.
        final target = nativeWidgetTarget(design.id);
        expect(target, isNotNull, reason: design.id);
        final resolved = target!;
        expect(resolved.qualifiedReceiver, design.androidReceiver);
        expect(
          resolved.qualifiedReceiver,
          endsWith('.${resolved.receiverName}'),
        );
      }
      // Preview-only widgets must not claim a native target.
      expect(nativeWidgetTarget('tasks'), isNull);
      expect(nativeWidgetTarget('countdown'), isNull);
    });

    test('every widget offers a supported size', () {
      for (final w in kWidgetCatalog) {
        expect(w.sizes, isNotEmpty);
        expect(
          w.sizes.every((s) => ['2x2', '4x2', '4x4'].contains(s)),
          isTrue,
          reason: w.id,
        );
      }
    });
  });

  group('widget config', () {
    test('encode/decode round-trip', () {
      const c = WidgetConfig(
        widgetId: 'battery_ring',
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
      expect(c.copyWith(opacity: 0).opacity, 0.4);
      expect(c.copyWith(cornerRadius: 99).cornerRadius, 40);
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

  group('native widget bridge descriptors', () {
    test('battery and pinned note targets match the Kotlin side', () {
      final battery = nativeWidgetTarget('battery_ring')!;
      expect(battery.receiverName, 'BatteryRingWidgetReceiver');
      expect(battery.configKey, 'battery_config');
      final note = nativeWidgetTarget('pinned_note')!;
      expect(note.receiverName, 'PinnedNoteWidgetReceiver');
      expect(
        note.qualifiedReceiver,
        'com.example.widget.PinnedNoteWidgetReceiver',
      );
      expect(note.configKey, 'pinned_note_config');
    });

    test('unknown widget has no native target', () {
      expect(nativeWidgetTarget('nope'), isNull);
    });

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

    test('download flag is off by default', () {
      expect(kWallpaperDownloadEnabled, isFalse);
    });

    test('page hasMore respects 500 cap', () {
      const page = WallpaperPage(items: [], total: 900, page: 17);
      expect(page.hasMore, isFalse);
      const early = WallpaperPage(items: [], total: 900, page: 2);
      expect(early.hasMore, isTrue);
    });
  });
}
