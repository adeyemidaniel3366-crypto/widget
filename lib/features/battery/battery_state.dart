/// Battery snapshot formatting, shared by the app preview and tests.
/// The native Glance widget reads BatteryManager directly; this mirrors
/// the same wording so preview and widget agree.
class BatterySnapshot {
  const BatterySnapshot({
    required this.levelPercent,
    required this.isCharging,
    this.isFull = false,
    this.minutesRemaining,
  });

  /// 0–100, or null when unknown.
  final int? levelPercent;
  final bool isCharging;
  final bool isFull;
  final int? minutesRemaining;

  int? get _clampedLevel => levelPercent?.clamp(0, 100);

  bool get isLow => (_clampedLevel ?? 100) <= 20 && !isCharging;

  String get levelLabel => _clampedLevel == null ? '—' : '$_clampedLevel%';

  String get statusLabel {
    if (_clampedLevel == null) return 'Battery unknown';
    if (isFull || (_clampedLevel == 100 && isCharging)) return 'Fully charged';
    if (isCharging) return 'Charging';
    if (isLow) return 'Low battery';
    return 'On battery';
  }

  String? get remainingLabel {
    final m = minutesRemaining;
    if (m == null || m <= 0) return null;
    final h = m ~/ 60;
    final r = m % 60;
    final span = h == 0 ? '${r}m' : (r == 0 ? '${h}h' : '${h}h ${r}m');
    return isCharging ? '$span to full' : '$span left';
  }

  /// Ring fill fraction 0.0–1.0.
  double get fraction => ((levelPercent ?? 0).clamp(0, 100)) / 100.0;
}
