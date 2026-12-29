import 'package:material_ui/material_ui.dart';

/// One consistent top bar for every screen: title (and optional
/// subtitle) left-aligned, actions right-aligned, safe-area aware,
/// content centred to the same max width as the body on wide
/// (desktop web) screens so nothing stretches or drifts apart.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.leading,
    this.maxWidth = kContentMaxWidth,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? leading;

  /// Match the width of the body below so their edges line up.
  final double maxWidth;

  @override
  Size get preferredSize => Size.fromHeight(subtitle == null ? 64 : 78);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canPop = Navigator.of(context).canPop();
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  if (leading != null)
                    leading!
                  else if (canPop)
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          // Cap scaling so the fixed-height bar never
                          // clips at large accessibility text sizes.
                          textScaler: TextScaler.linear(
                            MediaQuery.textScalerOf(context)
                                .scale(1)
                                .clamp(1.0, 1.3),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            height: 1.1,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            textScaler: TextScaler.linear(
                              MediaQuery.textScalerOf(context)
                                  .scale(1)
                                  .clamp(1.0, 1.3),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (final action in actions) action,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared content width: phone-first, centred on desktop web.
const double kContentMaxWidth = 780;

/// Centres [child] at [kContentMaxWidth] on wide screens.
///
/// Must NOT be a plain [Center]: Center expands to fill its slot, so in
/// a Scaffold bottomNavigationBar it swallows the whole screen height
/// (nav floating mid-screen, body collapsed to nothing — the blank
/// preview bug), and it loosens width so Scaffolds/ListViews inside
/// shrink to zero width. Instead: height wraps the child
/// (heightFactor: 1), width is forced to the available width up to
/// [kContentMaxWidth], centred horizontally.
class ContentWidth extends StatelessWidget {
  const ContentWidth({
    super.key,
    required this.child,
    this.maxWidth = kContentMaxWidth,
  });
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}
