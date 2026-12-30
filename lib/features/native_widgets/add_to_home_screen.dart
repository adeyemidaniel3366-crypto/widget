import 'package:material_ui/material_ui.dart';

import '../widgets/domain/widget_catalog.dart';
import '../widgets/domain/widget_config.dart';
import 'native_widget_bridge.dart';

/// Asks the launcher to place [config], and explains how to do it by
/// hand where the launcher cannot be asked. True once Android has shown
/// its own dialog.
Future<bool> addToHomeScreen(BuildContext context, WidgetConfig config) async {
  if (await pinWidget(config)) return true;
  if (!context.mounted) return false;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Add it from your home screen'),
      content: Text(
        'Your home screen app does not let other apps add widgets.\n\n'
        '1. Long-press an empty spot on your home screen.\n'
        '2. Tap Widgets.\n'
        '3. Find Material 0 and drag the ${sizeLabel(config.size)} widget '
        'into place.\n'
        '4. Tap it and choose ${widgetById(config.widgetId).name}.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Got it'),
        ),
      ],
    ),
  );
  return false;
}
