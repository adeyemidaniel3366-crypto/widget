import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/nav_tiles.dart' show aboveTabs;
import '../../../core/platform/device_data.dart';
import '../../../core/platform/platform_actions.dart';
import '../domain/widget_catalog.dart';
import '../domain/widget_content.dart';
import 'device_sources.dart';
import 'faces/action_faces.dart'
    show looksLikeAddress, searchEngineName, searchHint;
import 'faces/face_shared.dart';

// What taps on the previews open.

Future<void> openShortcut(BuildContext context, InstalledApp app) async {
  final launched = await DeviceDataBridge.launchApp(app.packageName);
  if (launched || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          'Could not open ${app.label}. It may have been uninstalled.',
        ),
      ),
    );
}

void showContactSheet(BuildContext context, String name, String phone) {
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
                      SnackBar(content: Text('Message $phone on Android.')),
                    );
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.copy),
              title: const Text('Copy phone number'),
              onTap: () {
                final messenger = ScaffoldMessenger.of(context);
                unawaited(Clipboard.setData(ClipboardData(text: phone)));
                Navigator.pop(sheetCtx);
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text('Copied $phone')));
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _ExpenseDialogResult {
  const _ExpenseDialogResult(this.label, this.amount);
  final String label;
  final String amount;
}

class _AddExpenseDialog extends StatefulWidget {
  const _AddExpenseDialog();

  @override
  State<_AddExpenseDialog> createState() => _AddExpenseDialogState();
}

class _AddExpenseDialogState extends State<_AddExpenseDialog> {
  final _label = TextEditingController();
  final _amount = TextEditingController();

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add expense'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _label,
          decoration: const InputDecoration(labelText: 'What was it?'),
        ),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Amount'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(
          context,
          _ExpenseDialogResult(_label.text, _amount.text),
        ),
        child: const Text('Add'),
      ),
    ],
  );
}

Future<void> addExpenseDialog(
  BuildContext context,
  ContentMap c,
  FaceUpdate update,
) async {
  final res = await showDialog<_ExpenseDialogResult>(
    context: context,
    builder: (_) => const _AddExpenseDialog(),
  );
  if (res == null || !context.mounted) return;
  final value = double.tryParse(res.amount.trim());
  final labelText = res.label.trim();
  if (value == null || value <= 0 || !value.isFinite) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Enter an amount above zero')),
      );
    return;
  }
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

/// Searches the phone's apps and the web, then this app's widgets.
void showPhoneSearch(BuildContext context, ContentMap settings) => unawaited(
  showModalBottomSheet<void>(
    context: aboveTabs(context),
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
      child: _PhoneSearch(
        settings: settings,
        onOpenWidget: (id) => context.push('/editor/$id'),
      ),
    ),
  ),
);

class _PhoneSearch extends ConsumerStatefulWidget {
  const _PhoneSearch({required this.settings, required this.onOpenWidget});

  /// The Search Bar's engine and browser.
  final ContentMap settings;
  final void Function(String id) onOpenWidget;

  @override
  ConsumerState<_PhoneSearch> createState() => _PhoneSearchState();
}

class _PhoneSearchState extends ConsumerState<_PhoneSearch> {
  String query = '';

  void _web() {
    Navigator.pop(context);
    unawaited(
      DeviceDataBridge.webSearch(
        query,
        engine: cStr(widget.settings, 'engine', 'google'),
        browser: cStr(widget.settings, 'browser'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = query.toLowerCase();
    final apps = [
      for (final a
          in ref.watch(installedAppsProvider).value ?? const <InstalledApp>[])
        if (q.isNotEmpty && a.label.toLowerCase().contains(q)) a,
    ];
    final widgets = [
      for (final d in kWidgetCatalog)
        if (q.isNotEmpty &&
            '${d.name} ${d.tagline} ${d.category.label}'.toLowerCase().contains(
              q,
            ))
          d,
    ];
    final heading = Theme.of(context).textTheme.titleSmall;
    Widget section(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(text, style: heading),
    );
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: TextField(
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: '${searchHint(widget.settings)} or your apps',
                ),
                onChanged: (text) => setState(() => query = text.trim()),
                onSubmitted: (_) {
                  if (query.isNotEmpty && DeviceDataBridge.isAndroid) _web();
                },
              ),
            ),
            if (query.isNotEmpty && DeviceDataBridge.isAndroid)
              ListTile(
                leading: Icon(
                  looksLikeAddress(query) ? Icons.open_in_new : Icons.public,
                ),
                title: Text(
                  looksLikeAddress(query)
                      ? 'Open $query'
                      : 'Search ${searchEngineName(widget.settings)} for “$query”',
                ),
                onTap: _web,
              ),
            if (apps.isNotEmpty) section('Apps'),
            for (final app in apps.take(12))
              ListTile(
                leading: AppIconImage(app, size: 40),
                title: Text(app.label),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(DeviceDataBridge.launchApp(app.packageName));
                },
              ),
            if (widgets.isNotEmpty) section('Widgets in Material 0'),
            for (final d in widgets.take(6))
              ListTile(
                leading: Icon(d.icon),
                title: Text(d.name),
                onTap: () {
                  Navigator.pop(context);
                  widget.onOpenWidget(d.id);
                },
              ),
            if (query.isNotEmpty && apps.isEmpty && widgets.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Text(
                  DeviceDataBridge.isAndroid
                      ? 'No apps or widgets match “$query”.'
                      : 'No widgets match “$query”. App and web results '
                            'work in the Android app.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
