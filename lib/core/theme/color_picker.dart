import 'package:material_ui/material_ui.dart';

import '../../features/widgets/domain/widget_content.dart';
import 'appearance.dart';
import 'depth_button.dart';

/// Full colour picker: preset swatches + custom `+` button opening a
/// 2D Saturation/Value + rainbow Hue modal (matching the custom accent
/// picker interface), plus inline hex input and optional contrast check.
class AnyColorPicker extends StatefulWidget {
  const AnyColorPicker({
    super.key,
    required this.label,
    required this.color,
    required this.onChanged,
    this.onClear,
    this.clearLabel = 'Use default',
    this.contrastAgainst,
    this.modalTitle,
  });

  final String label;
  final Color color;
  final ValueChanged<Color> onChanged;

  /// When set, shows a button to clear back to the default colour.
  final VoidCallback? onClear;
  final String clearLabel;

  /// Optional background colour to check WCAG 3:1 contrast against.
  final Color? contrastAgainst;

  /// Title shown at the top of the custom colour modal.
  final String? modalTitle;

  @override
  State<AnyColorPicker> createState() => _AnyColorPickerState();
}

class _AnyColorPickerState extends State<AnyColorPicker> {
  late final TextEditingController _hex = TextEditingController(
    text: hexColor(widget.color.toARGB32()),
  );

  String? _hexError;
  bool _hexFocused = false;

  @override
  void didUpdateWidget(AnyColorPicker old) {
    super.didUpdateWidget(old);
    // Don't fight the user while they are typing a hex value.
    if (_hexFocused) return;
    final parsed = parseHexColor(_hex.text);
    if (parsed != widget.color.toARGB32()) {
      _hex.text = hexColor(widget.color.toARGB32());
      _hexError = null;
    }
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  Future<void> _openCustomModal() async {
    final picked = await showCustomColorPickerDialog(
      context,
      initialColor: widget.color,
      title: widget.modalTitle ?? 'Custom ${widget.label}',
    );
    if (picked != null) {
      widget.onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final argb = widget.color.toARGB32();
    final isPreset = kAccentSeeds.any((c) => c.toARGB32() == argb);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _openCustomModal,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outlineVariant),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            SizedBox(
              width: 110,
              child: TextField(
                controller: _hex,
                decoration: InputDecoration(
                  isDense: true,
                  labelText: 'Hex',
                  hintText: '#RRGGBB',
                  border: const OutlineInputBorder(),
                  errorText: _hexError,
                ),
                onTap: () => _hexFocused = true,
                onSubmitted: (_) => _hexFocused = false,
                onTapOutside: (_) => _hexFocused = false,
                onChanged: (v) {
                  _hexFocused = true;
                  final parsed = parseHexColor(v);
                  setState(
                    () => _hexError = parsed == null && v.trim().isNotEmpty
                        ? 'Use #RRGGBB'
                        : null,
                  );
                  if (parsed != null) widget.onChanged(Color(parsed));
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AccentDots(
          selectedArgb: argb,
          onSelect: widget.onChanged,
          onCustomTap: _openCustomModal,
          isCustomSelected: !isPreset,
        ),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: _openCustomModal,
          icon: const Icon(Icons.palette_outlined, size: 18),
          label: const Text('Custom colour'),
        ),
        if (widget.contrastAgainst != null &&
            contrastRatio(argb, widget.contrastAgainst!.toARGB32()) < 3.0) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.contrast, size: 16, color: scheme.error),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Low contrast against the widget background — may be hard to read.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: scheme.error),
                ),
              ),
            ],
          ),
        ],
        if (widget.onClear != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: widget.onClear,
              icon: const Icon(Icons.restart_alt, size: 18),
              label: Text(widget.clearLabel),
            ),
          ),
      ],
    );
  }
}

/// Opens the 2D Saturation/Value + rainbow Hue modal colour picker.
Future<Color?> showCustomColorPickerDialog(
  BuildContext context, {
  required Color initialColor,
  String title = 'Custom Accent Color',
}) => showDialog<Color>(
  context: context,
  builder: (_) => _CustomColorDialog(initialColor: initialColor, title: title),
);

class _CustomColorDialog extends StatefulWidget {
  const _CustomColorDialog({required this.initialColor, required this.title});

  final Color initialColor;
  final String title;

  @override
  State<_CustomColorDialog> createState() => _CustomColorDialogState();
}

class _CustomColorDialogState extends State<_CustomColorDialog> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initialColor);
  late final TextEditingController _hex = TextEditingController(
    text: hexColor(widget.initialColor.toARGB32()),
  );
  bool _hexFocused = false;
  String? _hexError;

  Color get _current => _hsv.toColor();

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _updateHsv(HSVColor next) {
    setState(() {
      _hsv = next;
      if (!_hexFocused) {
        _hex.text = hexColor(next.toColor().toARGB32());
        _hexError = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final pureHue = HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor();
    final useBtnBg = dark ? Colors.white : const Color(0xFF0A0A0A);
    final useBtnFg = dark ? const Color(0xFF0A0A0A) : Colors.white;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      backgroundColor: dark ? const Color(0xFF1A1B1E) : const Color(0xFFF5F5F7),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              _SaturationValuePanel(
                hue: _hsv.hue,
                saturation: _hsv.saturation,
                value: _hsv.value,
                onChanged: (s, v) =>
                    _updateHsv(_hsv.withSaturation(s).withValue(v)),
              ),
              const SizedBox(height: 18),
              _HueBar(
                hue: _hsv.hue,
                pureHueColor: pureHue,
                onChanged: (h) => _updateHsv(_hsv.withHue(h)),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 60,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _current,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: dark
                            ? const Color(0xFF282A2F)
                            : const Color(0xFFE3E3E6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Text(
                            '#',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _hex,
                              decoration: InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText: '#000000',
                                errorText: _hexError,
                              ),
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                              onTap: () => _hexFocused = true,
                              onSubmitted: (_) => _hexFocused = false,
                              onTapOutside: (_) => _hexFocused = false,
                              onChanged: (v) {
                                _hexFocused = true;
                                final parsed = parseHexColor(v);
                                if (parsed != null) {
                                  setState(() {
                                    _hsv = HSVColor.fromColor(Color(parsed));
                                    _hexError = null;
                                  });
                                } else {
                                  setState(() {
                                    _hexError = v.trim().isEmpty
                                        ? null
                                        : 'Invalid hex';
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: useBtnBg,
                          foregroundColor: useBtnFg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onPressed: () => Navigator.pop(context, _current),
                        child: const Text(
                          'Use color',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaturationValuePanel extends StatelessWidget {
  const _SaturationValuePanel({
    required this.hue,
    required this.saturation,
    required this.value,
    required this.onChanged,
  });

  final double hue;
  final double saturation;
  final double value;
  final void Function(double s, double v) onChanged;

  void _pick(Offset local, Size size) {
    final s = (local.dx / size.width).clamp(0.0, 1.0);
    final v = (1.0 - local.dy / size.height).clamp(0.0, 1.0);
    onChanged(s, v);
  }

  @override
  Widget build(BuildContext context) {
    final pureHue = HSVColor.fromAHSV(1, hue, 1, 1).toColor();
    return SizedBox(
      height: 220,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final thumbX = saturation * size.width;
          final thumbY = (1.0 - value) * size.height;
          return GestureDetector(
            onPanDown: (d) => _pick(d.localPosition, size),
            onPanUpdate: (d) => _pick(d.localPosition, size),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [Colors.white, pureHue]),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black],
                      ),
                    ),
                  ),
                  Positioned(
                    left: (thumbX - 11).clamp(0.0, size.width - 22),
                    top: (thumbY - 11).clamp(0.0, size.height - 22),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x66000000),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HueBar extends StatelessWidget {
  const _HueBar({
    required this.hue,
    required this.pureHueColor,
    required this.onChanged,
  });

  final double hue;
  final Color pureHueColor;
  final ValueChanged<double> onChanged;

  void _pick(Offset local, double width) {
    final h = ((local.dx / width).clamp(0.0, 1.0)) * 360.0;
    onChanged(h);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final thumbX = (hue / 360.0).clamp(0.0, 1.0) * (width - 28);
          return GestureDetector(
            onPanDown: (d) => _pick(d.localPosition, width),
            onPanUpdate: (d) => _pick(d.localPosition, width),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 24,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFFF0000),
                        Color(0xFFFFFF00),
                        Color(0xFF00FF00),
                        Color(0xFF00FFFF),
                        Color(0xFF0000FF),
                        Color(0xFFFF00FF),
                        Color(0xFFFF0000),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: thumbX,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: pureHueColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x55000000),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Re-export so callers can show the default accent swatch row
/// without importing depth_button directly.
const List<Color> kPickerPresets = kAccentSeeds;
