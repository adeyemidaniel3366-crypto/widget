import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/core/device/device_info.dart';
import 'package:widget/core/device/device_info_platform_io.dart';
import 'package:widget/core/device/device_info_provider.dart';
import 'package:widget/features/widgets/domain/widget_catalog.dart';
import 'package:widget/features/widgets/domain/widget_config.dart';
import 'package:widget/features/widgets/domain/widget_content.dart';
import 'package:widget/features/widgets/presentation/content_editor.dart';
import 'package:widget/features/widgets/presentation/faces/action_faces.dart';
import 'package:widget/features/widgets/presentation/faces/face_shared.dart';
import 'package:widget/features/widgets/presentation/widget_preview.dart';

class _FakeDeviceInfo implements DeviceInfoService {
  _FakeDeviceInfo(this.info);
  final DeviceInfo info;
  @override
  Future<DeviceInfo> fetch() async => info;
}

const _androidInfo = DeviceInfo(
  source: DeviceInfoSource.android,
  batteryLevel: 60,
  isCharging: true,
  storageFreeBytes: 34010000000,
  storageTotalBytes: 64000000000,
  deviceModel: 'NOTE Edge',
  manufacturer: 'Infinix',
  androidVersion: '16',
  sdkInt: 36,
  chip: 'MT6858V/ZA',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('device info model', () {
    test('formats storage and labels like the dashboard', () {
      expect(formatGigabytes(34010000000), '34.01G');
      expect(_androidInfo.storageFreeLabel, '34.01G');
      expect(_androidInfo.storageFreeFraction, closeTo(0.5314, 0.001));
      expect(_androidInfo.batteryLabel, '60%');
      expect(_androidInfo.androidLabel, 'Android 16');
      expect(_androidInfo.deviceLabel, 'NOTE Edge');
      expect(_androidInfo.chipLabel, 'MT6858V/ZA');
    });

    test('unavailable info renders dashes, never invented numbers', () {
      const info = DeviceInfo.unavailable;
      expect(info.storageFreeLabel, '—');
      expect(info.batteryLabel, '—%');
      expect(info.androidLabel, '—');
      expect(info.deviceLabel, '—');
      expect(info.chipLabel, '—');
      expect(info.storageFreeFraction, 0);
      expect(info.hasBattery, isFalse);
      expect(info.hasStorage, isFalse);
    });

    test('fromMap parses channel values and tolerates junk', () {
      final info = DeviceInfo.fromMap({
        'batteryLevel': 60,
        'isCharging': true,
        'storageFreeBytes': 34010000000,
        'storageTotalBytes': 64000000000,
        'deviceModel': ' NOTE Edge ',
        'androidVersion': '16',
        'sdkInt': 36,
        'chip': 'MT6858V/ZA',
      });
      expect(info.source, DeviceInfoSource.android);
      expect(info.batteryLevel, 60);
      expect(info.deviceModel, 'NOTE Edge');
      expect(info.chip, 'MT6858V/ZA');

      final junk = DeviceInfo.fromMap({
        'batteryLevel': 'sixty',
        'isCharging': 'yes',
        'storageFreeBytes': double.nan,
        'deviceModel': 42,
        'chip': '   ',
      });
      expect(junk.batteryLevel, isNull);
      expect(junk.isCharging, isNull);
      expect(junk.storageFreeBytes, isNull);
      expect(junk.deviceModel, isNull);
      expect(junk.chip, isNull);

      expect(DeviceInfo.fromMap({'batteryLevel': 140}).batteryLevel, 100);
    });

    test('old saved device keys in content are ignored by defaults', () {
      final merged = contentFor('quick_toggles', {
        'wifi': true,
        'chip': 'OLD',
        'battery': 12,
        'storageFree': 1.5,
      });
      // Saved keys survive the merge harmlessly, but defaults no
      // longer invent device values and the face/editor never read
      // them (covered by the widget tests below).
      expect(defaultContent('quick_toggles').containsKey('chip'), isFalse);
      expect(defaultContent('battery_ring').containsKey('level'), isFalse);
      expect(cBool(merged, 'wifi'), isTrue);
    });
  });

  group('platform channel', () {
    const channel = MethodChannel('material0/device_info');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('reads the map MainActivity returns', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'getDeviceInfo');
            return {
              'batteryLevel': 60,
              'isCharging': false,
              'storageFreeBytes': 34010000000,
              'storageTotalBytes': 64000000000,
              'deviceModel': 'NOTE Edge',
              'androidVersion': '16',
              'sdkInt': 36,
              'chip': 'MT6858V/ZA',
            };
          });
      const service = PlatformDeviceInfoService(debugForceAndroid: true);
      final info = await service.fetch();
      expect(info.batteryLevel, 60);
      expect(info.storageFreeLabel, '34.01G');
      expect(info.chip, 'MT6858V/ZA');
    });

    test('missing plugin degrades to unavailable', () async {
      const service = PlatformDeviceInfoService(debugForceAndroid: true);
      final info = await service.fetch();
      expect(info.source, DeviceInfoSource.unavailable);
      expect(info.batteryLevel, isNull);
    });
  });

  group('editor and face', () {
    Widget harness(Widget child, DeviceInfo info) => ProviderScope(
      overrides: [
        deviceInfoServiceProvider.overrideWithValue(_FakeDeviceInfo(info)),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    );

    testWidgets('quick toggles editor has no device inputs', (tester) async {
      await tester.pumpWidget(
        harness(
          SingleChildScrollView(
            child: ContentEditor(
              widgetId: 'quick_toggles',
              content: contentFor('quick_toggles', const {}),
              onChanged: (_) {},
            ),
          ),
          _androidInfo,
        ),
      );
      await tester.pump();
      expect(find.text('From your device'), findsOneWidget);
      expect(find.text('34.01G of 64.00G'), findsOneWidget);
      expect(find.text('NOTE Edge'), findsOneWidget);
      expect(find.text('MT6858V/ZA'), findsOneWidget);
      // Nothing to type: no text fields, no sliders for device data.
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(Slider), findsNothing);
      expect(find.text('Chip / DevInfo'), findsNothing);
      expect(find.text('Storage free (GB)'), findsNothing);
      expect(find.text('Device model'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('battery editor is read-only device info', (tester) async {
      await tester.pumpWidget(
        harness(
          SingleChildScrollView(
            child: ContentEditor(
              widgetId: 'battery_ring',
              content: contentFor('battery_ring', const {}),
              onChanged: (_) {},
            ),
          ),
          _androidInfo,
        ),
      );
      await tester.pump();
      expect(find.text('From your device'), findsOneWidget);
      expect(find.textContaining('60%'), findsWidgets);
      expect(find.byType(Slider), findsNothing);
      expect(find.text('Preview level'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('dashboard face shows live device values', (tester) async {
      await tester.pumpWidget(
        harness(
          WidgetPreview(
            design: widgetById('quick_toggles'),
            config: const WidgetConfig(widgetId: 'quick_toggles', size: '4x4'),
          ),
          _androidInfo,
        ),
      );
      await tester.pump();
      expect(find.text('34.01G'), findsOneWidget);
      expect(find.text('60%'), findsOneWidget);
      expect(find.text('NOTE Edge'), findsOneWidget);
      expect(find.text('Android 16'), findsOneWidget);
      expect(find.text('MT6858V/ZA'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('dashboard face unavailable state does not overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        harness(
          WidgetPreview(
            design: widgetById('quick_toggles'),
            config: const WidgetConfig(widgetId: 'quick_toggles', size: '4x4'),
          ),
          const DeviceInfo(source: DeviceInfoSource.web),
        ),
      );
      await tester.pump();
      // Storage, battery, system, phone and chip are all unknown.
      expect(find.text('—'), findsNWidgets(5));
      expect(find.text('34.01G'), findsNothing);
      expect(find.text('NOTE Edge'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('quick toggles face fires settings callbacks and highlights active', (
      tester,
    ) async {
      final opened = <String>[];
      var torchTaps = 0;
      const accent = Color(0xFFF0A202);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 352,
              height: 168,
              child: quickTogglesFace(
                const Face(
                  content: {},
                  fg: Colors.white,
                  accent: accent,
                  size: '4x2',
                ),
                _androidInfo,
                torch: false,
                wifi: true,
                bluetooth: true,
                onTorch: () => torchTaps++,
                onOpenSettings: opened.add,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byTooltip('Torch'));
      await tester.tap(find.byTooltip('Wi-Fi'));
      await tester.tap(find.byTooltip('Bluetooth'));
      await tester.tap(find.byTooltip('Data'));
      await tester.pump();

      expect(torchTaps, 1);
      expect(opened, ['wifi', 'bluetooth', 'data']);

      final wifiMaterial = tester.widget<Material>(
        find
            .ancestor(
              of: find.byIcon(Icons.wifi),
              matching: find.byType(Material),
            )
            .first,
      );
      final dataMaterial = tester.widget<Material>(
        find
            .ancestor(
              of: find.byIcon(Icons.signal_cellular_alt),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(wifiMaterial.color, accent);
      expect(dataMaterial.color, isNot(accent));
      await tester.pumpWidget(const SizedBox());
    });
  });
}
