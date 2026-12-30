import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/nav_tiles.dart' show aboveTabs;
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
  // Nobody wants to be greeted by a zero.
  final headline = stats.streak > 0
      ? '${stats.streak} day streak'
      : checkins.isEmpty
      ? 'Day 1 starts today'
      : 'Start again today';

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
              stats.streak > 0 ? '${stats.streak}d' : 'Day 1',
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
              headline,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: stats.week[i] ? accent : fg.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                      border: i == now.weekday - 1
                          ? Border.all(color: accent, width: 2)
                          : null,
                    ),
                    child: stats.week[i]
                        ? Icon(Icons.check, size: 18, color: onColor(accent))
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
          expenses.isEmpty
              ? 'Tap + to log'
              : 'Week ${formatMoney(totals.week, currency)}',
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
                  style: faceStyle(fg, 30, FontWeight.w900, const [
                    FontFeature.tabularFigures(),
                  ]),
                ),
                Text(
                  expenses.isEmpty
                      ? 'Tap + to log what you spend'
                      : budget > 0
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
            // The last bar is today.
            for (final (i, v) in totals.last7.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: v <= 0
                          ? fg.withValues(alpha: 0.15)
                          : i == 6
                          ? accent
                          : accent.withValues(alpha: 0.5),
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
                style: faceStyle(muted, 11),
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
                    style: faceStyle(fg, 13, FontWeight.w800, const [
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

/// Today's steps from the phone. [steps] is null when there is no
/// count; [activityOn] says whether that is a missing permission.
Widget stepsActivityFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size, {
  required int? steps,
  required bool activityOn,
  required bool loading,
  required VoidCallback onConnect,
  required VoidCallback onRetry,
}) {
  if (steps == null) {
    return ConnectFace(
      icon: Icons.directions_walk,
      title: !activityOn
          ? 'Steps from your phone'
          : loading
          ? 'Reading your steps'
          : 'No step count',
      body: !activityOn
          ? 'Counting starts when you connect.'
          : loading
          ? 'One moment.'
          : 'This needs a step sensor and up-to-date Google Play services.',
      action: !activityOn
          ? 'Connect'
          : loading
          ? null
          : 'Try again',
      onAction: activityOn ? onRetry : onConnect,
      fg: fg,
      accent: accent,
      muted: muted,
      size: size,
    );
  }
  final goal = cNum(c, 'goal', 8000).round().clamp(1, 1000000);
  final left = goal - steps;
  final status = left > 0
      ? '${formatMoney(left.toDouble(), '')} to go'
      : 'Goal reached';
  final short = steps >= 1000
      ? '${(steps / 1000).toStringAsFixed(1)}k'
      : '$steps';

  if (size == '2x2') {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Ring(
          fraction: steps / goal,
          color: accent,
          track: fg.withValues(alpha: 0.12),
          label: short,
          fg: fg,
          labelSize: 17,
          size: 92,
        ),
        const SizedBox(height: 8),
        Text(status, style: faceStyle(muted, 12)),
      ],
    );
  }

  return Row(
    children: [
      Ring(
        fraction: steps / goal,
        color: accent,
        track: fg.withValues(alpha: 0.12),
        label: '${(steps * 100 / goal).floor()}%',
        fg: fg,
        labelSize: 17,
        size: 96,
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatMoney(steps.toDouble(), ''),
                style: faceStyle(fg, 34, FontWeight.w800, const [
                  FontFeature.tabularFigures(),
                ]),
              ),
            ),
            const SizedBox(height: 2),
            Text('steps today', style: faceStyle(fg, 13)),
            const SizedBox(height: 6),
            Text(
              '$status · goal ${formatMoney(goal.toDouble(), '')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(muted, 12),
            ),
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
  String size, {
  required VoidCallback onChoose,
}) {
  // A contact without a number cannot be called or messaged.
  final contacts = [
    for (final p in cMaps(c, 'contacts'))
      if ('${p['phone'] ?? ''}'.trim().isNotEmpty) p,
  ];
  if (contacts.isEmpty) {
    return ConnectFace(
      icon: Icons.person_add_alt,
      title: 'Your favourite people',
      body: 'Choose them from your phone to call or message in a tap.',
      action: 'Choose contact',
      onAction: onChoose,
      fg: fg,
      accent: accent,
      muted: muted,
      size: size,
    );
  }
  String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts[1][0] : ''))
        .toUpperCase();
  }

  // Everyone keeps their own colour, picked from their name.
  Color colourOf(String name) {
    final seed = name.runes.fold<int>(7, (h, r) => (h * 31 + r) & 0xFFFFFF);
    return HSLColor.fromAHSL(1, (seed % 360).toDouble(), 0.5, 0.31).toColor();
  }

  final side = size == '4x4' ? 84.0 : (size == '2x2' ? 46.0 : 52.0);

  Widget personTile(ContentMap person) {
    final name = '${person['name'] ?? ''}';
    final phone = '${person['phone'] ?? ''}'.trim();
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        showModalBottomSheet<void>(
          context: aboveTabs(context),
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
            width: side,
            height: side,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colourOf(name),
            ),
            child: Text(
              initials(name),
              style: TextStyle(
                color: Colors.white,
                fontSize: side * 0.34,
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

/// Glasses of water today against a goal: one tap adds one.
Widget waterTrackerFace(
  ContentMap c,
  Color fg,
  Color accent,
  Color muted,
  String size,
  FaceUpdate update,
  DateTime now,
) {
  final count = waterToday(c, now);
  final goal = cNum(c, 'goal', 8).round().clamp(1, 30);
  void add(int glasses) =>
      update({'day': todayKey(now), 'count': (count + glasses).clamp(0, 99)});
  final ring = FittedBox(
    child: Ring(
      fraction: count / goal,
      color: accent,
      track: accent.withValues(alpha: 0.24),
      label: '',
      icon: Icons.water_drop,
      fg: accentInk(accent, fg),
    ),
  );
  final addButton = IconButton.filled(
    tooltip: 'Add a glass',
    style: IconButton.styleFrom(
      backgroundColor: accent,
      foregroundColor: onColor(accent),
    ),
    icon: const Icon(Icons.add),
    onPressed: () => add(1),
  );
  final status = count >= goal ? 'Goal reached' : 'glasses today';
  if (size == '2x2') {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: ring),
              addButton,
            ],
          ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$count of $goal',
            style: faceStyle(fg, 20, FontWeight.w900),
          ),
        ),
        Text(
          status,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: faceStyle(muted, 12),
        ),
      ],
    );
  }
  return Row(
    children: [
      Flexible(child: ring),
      const SizedBox(width: 14),
      Expanded(
        flex: 2,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$count of $goal',
                style: faceStyle(fg, 28, FontWeight.w900),
              ),
            ),
            Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: faceStyle(muted, 13),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Remove a glass',
        color: fg,
        disabledColor: fg.withValues(alpha: 0.3),
        icon: const Icon(Icons.remove),
        onPressed: count == 0 ? null : () => add(-1),
      ),
      const SizedBox(width: 4),
      addButton,
    ],
  );
}
