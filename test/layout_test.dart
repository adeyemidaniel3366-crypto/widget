import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widget/app/top_bar.dart';

/// Regression test for the blank web preview (PR #4): ContentWidth was a
/// plain Center, which expands to fill the Scaffold bottomNavigationBar
/// slot, pushing the nav to mid-screen and collapsing the body to zero
/// height. The shell must keep the nav pinned to the bottom at its
/// intrinsic height with the gallery content visible above it.
void main() {
  Future<void> pumpShell(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ContentWidth(
            child: Scaffold(
              appBar: const AppTopBar(
                title: 'Widgets',
                subtitle: '22 expressive widgets',
              ),
              body: ListView(
                children: const [
                  SizedBox(
                    key: Key('first-card'),
                    height: 200,
                    child: Text('Stacked Clock'),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: const ContentWidth(
            child: SizedBox(
              key: Key('bottom-nav'),
              height: 80,
              child: ColoredBox(color: Colors.black),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('phone: nav pinned to bottom, content visible', (tester) async {
    await pumpShell(tester, const Size(390, 844));

    final nav = tester.getRect(find.byKey(const Key('bottom-nav')));
    expect(nav.height, 80);
    expect(nav.bottom, 844, reason: 'nav must sit at the screen bottom');
    expect(nav.top, greaterThan(700));

    final title = tester.getRect(find.text('Widgets'));
    expect(title.top, lessThan(100), reason: 'top bar must be at the top');

    final card = tester.getRect(find.byKey(const Key('first-card')));
    expect(card.height, 200);
    expect(card.top, lessThan(nav.top));
    expect(find.text('Stacked Clock'), findsOneWidget);
  });

  testWidgets('desktop: content centred at max width, nav at bottom', (
    tester,
  ) async {
    await pumpShell(tester, const Size(1280, 900));

    final nav = tester.getRect(find.byKey(const Key('bottom-nav')));
    expect(nav.width, kContentMaxWidth);
    expect(nav.left, (1280 - kContentMaxWidth) / 2);
    expect(nav.bottom, 900);

    final card = tester.getRect(find.byKey(const Key('first-card')));
    expect(card.width, kContentMaxWidth);
    expect(card.left, (1280 - kContentMaxWidth) / 2);
  });
}
