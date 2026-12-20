import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../core/widgets/common.dart';
import '../../reminders/application/reminder_controller.dart';
import '../../reminders/presentation/reminder_actions.dart';
import '../../shell/presentation/home_shell.dart';
import '../../tenants/application/tenant_providers.dart';
import '../application/rent_providers.dart';
import '../domain/tenant_month_status.dart';
import 'payment_sheet.dart';

class RentTab extends ConsumerWidget {
  const RentTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedRentMonthProvider);
    final (from, to) = ref.watch(rentMonthRangeProvider);
    final statusesAsync = ref.watch(monthStatusesProvider(month));
    final summary = ref.watch(rentSummaryProvider(month));
    final filter = ref.watch(rentFilterProvider);
    final rows = ref.watch(rentRowsProvider(month));
    final all = statusesAsync.valueOrNull ?? const <TenantMonthStatus>[];
    final unpaidN = all.where((r) => r.due > 0).length;
    final analytics = ref.read(analyticsProvider);

    void step(int d) {
      ref.read(selectedRentMonthProvider.notifier).step(d);
      analytics.log('rent_month_changed', {'direction': d < 0 ? 'prev' : 'next'});
    }

    void setFilter(RentFilter f) {
      ref.read(rentFilterProvider.notifier).state = f;
      analytics.log('rent_filter_changed', {'filter': f.name});
    }

    return Scaffold(
      appBar: const TabAppBar(title: 'Rent'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
        children: [
          MonthPickerBar(
            label: month.toLongName(),
            onPrev: month > from ? () => step(-1) : null,
            onNext: month < to ? () => step(1) : null,
          ),
          if (statusesAsync.isLoading && !statusesAsync.hasValue)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (statusesAsync.hasError && !statusesAsync.hasValue)
            ErrorState(onRetry: () {
              ref.invalidate(tenantsProvider);
              ref.invalidate(paymentsForMonthProvider(month));
            })
          else ...[
            if (summary != null) _SummaryCard(summary: summary),
            if (summary != null)
              StatRow([
                StatCard(value: '${summary.paidCount}', label: 'Paid', color: AppColors.green),
                StatCard(value: '${summary.unpaidCount}', label: 'Unpaid', color: AppColors.red),
              ]),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(spacing: 8, children: [
                ChoiceChip(
                    label: Text('All (${all.length})'),
                    selected: filter == RentFilter.all,
                    onSelected: (_) => setFilter(RentFilter.all)),
                ChoiceChip(
                    label: Text('Unpaid ($unpaidN)'),
                    selected: filter == RentFilter.unpaid,
                    onSelected: (_) => setFilter(RentFilter.unpaid)),
                ChoiceChip(
                    label: Text('Paid (${all.length - unpaidN})'),
                    selected: filter == RentFilter.paid,
                    onSelected: (_) => setFilter(RentFilter.paid)),
              ]),
            ),
            if (all.isEmpty)
              const EmptyState(icon: '🗓️', text: 'No tenants for this month.')
            else if (rows.isEmpty && filter == RentFilter.unpaid)
              const EmptyState(icon: '🎉', text: 'Everyone has paid for this month!')
            else if (rows.isEmpty)
              const EmptyState(icon: '🧾', text: 'Nobody has paid yet for this month.')
            else
              Card(
                child: Column(children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    RentRow(s: rows[i]),
                  ],
                ]),
              ),
          ],
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});
  final RentSummary summary;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              _Figure('Expected', formatRupees(summary.expected), AppColors.ink),
              _Figure('Collected', formatRupees(summary.collected), AppColors.green),
              _Figure('Pending', formatRupees(summary.pending), AppColors.red),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: summary.expected == 0 ? 0 : summary.collected / summary.expected,
                minHeight: 8,
                backgroundColor: AppColors.redBg,
                color: AppColors.green,
              ),
            ),
            const SizedBox(height: 6),
            Text('${summary.collectedPercent}% collected · due on ${summary.dueDate.toDisplay()}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ]),
        ),
      );
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: color)),
          ),
        ]),
      );
}

class RentRow extends ConsumerWidget {
  const RentRow({super.key, required this.s});
  final TenantMonthStatus s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paid = s.due == 0;
    final sub = switch (s.state) {
      RentState.paid => 'Paid ${formatRupees(s.paid)} · Room ${s.roomLabel}',
      RentState.partial => 'Paid ${formatRupees(s.paid)} of ${formatRupees(s.expected)} · Room ${s.roomLabel}',
      _ => 'Rent ${formatRupees(s.expected)} · Room ${s.roomLabel}',
    };
    return InkWell(
      onTap: () => showPaymentSheet(context, tenantId: s.tenant.id, month: s.month),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: paid ? AppColors.greenBg : AppColors.redBg,
            child: Icon(paid ? Icons.check : Icons.priority_high,
                color: paid ? AppColors.green : AppColors.red, size: 20, semanticLabel: paid ? 'Paid' : 'Unpaid'),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(s.tenant.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                ),
                if (!s.tenant.isActive) ...[const SizedBox(width: 6), const Pill('Moved out')],
              ]),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
              if (s.state == RentState.partial || s.overdueDays > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(spacing: 6, runSpacing: 4, children: [
                    if (s.state == RentState.partial) const Pill('Partly paid', tone: PillTone.amber),
                    if (s.overdueDays > 0)
                      Text('Overdue by ${s.overdueDays} day${s.overdueDays == 1 ? '' : 's'}',
                          style: const TextStyle(fontSize: 12, color: AppColors.red, fontWeight: FontWeight.w600)),
                  ]),
                ),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            StatusChip(s),
            if (!paid && s.tenant.isActive) ...[
              const SizedBox(height: 6),
              WhatsAppButton(onPressed: () => sendReminder(context, ref, s, ReminderSource.rent)),
            ],
          ]),
        ]),
      ),
    );
  }
}
