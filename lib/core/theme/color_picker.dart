import 'package:material_ui/material_ui.dart';

import '../../features/widgets/domain/widget_content.dart';
import 'appearance.dart';
import 'depth_button.dart';

/// Full colour picker: preset swatches for convenience, plus
/// hue/saturation/value sliders and a hex field so users can pick
/// ANY colour for a widget background, accent, or the app accent.
class AnyColorPicker extends StatefulWidget {
  const AnyColorPicker({
    super.key,
    required this.label,
    required this.color,
    required this.onChanged,
    this.onClear,
    this.clearLabel = 'Use default',
    this.contrastAgainst,
  });

  final String label;
  final Color color;
  final ValueChanged<Color> onChanged;

  /// When set, shows a button to clear back to the default colour.
  final VoidCallback? onClear;
  final String clearLabel;

  /// Optional background colour to check WCAG 3:1 contrast against.
  final Color? contrastAgainst;

  @override
  State<AnyColorPicker> createState() => _AnyColorPickerState();
}

class _AnyColorPickerState extends State<AnyColorPicker> {
  late final TextEditingController _hex = TextEditingController(
    text: hexColor(widget.color.toARGB32()),
  );

  String? _hexError;
  bool _hexFocused = false;
  bool _showSliders = false;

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

  void _setHsv({double? hue, double? saturation, double? value}) {
    final hsv = HSVColor.fromColor(widget.color);
    widget.onChanged(
      HSVColor.fromAHSV(
        1,
        hue ?? hsv.hue,
        saturation ?? hsv.saturation,
        value ?? hsv.value,
      ).toColor(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hsv = HSVColor.fromColor(widget.color);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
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
          selectedArgb: widget.color.toARGB32(),
          onSelect: widget.onChanged,
        ),
        TextButton.icon(
          onPressed: () => setState(() => _showSliders = !_showSliders),
          icon: Icon(_showSliders ? Icons.expand_less : Icons.tune, size: 18),
          label: Text(_showSliders ? 'Hide colour mixer' : 'Mix a colour'),
        ),
        if (_showSliders) ...[
          _slider(
            'Hue',
            hsv.hue,
            360,
            (v) => _setHsv(hue: v),
            gradient: const [
              Color(0xFFFF0000),
              Color(0xFFFFFF00),
              Color(0xFF00FF00),
              Color(0xFF00FFFF),
              Color(0xFF0000FF),
              Color(0xFFFF00FF),
              Color(0xFFFF0000),
            ],
          ),
          _slider(
            'Saturation',
            hsv.saturation,
            1,
            (v) => _setHsv(saturation: v),
            gradient: [
              HSVColor.fromAHSV(1, hsv.hue, 0, hsv.value).toColor(),
              HSVColor.fromAHSV(1, hsv.hue, 1, hsv.value).toColor(),
            ],
          ),
          _slider(
            'Brightness',
            hsv.value,
            1,
            (v) => _setHsv(value: v),
            gradient: [
              Colors.black,
              HSVColor.fromAHSV(1, hsv.hue, hsv.saturation, 1).toColor(),
            ],
          ),
        ],
        if (widget.contrastAgainst != null &&
            contrastRatio(
                  widget.color.toARGB32(),
                  widget.contrastAgainst!.toARGB32(),
                ) <
                3.0) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.contrast,
                size: 16,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Low contrast against the widget background — may be hard to read.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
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

  Widget _slider(
    String label,
    double value,
    double max,
    ValueChanged<double> onChanged, {
    required List<Color> gradient,
  }) {
    return Row(
      children: [
        SizedBox(width: 84, child: Text(label)),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  gradient: LinearGradient(colors: gradient),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              Semantics(
                label: label,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 14,
                    activeTrackColor: Colors.transparent,
                    inactiveTrackColor: Colors.transparent,
                    thumbColor: widget.color,
                    overlayColor: widget.color.withValues(alpha: 0.2),
                  ),
                  child: Slider(
                    value: value.clamp(0, max),
                    min: 0,
                    max: max,
                    semanticFormatterCallback: (v) => max == 360
                        ? '${v.round()} degrees'
                        : '${(v * 100).round()} percent',
                    onChanged: onChanged,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Re-export so callers can show the default accent swatch row
/// without importing depth_button directly.
const List<Color> kPickerPresets = kAccentSeeds;
