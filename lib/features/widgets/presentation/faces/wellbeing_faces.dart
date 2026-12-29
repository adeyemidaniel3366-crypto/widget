import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/platform_actions.dart';
import '../../domain/widget_content.dart';
import 'face_shared.dart';

Widget habitStreakFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  FaceUpdate update,
  DateTime now,
) {
  final checkins = cStrings(c, 'checkins');
  final stats = habitStats(checkins, now);
  final goal = cNum(c, 'goal', 5).round();
  final weekCount = stats.week.where((d) => d).length;
  const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  void toggleToday() {
    final key = todayKey(now);
    final next = stats.checkedToday
        ? checkins.where((d) => d != key).toList()
        : [...checkins, key];
    update({'checkins': next});
  }

  if (size == '2x2') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.local_fire_department, color: accent, size: 22),
            const SizedBox(width: 6),
            Text(
              '${stats.streak}d',
              style: faceStyle(fg, 22, FontWeight.w900, const [
                FontFeature.tabularFigures(),
              ]),
            ),
          ],
        ),
        Text(
          cStr(c, 'name'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(muted, 12),
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton.tonal(
            onPressed: toggleToday,
            child: Text(stats.checkedToday ? 'Checked ✓' : 'Check in'),
          ),
        ),
      ],
    );
  }

  final checkinSet = checkins.toSet();
  final today = DateTime(now.year, now.month, now.day);

  return Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(Icons.local_fire_department, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${stats.streak} day streak',
              style: faceStyle(fg, 18, FontWeight.w800),
            ),
          ),
          FilledButton.tonal(
            onPressed: toggleToday,
            child: Text(stats.checkedToday ? 'Checked ✓' : 'Check in'),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        '${cStr(c, 'name')} · $weekCount/$goal this week',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: faceStyle(muted, 13),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: stats.week[i] ? accent : fg.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                      border: i == now.weekday - 1
                          ? Border.all(color: accent, width: 2)
                          : null,
                    ),
                    child: stats.week[i]
                        ? Icon(Icons.check, size: 15, color: onColor(accent))
                        : null,
                  ),
                  const SizedBox(height: 4),
                  Text(days[i], style: faceStyle(muted, 11)),
                ],
              ),
            ),
        ],
      ),
      if (size == '4x4') ...[
        const SizedBox(height: 14),
        Text('Last 28 days', style: faceStyle(muted, 11, FontWeight.w800)),
        const SizedBox(height: 6),
        for (var row = 3; row >= 0; row--)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final daysAgo = row * 7 + (6 - col);
                        final d = today.subtract(Duration(days: daysAgo));
                        final checked = checkinSet.contains(todayKey(d));
                        return Center(
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              color: checked
                                  ? accent
                                  : fg.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    ],
  );
}

Widget expenseSnapshotFace(
  BuildContext context,
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  FaceUpdate update,
) {
  final expenses = cMaps(c, 'expenses');
  final now = DateTime.now();
  final totals = expenseTotals(expenses, now);
  final currency = cStr(c, 'currency', '₦');
  final budget = cNum(c, 'weeklyBudget');
  final maxBar = totals.last7.fold<double>(1, math.max);

  // Day-of-week letters for the last 7 days ending today.
  final dayLetters = [
    for (var i = 6; i >= 0; i--)
      dayShort[now.subtract(Duration(days: i)).weekday - 1][0],
  ];

  if (size == '2x2') {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Today', style: faceStyle(muted, 12, FontWeight.w800)),
            IconButton.filled(
              icon: const Icon(Icons.add, size: 18),
              tooltip: 'Add expense',
              visualDensity: VisualDensity.compact,
              onPressed: () => _addExpenseDialog(context, c, update),
            ),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatMoney(totals.today, currency),
            style: faceStyle(fg, 28, FontWeight.w900, const [
              FontFeature.tabularFigures(),
            ]),
          ),
        ),
        Text(
          'Week ${formatMoney(totals.week, currency)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(muted, 12),
        ),
      ],
    );
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Today', style: faceStyle(muted, 12)),
                Text(
                  formatMoney(totals.today, currency),
                  style: faceStyle(fg, 24, FontWeight.w900, const [
                    FontFeature.tabularFigures(),
                  ]),
                ),
                Text(
                  budget > 0
                      ? 'Week ${formatMoney(totals.week, currency)} / ${formatMoney(budget, currency)}'
                      : 'This week ${formatMoney(totals.week, currency)}',
                  style: faceStyle(muted, 12),
                ),
              ],
            ),
          ),
          IconButton.filled(
            icon: const Icon(Icons.add),
            tooltip: 'Add expense',
            onPressed: () => _addExpenseDialog(context, c, update),
          ),
        ],
      ),
      if (budget > 0) ...[
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: (totals.week / budget).clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: fg.withValues(alpha: 0.12),
            color: totals.week > budget ? const Color(0xFFE53935) : accent,
          ),
        ),
      ],
      const SizedBox(height: 8),
      SizedBox(
        height: 36,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final v in totals.last7)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: v > 0 ? accent : fg.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: SizedBox(
                      height: v > 0 ? (32 * (v / maxBar)).toDouble() : 4.0,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 3),
      Row(
        children: [
          for (final l in dayLetters)
            Expanded(
              child: Text(
                l,
                textAlign: TextAlign.center,
                style: faceStyle(muted, 9),
              ),
            ),
        ],
      ),
      if (size == '4x4') ...[
        const SizedBox(height: 10),
        Divider(height: 8, color: fg.withValues(alpha: 0.12)),
        if (expenses.isEmpty)
          Text('No expenses recorded yet', style: faceStyle(muted, 12))
        else
          for (final item in expenses.reversed.take(3))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${item['label'] ?? 'Expense'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: faceStyle(fg, 13),
                    ),
                  ),
                  Text(
                    formatMoney(
                      (item['amount'] as num?)?.toDouble() ?? 0,
                      currency,
                    ),
                    style: faceStyle(accent, 13, FontWeight.w800, const [
                      FontFeature.tabularFigures(),
                    ]),
                  ),
                ],
              ),
            ),
      ],
    ],
  );
}

Future<void> _addExpenseDialog(
  BuildContext context,
  ContentMap c,
  FaceUpdate update,
) async {
  final label = TextEditingController();
  final amount = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Add expense'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: label,
            decoration: const InputDecoration(labelText: 'What was it?'),
          ),
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Add'),
        ),
      ],
    ),
  );
  final value = double.tryParse(amount.text.trim());
  final labelText = label.text.trim();
  label.dispose();
  amount.dispose();
  if (ok == true && (value == null || value <= 0 || !value.isFinite)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Enter an amount above zero')),
        );
    }
    return;
  }
  if (ok == true && value != null && value > 0) {
    update({
      'expenses': [
        ...cMaps(c, 'expenses'),
        {
          'label': labelText.isEmpty ? 'Expense' : labelText,
          'amount': value,
          'date': DateTime.now().toIso8601String(),
        },
      ],
    });
  }
}

Widget stepsActivityFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  FaceUpdate update, {
  int? deviceSteps,
}) {
  final now = DateTime.now();
  final fromSensor = deviceSteps != null;
  final steps = deviceSteps ?? stepsForToday(c, now);
  final goal = cNum(c, 'goal', 8000).round().clamp(1, 1000000);
  final activeMin = cNum(
    c,
    'activeMinutes',
    (steps / 110).round().toDouble(),
  ).round().clamp(0, 1440);
  final left = goal - steps;
  final sourceText = fromSensor
      ? 'From device step sensor'
      : 'Entered by you · resets daily';

  void addSteps(int delta) {
    update({'steps': math.max(0, steps + delta), 'stepsDate': todayKey(now)});
  }

  if (size == '2x2') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Ring(
          fraction: steps / goal,
          color: accent,
          track: fg.withValues(alpha: 0.12),
          label: steps >= 1000
              ? '${(steps / 1000).toStringAsFixed(1)}k'
              : '$steps',
          fg: fg,
          labelSize: 16,
          size: 76,
        ),
        const SizedBox(height: 6),
        Text('${activeMin}m active', style: faceStyle(muted, 11)),
        SampleFootnote(
          fromSensor ? 'Device sensor' : 'Entered by you',
          color: muted,
        ),
      ],
    );
  }

  return Row(
    children: [
      Ring(
        fraction: steps / goal,
        color: accent,
        track: fg.withValues(alpha: 0.12),
        label: steps >= 1000
            ? '${(steps / 1000).toStringAsFixed(1)}k'
            : '$steps',
        fg: fg,
        labelSize: 16,
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$steps steps', style: faceStyle(fg, 18, FontWeight.w800)),
            Text(
              '${activeMin}m active · '
              '${left > 0 ? '$left left' : 'Goal reached 🎉'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(muted, 12),
            ),
            const SizedBox(height: 6),
            if (!fromSensor)
              Row(
                children: [
                  IconButton.outlined(
                    icon: const Icon(Icons.remove),
                    tooltip: 'Remove 100 steps',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => addSteps(-100),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    icon: const Icon(Icons.add),
                    tooltip: 'Add 100 steps',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => addSteps(100),
                  ),
                ],
              ),
            SampleFootnote(sourceText, color: muted),
          ],
        ),
      ),
    ],
  );
}

Widget favouriteContactsFace(
  BuildContext context,
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
) {
  final contacts = cMaps(c, 'contacts');
  if (contacts.isEmpty) {
    return Center(
      child: Text('Add contacts in the editor.', style: faceStyle(muted, 14)),
    );
  }
  String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts[1][0] : ''))
        .toUpperCase();
  }

  Widget personTile(ContentMap person) {
    final name = '${person['name'] ?? ''}';
    final phone = '${person['phone'] ?? ''}'.trim();
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        if (phone.isEmpty) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Add a phone number for $name in the editor.'),
              ),
            );
          return;
        }
        showModalBottomSheet<void>(
          context: context,
          builder: (sheetCtx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: Theme.of(sheetCtx).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(phone, style: Theme.of(sheetCtx).textTheme.bodyLarge),
                  const SizedBox(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.call_outlined),
                    title: const Text('Call'),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      final ok = await PlatformActions.dialPhone(phone);
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(content: Text('Dial $phone on Android.')),
                          );
                      }
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.sms_outlined),
                    title: const Text('Message'),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      final ok = await PlatformActions.sendSms(phone);
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text('Message $phone on Android.'),
                            ),
                          );
                      }
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.copy),
                    title: const Text('Copy phone number'),
                    onTap: () {
                      unawaited(Clipboard.setData(ClipboardData(text: phone)));
                      Navigator.pop(sheetCtx);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(content: Text('Copied $phone')),
                        );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(accent, Colors.white, 0.3)!, accent],
              ),
            ),
            child: Text(
              initials(name),
              style: TextStyle(
                color: onColor(accent),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: faceStyle(fg, 12, FontWeight.w800),
          ),
          if (phone.isNotEmpty)
            Text(
              phone,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(muted, 10),
            ),
        ],
      ),
    );
  }

  if (size == '2x2' || size == '4x4') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            for (final p in contacts.take(2)) Expanded(child: personTile(p)),
          ],
        ),
        if (contacts.length > 2) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              for (final p in contacts.skip(2).take(2))
                Expanded(child: personTile(p)),
            ],
          ),
        ],
      ],
    );
  }

  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (final p in contacts.take(4)) Expanded(child: personTile(p)),
    ],
  );
}
