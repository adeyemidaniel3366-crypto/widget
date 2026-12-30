import 'package:material_ui/material_ui.dart';

import 'appearance.dart';

enum DepthTone { accent, raised, quiet }

/// Raised control: top highlight, darker lip, cast shadow, press-in.
class DepthButton extends StatefulWidget {
  const DepthButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.tone = DepthTone.accent,
    this.compact = false,
    this.expand = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final DepthTone tone;
  final bool compact;
  final bool expand;

  @override
  State<DepthButton> createState() => _DepthButtonState();
}

class _DepthButtonState extends State<DepthButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = widget.onPressed != null;
    final accent = scheme.primary;
    final dark = scheme.brightness == Brightness.dark;
    final (
      Color bgTop,
      Color bgBottom,
      Color fg,
      Color shadow,
    ) = switch (widget.tone) {
      DepthTone.accent => (
        Color.lerp(accent, Colors.white, 0.28)!,
        Color.lerp(accent, Colors.black, 0.18)!,
        readableOn(accent),
        accent.withValues(alpha: 0.38),
      ),
      DepthTone.raised => (
        dark ? const Color(0xFF2C2E34) : const Color(0xFFFFFBF6),
        dark ? const Color(0xFF1A1C21) : const Color(0xFFE7E0D4),
        scheme.onSurface,
        Colors.black.withValues(alpha: dark ? 0.45 : 0.16),
      ),
      DepthTone.quiet => (
        Colors.transparent,
        Colors.transparent,
        scheme.onSurface,
        Colors.transparent,
      ),
    };

    final radius = BorderRadius.circular(widget.compact ? 16 : 20);
    final child = AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(0, _down ? 1.5 : 0, 0),
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 14 : 18,
        vertical: widget.compact ? 10 : 14,
      ),
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: widget.tone == DepthTone.quiet
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [bgTop, bgBottom],
              ),
        border: Border.all(
          color: widget.tone == DepthTone.quiet
              ? scheme.outlineVariant
              : Colors.white.withValues(alpha: dark ? 0.16 : 0.55),
        ),
        boxShadow: !enabled || _down || widget.tone == DepthTone.quiet
            ? const []
            : [
                BoxShadow(
                  color: shadow,
                  blurRadius: widget.compact ? 10 : 16,
                  offset: Offset(0, widget.compact ? 4 : 8),
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: dark ? 0.05 : 0.7),
                  blurRadius: 0,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: Row(
        mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.icon != null) ...[
            Icon(widget.icon, size: widget.compact ? 16 : 18, color: fg),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg.withValues(alpha: enabled ? 1 : 0.45),
                fontWeight: FontWeight.w700,
                fontSize: widget.compact ? 13 : 15,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );

    // Material + InkWell (not a bare GestureDetector) so the button
    // is announced as a button, focusable, and Enter/Space works.
    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onPressed,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        customBorder: RoundedRectangleBorder(borderRadius: radius),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            widthFactor: widget.expand ? null : 1,
            heightFactor: 1,
            child: child,
          ),
        ),
      ),
    );
    return Semantics(
      // Its own item for screen readers, not part of the card around it.
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: widget.onPressed,
      child: ExcludeSemantics(
        child: enabled ? button : Opacity(opacity: 0.6, child: button),
      ),
    );
  }
}

class AccentDots extends StatelessWidget {
  const AccentDots({
    super.key,
    required this.selectedArgb,
    required this.onSelect,
    this.onCustomTap,
    this.isCustomSelected = false,
  });

  final int selectedArgb;
  final ValueChanged<Color> onSelect;
  final VoidCallback? onCustomTap;
  final bool isCustomSelected;

  @override
  Widget build(BuildContext context) {
    final on = Theme.of(context).colorScheme.onSurface;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final color in kAccentSeeds)
          Semantics(
            button: true,
            selected: selectedArgb == color.toARGB32(),
            label:
                'Colour #${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => onSelect(color),
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                width: 48,
                height: 48,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selectedArgb == color.toARGB32()
                        ? on
                        : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    // Ink outline so white (light mode) and black
                    // (dark mode) swatches stay visible.
                    border: Border.all(color: on.withValues(alpha: 0.22)),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.lerp(color, Colors.white, 0.22)!,
                        color,
                        Color.lerp(color, Colors.black, 0.18)!,
                      ],
                    ),
                  ),
                  child: selectedArgb == color.toARGB32()
                      ? Icon(Icons.check, size: 18, color: readableOn(color))
                      : null,
                ),
              ),
            ),
          ),
        if (onCustomTap != null)
          Semantics(
            button: true,
            selected: isCustomSelected,
            label: 'Custom colour',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onCustomTap,
              child: Container(
                width: 48,
                height: 48,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isCustomSelected ? on : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCustomSelected
                        ? Color(selectedArgb)
                        : Theme.of(context).colorScheme.surfaceContainerHigh,
                    border: Border.all(color: on.withValues(alpha: 0.22)),
                  ),
                  child: Icon(
                    Icons.add,
                    size: 22,
                    color: isCustomSelected
                        ? readableOn(Color(selectedArgb))
                        : on,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
