import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/date_only.dart';
import '../../../core/money.dart';
import '../../../core/widgets/common.dart';
import '../../rent/application/rent_providers.dart';
import '../../shell/presentation/home_shell.dart';
import '../application/reminder_controller.dart';
import 'reminder_actions.dart';

class RemindersTab extends ConsumerWidget {
  const RemindersTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(currentMonthProvider);
    final today = ref.watch(todayProvider);
    final loading = !ref.watch(monthStatusesProvider(month)).hasValue;
    final rows = ref.watch(reminderRowsProvider);
    final pending = rows.fold(0, (s, r) => s + r.due);

    return Scaffold(
      appBar: const TabAppBar(title: 'Reminders'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
              children: [
                if (rows.isEmpty)
                  const EmptyState(icon: '🎉', text: 'No pending rent this month. Nobody to remind.')
                else ...[
                  Card(
                    color: AppColors.brandLight,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${rows.length} tenant${rows.length == 1 ? '' : 's'} to remind for ${month.toLongName()}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        const SizedBox(height: 4),
                        Text(
                            'Pending ${formatRupees(pending)}. Tap Send to open WhatsApp with the message ready, '
                            'then press Send in WhatsApp.',
                            style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                      ]),
                    ),
                  ),
                  Card(
                    child: Column(children: [
                      for (var i = 0; i < rows.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(children: [
                            Avatar(rows[i].tenant.name, tone: PillTone.red),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(rows[i].tenant.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                                const SizedBox(height: 2),
                                Text(
                                    'Room ${rows[i].roomLabel} · Due ${formatRupees(rows[i].due)}'
                                    '${rows[i].overdueDays > 0 ? ' · ${rows[i].overdueDays} d overdue' : ''}',
                                    style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                                const SizedBox(height: 4),
                                _RemindedPill(at: rows[i].tenant.lastRemindedAt, today: today),
                              ]),
                            ),
                            const SizedBox(width: 8),
                            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              WhatsAppButton(
                                label: 'Send',
                                onPressed: () => sendReminder(context, ref, rows[i], ReminderSource.reminders),
                              ),
                              TextButton(
                                onPressed: () => showReminderPreview(context, ref, rows[i], ReminderSource.reminders),
                                child: const Text('Preview'),
                              ),
                            ]),
                          ]),
                        ),
                      ],
                    ]),
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Edit the message in Settings (⚙). Automatic bulk reminders come in a later version.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ),
              ],
            ),
    );
  }
}

class _RemindedPill extends StatelessWidget {
  const _RemindedPill({required this.at, required this.today});
  final DateTime? at;
  final DateOnly today;

  @override
  Widget build(BuildContext context) {
    if (at == null) return const Pill('Not reminded yet', tone: PillTone.amber);
    final d = DateOnly.fromDateTime(at!);
    if (d == today) return const Pill('Reminded today', tone: PillTone.green, icon: Icons.check);
    return Pill('Last reminded ${d.toDisplay()}');
  }
}
