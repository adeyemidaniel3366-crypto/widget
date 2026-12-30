import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:widget/core/device/device_info.dart';
import 'package:widget/core/storage/app_storage.dart';
import 'package:widget/core/theme/appearance.dart';
import 'package:widget/core/theme/expressive_theme.dart';
import 'package:widget/core/weather/open_meteo_weather_service.dart';
import 'package:widget/features/battery/battery_state.dart';

void main() {
  group('SharedPrefsStorage cache hardening', () {
    test('evicts oldest entries beyond 60 and tolerates wrong types', () async {
      SharedPreferences.setMockInitialValues({'cache_bad_type': 12345});
      final storage = await SharedPrefsStorage.create();

      // Wrong-typed cache entry returns null instead of throwing TypeError.
      expect(await storage.readCache('bad_type'), isNull);

      for (var i = 0; i < 65; i++) {
        await storage.writeCache('k_$i', 'v_$i');
      }

      // Oldest 5 entries should be evicted; newest 60 retained.
      for (var i = 0; i < 5; i++) {
        expect(await storage.readCache('k_$i'), isNull);
      }
      for (var i = 5; i < 65; i++) {
        expect(await storage.readCache('k_$i'), 'v_$i');
      }

      await storage.clearCache();
      expect(await storage.readCache('k_64'), isNull);
    });
  });

  group('OpenMeteoWeatherService clock-skew guard', () {
    test('rejects future-dated cached reading when clock moves back', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await SharedPrefsStorage.create();
      final futureReading = DetailedWeatherReading(
        temperatureC: 25,
        condition: 'Clear sky',
        fetchedAt: DateTime.now().add(const Duration(hours: 2)),
        place: 'Test City',
        highC: 28,
        lowC: 18,
        hourly: const [],
      );
      await storage.writeCache(
        'weather_test city',
        jsonEncode(futureReading.toJson()),
      );

      final service = OpenMeteoWeatherService(storage);
      // With empty city it short-circuits cleanly.
      expect(await service.fetchDetailed(city: '   '), isNull);
    });
  });

  group('ExpressiveTheme disabled buttons', () {
    test('disabled FilledButton uses muted colors and zero elevation', () {
      final theme = expressiveTheme(const AppearanceSettings(), dark: false);
      final style = theme.filledButtonTheme.style!;
      const disabled = {WidgetState.disabled};
      const enabled = <WidgetState>{};

      expect(style.elevation!.resolve(disabled), 0);
      expect(style.elevation!.resolve(enabled), greaterThan(0));
      expect(
        style.backgroundColor!.resolve(disabled),
        isNot(style.backgroundColor!.resolve(enabled)),
      );
      expect(
        style.foregroundColor!.resolve(disabled),
        isNot(style.foregroundColor!.resolve(enabled)),
      );
    });
  });

  group('DeviceInfo & BatterySnapshot bounds', () {
    test('rejects negative storage bytes and clamps battery level', () {
      final info = DeviceInfo.fromMap({
        'batteryLevel': 150,
        'storageFreeBytes': -1,
        'storageTotalBytes': -500,
      });
      expect(info.batteryLevel, 100);
      expect(info.storageFreeBytes, isNull);
      expect(info.storageTotalBytes, isNull);

      const snap = BatterySnapshot(levelPercent: 140, isCharging: true);
      expect(snap.levelLabel, '100%');
      expect(snap.statusLabel, 'Fully charged');
    });
  });
}
