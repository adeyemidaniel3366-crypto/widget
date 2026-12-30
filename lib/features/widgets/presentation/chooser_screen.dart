import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
import '../../native_widgets/native_widget_bridge.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_config.dart';
import 'widget_tile.dart';

/// Opened by tapping a blank widget on the home screen: every widget
/// that comes in its size. The one chosen appears there at once.
class ChooserScreen extends ConsumerWidget {
  const ChooserScreen({super.key, required this.size, required this.slot});

  final String size;

  /// Android's number for the widget on the home screen.
  final int slot;

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    WidgetConfig config,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final shown = await showInSlot(slot, config);
    if (!context.mounted) return;
    final name = config.label ?? widgetById(config.widgetId).name;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            shown
                ? '$name is on your home screen. Set it up here.'
                : '$name could not be put on your home screen.',
          ),
        ),
      );
    if (!shown) return;
    ref.read(myWidgetsProvider.notifier).add(config.instanceId);
    context.pushReplacement(editorPath(config.instanceId, size, slot));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(widgetConfigsProvider);
    final mine = ref.watch(myWidgetsProvider);
    ref.watch(appearanceProvider);
    final configs = ref.read(widgetConfigsProvider.notifier);
    final choices = [
      for (final design in kWidgetCatalog)
        if (design.sizes.contains(size)) ...[
          design.id,
          // Copies the user made, next to the original.
          for (final id in mine)
            if (id != design.id && saved[id]?.widgetId == design.id) id,
        ],
    ];
    return Scaffold(
      appBar: AppTopBar(
        title: 'Choose a widget',
        subtitle: 'For the ${sizeLabel(size)} space on your home screen',
      ),
      body: ContentWidth(
        child: CustomScrollView(
          slivers: [
            SliverSafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              sliver: SliverWidgetTiles(
                size: size,
                itemCount: choices.length,
                itemBuilder: (context, i) {
                  final config = configs.configFor(choices[i]);
                  return WidgetTile(
                    key: ValueKey(choices[i]),
                    design: widgetById(config.widgetId),
                    config: config,
                    size: size,
                    action: 'Use',
                    icon: Icons.check,
                    onAction: () => _choose(context, ref, config),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where the widget [id] is edited, shown in [size]. With [slot], it is
/// the one in that place on the home screen.
String editorPath(String id, String size, [int? slot]) => Uri(
  path: '/editor/$id',
  queryParameters: {'size': size, if (slot != null) 'slot': '$slot'},
).toString();

String chooserPath(String size, int slot) => '/choose/$size/$slot';
