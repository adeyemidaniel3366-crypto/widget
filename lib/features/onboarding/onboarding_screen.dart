import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/appearance.dart';
import '../../core/theme/depth_button.dart';
<<<<<<< HEAD
import '../widgets/domain/widget_catalog.dart';
import '../widgets/domain/widget_config.dart';
import '../widgets/presentation/widget_preview.dart';
=======
import '../../core/theme/material0_icon.dart';
>>>>>>> fbdd8b83708ac347b0bc0f415831e769d4c93916

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _page = 0;
  final _controller = PageController();

  static const _pages = [
    (
      Icons.widgets,
<<<<<<< HEAD
      '22 expressive widgets',
      'Clock, battery, tasks, photos, habits and more — customise colours, content, opacity and corners. Battery Ring and Pinned Note pin to your home screen today; every face works in the app.',
=======
      'Welcome to Material 0',
      '22 expressive widgets — clock, battery, tasks, photos, habits and more. Customise colours, content, opacity and corners. Battery Ring and Pinned Note pin to your home screen today; every face works in the app.',
>>>>>>> fbdd8b83708ac347b0bc0f415831e769d4c93916
    ),
    (
      Icons.wallpaper,
      'Wallpapers with credit',
      'Browse Pixabay wallpapers with contributor credit on every screen. Download and set-wallpaper unlock once permission is confirmed.',
    ),
    (
      Icons.palette,
      'Four ways to look',
      'Pure white, true OLED black, frosted translucent, or follow your phone with dynamic colour.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    ref.read(onboardedProvider.notifier).complete();
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appearanceProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final (icon, title, body) = _pages[i];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (i == 0)
<<<<<<< HEAD
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 360),
                              child: WidgetPreview(
                                design: widgetById('battery_ring'),
                                config: const WidgetConfig(
                                  widgetId: 'battery_ring',
                                ),
                              ),
                            )
=======
                            const Material0Icon(size: 120)
>>>>>>> fbdd8b83708ac347b0bc0f415831e769d4c93916
                          else
                            Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer,
                                borderRadius: BorderRadius.circular(40),
                              ),
                              child: Icon(
                                icon,
                                size: 56,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer,
                              ),
                            ),
                          const SizedBox(height: 28),
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 12),
                          Text(body, textAlign: TextAlign.center),
                          if (i == 2) ...[
                            const SizedBox(height: 24),
                            Wrap(
                              spacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final m in AppearanceMode.values)
                                  ChoiceChip(
                                    label: Text(m.label),
                                    selected: settings.mode == m,
                                    onSelected: (_) => ref
                                        .read(appearanceProvider.notifier)
                                        .update(settings.copyWith(mode: m)),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Semantics(
              label: 'Page ${_page + 1} of ${_pages.length}',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    Container(
                      margin: const EdgeInsets.all(4),
                      width: i == _page ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  TextButton(onPressed: _finish, child: const Text('Skip')),
                  const Spacer(),
                  DepthButton(
                    label: _page == _pages.length - 1 ? 'Get started' : 'Next',
                    onPressed: _page == _pages.length - 1
                        ? _finish
                        : () {
                            if (MediaQuery.disableAnimationsOf(context)) {
                              _controller.jumpToPage(_page + 1);
                            } else {
                              _controller.nextPage(
                                duration: const Duration(milliseconds: 350),
                                curve: Curves.easeOut,
                              );
                            }
                          },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
