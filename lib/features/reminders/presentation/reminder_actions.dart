import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/widgets/common.dart';
import '../../rent/domain/tenant_month_status.dart';
import '../application/reminder_controller.dart';

/// Opens WhatsApp with the reminder; offers SMS when WhatsApp is missing (FR-REM-06).
Future<void> sendReminder(BuildContext context, WidgetRef ref, TenantMonthStatus s, ReminderSource src) async {
  final c = ref.read(reminderControllerProvider);
  final outcome = await c.send(s, src);
  if (!context.mounted) return;
  switch (outcome) {
    case ReminderOutcome.openedWhatsApp || ReminderOutcome.openedSms:
      return;
    case ReminderOutcome.failed:
      showSnack(context, 'Couldn\'t open WhatsApp or SMS on this phone.');
    case ReminderOutcome.whatsAppMissing:
      final sms = await confirmSheet(context,
          title: 'WhatsApp not found',
          message: 'WhatsApp isn\'t installed on this phone. Send the same message by SMS?',
          confirmLabel: 'Send SMS',
          danger: false);
      if (!sms || !context.mounted) return;
      final r = await c.sendSms(s, src);
      if (r == ReminderOutcome.failed && context.mounted) {
        showSnack(context, 'Couldn\'t open WhatsApp or SMS on this phone.');
      }
  }
}

/// Preview sheet with the built message and an "Open WhatsApp" button.
Future<void> showReminderPreview(BuildContext context, WidgetRef ref, TenantMonthStatus s, ReminderSource src) {
  ref.read(analyticsProvider).log('reminder_previewed');
  final text = ref.read(reminderControllerProvider).messageFor(s) ?? '';
  return showAppSheet<void>(
    context,
    (c) => Builder(builder: (c) {
      return SheetScaffold(
        title: 'Reminder to ${s.tenant.name}',
        lead: 'This message opens in WhatsApp. Press Send there.',
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFECE5DD), borderRadius: BorderRadius.circular(12)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: const BoxDecoration(
                color: Color(0xFFE7FFDB),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(10),
                  topRight: Radius.circular(10),
                  bottomRight: Radius.circular(10),
                  bottomLeft: Radius.circular(2),
                ),
              ),
              child: Text(text, style: const TextStyle(fontSize: 14, height: 1.45)),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.whatsappDark),
            icon: const Icon(Icons.chat),
            label: const Text('Open WhatsApp'),
            onPressed: () {
              final parent = Navigator.of(c).context;
              Navigator.pop(c);
              sendReminder(parent, ref, s, src);
            },
          ),
        ],
      );
    }),
  );
}
