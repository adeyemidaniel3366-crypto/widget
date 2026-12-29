import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/appearance.dart';
import '../../../app/top_bar.dart';
import '../../../core/theme/color_picker.dart';
import '../../../core/theme/depth_button.dart';
import '../../battery/battery_bridge.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';
import '../domain/widget_content.dart';
import 'content_editor.dart';
import 'widget_preview.dart';

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, required this.widgetId});
  final String widgetId;
  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  late WidgetConfig _config;

  @override
  void initState() {
    super.initState();
    _config = ref
        .read(widgetConfigsProvider.notifier)
        .configFor(widget.widgetId);
  }

  Future<void> _save({required bool pin}) async {
    ref.read(widgetConfigsProvider.notifier).save(_config);
    ref.read(myWidgetsProvider.notifier).add(_config.widgetId);
    final design = widgetById(_config.widgetId);
    if (!mounted) return;
    if (design.nativeReady && _config.widgetId == 'battery_ring') {
      final bridge = BatteryWidgetBridge();
      await bridge.publishConfig(_config);
      if (!mounted) return;
      if (pin && !kIsWeb) {
        final shown = await bridge.requestPin();
        if (!mounted) return;
        if (!shown) {
          await _manualInstructions(design.name);
          return;
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            kIsWeb
                ? 'Saved in this browser. Pin it from the Android app.'
                : 'Saved. Your home-screen widget will update.',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${design.name} saved to My widgets. '
            'Its native home-screen version lands in a later phase.',
          ),
        ),
      );
    }
  }

  Future<void> _manualInstructions(String name) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Add it manually'),
      content: Text(
        'Your launcher does not support one-tap pinning here.\n\n'
        '1. Long-press an empty spot on your home screen.\n'
        '2. Tap Widgets.\n'
        '3. Find this app and choose $name.\n'
        '4. Drag it into place and resize it.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Got it'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final design = widgetById(widget.widgetId);
    return Scaffold(
      appBar: AppTopBar(
        title: 'Edit ${design.name}',
        subtitle: design.nativeReady
            ? 'Native widget — pins on Android'
            : 'Functional preview — native pinning is a later phase',
      ),
      body: ContentWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            WidgetPreview(
              design: design,
              config: _config,
              onContentChanged: (content) =>
                  setState(() => _config = _config.copyWith(content: content)),
            ),
            const SizedBox(height: 8),
            Text(
              kIsWeb
                  ? 'Web preview — customise and save here; pinning to a '
                        'home screen works in the Android app.'
                  : design.nativeReady
                  ? 'Live preview. Saving updates the pinned widget.'
                  : 'Preview only for now — native pinning for ${design.name} is a later phase.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            Text('Content', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Type what this widget should show. The preview updates '
              'as you type, and tapping the preview works too.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            ContentEditor(
              widgetId: design.id,
              content: contentFor(design.id, _config.content),
              onChanged: (patch) => setState(
                () => _config = _config.copyWith(
                  content: {..._config.content, ...patch},
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text('Size', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final s in design.sizes)
                  ChoiceChip(
                    label: Text(s),
                    selected: _config.size == s,
                    onSelected: (_) =>
                        setState(() => _config = _config.copyWith(size: s)),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in AppearanceMode.values)
                  ChoiceChip(
                    label: Text(m.label),
                    selected: _config.mode == m,
                    onSelected: (_) =>
                        setState(() => _config = _config.copyWith(mode: m)),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            AnyColorPicker(
              label: 'Widget background colour',
              color: Color(
                _config.backgroundArgb ??
                    (_config.mode == AppearanceMode.white
                        ? 0xFFFFFFFF
                        : 0xFF0E0F12),
              ),
              onChanged: (c) => setState(
                () => _config = _config.copyWith(backgroundArgb: c.toARGB32()),
              ),
              onClear: _config.backgroundArgb == null
                  ? null
                  : () => setState(
                      () => _config = _config.copyWith(clearBackground: true),
                    ),
              clearLabel: 'Use appearance default',
            ),
            const SizedBox(height: 20),
            AnyColorPicker(
              label: 'Accent colour',
              color: Color(_config.accentArgb),
              onChanged: (c) => setState(
                () => _config = _config.copyWith(accentArgb: c.toARGB32()),
              ),
            ),
            const SizedBox(height: 20),
            Text('Background opacity  ${(_config.opacity * 100).round()}%'),
            M3ESlider(
              value: _config.opacity,
              min: 0.4,
              max: 1.0,
              onChanged: (v) =>
                  setState(() => _config = _config.copyWith(opacity: v)),
            ),
            Text('Corner radius  ${_config.cornerRadius.round()}dp'),
            M3ESlider(
              value: _config.cornerRadius,
              min: 0,
              max: 40,
              onChanged: (v) =>
                  setState(() => _config = _config.copyWith(cornerRadius: v)),
            ),
            const SizedBox(height: 12),
            Text(
              'Permissions: ${design.permissions}. Requested only when a widget needs it.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            DepthButton(
              expand: true,
              icon: Icons.push_pin,
              label: kIsWeb
                  ? 'Save (web preview)'
                  : design.nativeReady
                  ? 'Save and pin to home screen'
                  : 'Save to My widgets',
              onPressed: () => _save(pin: true),
            ),
            const SizedBox(height: 10),
            DepthButton(
              expand: true,
              tone: DepthTone.raised,
              label: 'Save only',
              onPressed: () => _save(pin: false),
            ),
          ],
        ),
      ),
    );
  }
}
