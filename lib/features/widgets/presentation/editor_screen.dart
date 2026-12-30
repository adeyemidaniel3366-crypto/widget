import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
import '../../../core/theme/appearance.dart';
import '../../../core/theme/color_picker.dart';
import '../../../core/theme/depth_button.dart';
import '../../native_widgets/native_widget_bridge.dart';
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
  late String _savedSnapshot;
  bool _saving = false;

  bool get _dirty => _config.encode() != _savedSnapshot;

  @override
  void initState() {
    super.initState();
    _config = ref
        .read(widgetConfigsProvider.notifier)
        .configFor(widget.widgetId);
    _savedSnapshot = _config.encode();
  }

  Future<bool> _confirmDiscard() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unsaved changes'),
        content: const Text('You have changes that have not been saved yet.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'stay'),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'discard'),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'save'),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (choice == 'save') {
      await _save(pin: false);
      return true;
    }
    return choice == 'discard';
  }

  /// [pin] true = primary action: save, add to My widgets, and pin
  /// when native. False = save the configuration only.
  Future<void> _save({required bool pin}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _saveInner(pin: pin);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveInner({required bool pin}) async {
    ref.read(widgetConfigsProvider.notifier).save(_config);
    _savedSnapshot = _config.encode();
    if (mounted) setState(() {});
    if (pin) ref.read(myWidgetsProvider.notifier).add(_config.instanceId);
    final design = widgetById(_config.widgetId);
    if (!mounted) return;
    final target = design.nativeReady
        ? nativeWidgetTarget(_config.widgetId)
        : null;
    // Android widgets share one saved snapshot per design, so quietly
    // saving a copy must not replace what is already on the home screen.
    final isCopy = _config.instanceId != _config.widgetId;
    if (target != null && (pin || !isCopy)) {
      final bridge = NativeWidgetBridge(target);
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
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              kIsWeb
                  ? 'Saved in this browser.'
                  : 'Saved. Your home-screen widget will update.',
            ),
            persist: false,
            action: pin ? _viewAction() : null,
          ),
        );
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              pin ? '${design.name} added to My widgets.' : 'Changes saved.',
            ),
            persist: false,
            action: pin ? _viewAction() : null,
          ),
        );
    }
  }

  SnackBarAction? _viewAction() {
    final router = GoRouter.maybeOf(context);
    if (router == null) return null;
    return SnackBarAction(label: 'View', onPressed: () => router.go('/my'));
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

  Color _effectiveBackground(BuildContext context) {
    if (_config.backgroundArgb != null) return Color(_config.backgroundArgb!);
    return switch (_config.mode) {
      AppearanceMode.white => const Color(0xFFFFFFFF),
      AppearanceMode.oled => const Color(0xFF0E0F12),
      AppearanceMode.translucent => const Color(0xCC14161A),
      AppearanceMode.system =>
        Theme.of(context).brightness == Brightness.dark
            ? Theme.of(context).colorScheme.surfaceContainerHigh
            : const Color(0xFFFFFFFF),
    };
  }

  late final TextEditingController _labelController = TextEditingController(
    text: _config.label ?? '',
  );

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = widgetById(_config.widgetId);
    final scheme = Theme.of(context).colorScheme;
    final previewPane = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            // Translucent: let the wallpaper through instead.
            gradient: isFrosted(context)
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: scheme.brightness == Brightness.dark
                        ? [
                            Color.lerp(
                              const Color(0xFF24211C),
                              Color(_config.accentArgb),
                              0.16,
                            )!,
                            const Color(0xFF14181A),
                          ]
                        : [
                            Color.lerp(
                              const Color(0xFFE7D7BE),
                              Color(_config.accentArgb),
                              0.18,
                            )!,
                            const Color(0xFFD5E2DC),
                          ],
                  ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: WidgetPreview(
              design: design,
              config: _config,
              onContentChanged: (content) =>
                  setState(() => _config = _config.copyWith(content: content)),
            ),
          ),
        ),
      ],
    );
    final previewNote = Text(
      kIsWeb
          ? 'You are in the web preview. Adding widgets to a home '
                'screen works in the Android app.'
          : !design.nativeReady
          ? '${design.name} works inside the app. It cannot be added to '
                'the home screen yet.'
          : _config.instanceId != _config.widgetId
          ? 'This is a copy. Adding it to the home screen replaces the '
                'content of any ${design.name} widget already there.'
          : 'Saving also updates this widget on your home screen.',
      style: Theme.of(context).textTheme.bodySmall,
    );

    final inMyWidgets = ref
        .watch(myWidgetsProvider)
        .contains(_config.instanceId);
    final canPin = design.nativeReady && !kIsWeb;
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final frameWidth = wide ? 1080.0 : kContentMaxWidth;

    final controlsList = <Widget>[
      previewNote,
      const SizedBox(height: 16),
      TextField(
        controller: _labelController,
        decoration: InputDecoration(
          labelText: 'Widget label (optional)',
          hintText: design.name,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (v) => setState(
          () => _config = v.trim().isEmpty
              ? _config.copyWith(clearLabel: true)
              : _config.copyWith(label: v.trim()),
        ),
      ),
      const SizedBox(height: 16),
      Text('Content', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 4),
      Text(
        kDeviceSourced.contains(_config.widgetId)
            ? 'Filled in from your phone. The preview shows the real thing.'
            : 'Type what this widget should show. The preview updates '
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
      if (design.id == 'pinned_note') ...[
        const SizedBox(height: 4),
        Text(
          'Pinned Note uses the paper tint above for its card; Appearance '
          'controls the outer home-screen frame.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: const Text('Same as app'),
            selected: _config.customMode == null,
            onSelected: (_) =>
                setState(() => _config = _config.copyWith(followAppMode: true)),
          ),
          for (final m in AppearanceMode.values)
            ChoiceChip(
              label: Text(m.label),
              selected: _config.customMode == m,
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
              (_config.mode == AppearanceMode.white ? 0xFFFFFFFF : 0xFF0E0F12),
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
        contrastAgainst: _effectiveBackground(context),
        onChanged: (c) => setState(
          () => _config = _config.copyWith(accentArgb: c.toARGB32()),
        ),
        onClear: _config.customAccentArgb == null
            ? null
            : () => setState(
                () => _config = _config.copyWith(followAppAccent: true),
              ),
        clearLabel: 'Use app accent',
      ),
      const SizedBox(height: 20),
      Text('Background opacity  ${(_config.opacity * 100).round()}%'),
      M3ESlider(
        value: _config.opacity,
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
    ];

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard() && mounted) navigator.pop();
      },
      child: Scaffold(
        appBar: AppTopBar(
          title: _config.label ?? design.name,
          subtitle: design.nativeReady
              ? 'Works on your Android home screen'
              : 'In-app widget',
          maxWidth: frameWidth,
          // Opened by link or refresh there is nothing to pop, so offer
          // a way home instead of a dead end.
          leading: Navigator.of(context).canPop()
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'All widgets',
                  onPressed: () async {
                    if (_dirty && !await _confirmDiscard()) return;
                    if (context.mounted) context.go('/');
                  },
                ),
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            if (wide) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 12, 24),
                          child: previewPane,
                        ),
                      ),
                      Expanded(
                        flex: 6,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(12, 16, 20, 32),
                          children: controlsList,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            // Short windows (landscape) have no room to pin the preview.
            // Uses the window, not the body, so opening the keyboard
            // never restructures the page and drops text focus.
            if (MediaQuery.sizeOf(context).height < 560) {
              return ContentWidth(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    previewPane,
                    const SizedBox(height: 12),
                    ...controlsList,
                  ],
                ),
              );
            }
            // The preview stays put while the controls scroll, so every
            // change is visible as it is made.
            return ContentWidth(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * 0.42,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width:
                              constraints.maxWidth.clamp(0, kContentMaxWidth) -
                              32,
                          child: previewPane,
                        ),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                      children: controlsList,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        bottomNavigationBar: ContentWidth(
          maxWidth: frameWidth,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: DepthButton(
                      expand: true,
                      // The only action left once it is in My widgets.
                      tone: _dirty && inMyWidgets && !canPin
                          ? DepthTone.accent
                          : DepthTone.raised,
                      label: _dirty ? 'Save' : 'Saved',
                      onPressed: _saving || !_dirty
                          ? null
                          : () => _save(pin: false),
                    ),
                  ),
                  if (canPin || !inMyWidgets) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: DepthButton(
                        expand: true,
                        icon: canPin
                            ? Icons.add_to_home_screen
                            : Icons.bookmark_add_outlined,
                        label: canPin
                            ? 'Add to home screen'
                            : 'Add to My widgets',
                        onPressed: _saving ? null : () => _save(pin: true),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
