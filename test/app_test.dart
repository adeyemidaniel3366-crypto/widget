import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/core/weather/weather_service.dart';
import 'package:widget/features/battery/battery_state.dart';
import 'package:widget/features/wallpapers/domain/wallpaper.dart';
import 'package:widget/features/widgets/domain/widget_catalog.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';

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

    test('only battery ring is native-ready in this phase', () {
      final ready = kWidgetCatalog.where((w) => w.nativeReady).toList();
      expect(ready.map((w) => w.id), ['battery_ring']);
      expect(
        ready.single.androidReceiver,
        contains('BatteryRingWidgetReceiver'),
      );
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
      expect(c.copyWith(opacity: 0).opacity, 0.4);
      expect(c.copyWith(cornerRadius: 99).cornerRadius, 40);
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
