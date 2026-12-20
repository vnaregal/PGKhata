import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/date_only.dart';
import '../../../core/money.dart';
import '../../../core/phone.dart';
import '../../../core/result.dart';
import '../../../core/widgets/common.dart';
import '../../reminders/application/reminder_controller.dart';
import '../../reminders/presentation/reminder_actions.dart';
import '../../rent/domain/tenant_month_status.dart';
import '../../rent/presentation/payment_sheet.dart';
import '../../rooms/application/room_providers.dart';
import '../../rooms/domain/room.dart';
import '../application/tenant_controller.dart';
import '../application/tenant_providers.dart';
import 'move_out_sheet.dart';
import 'tenant_form_sheet.dart';

class TenantDetailScreen extends ConsumerWidget {
  const TenantDetailScreen({super.key, required this.tenantId});
  final String tenantId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vmAsync = ref.watch(tenantDetailProvider(tenantId));
    return vmAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, __) => Scaffold(
          appBar: AppBar(), body: ErrorState(onRetry: () => ref.invalidate(paymentsForTenantProvider(tenantId)))),
      data: (vm) {
        if (vm == null) {
          return Scaffold(appBar: AppBar(), body: const EmptyState(icon: '🔍', text: 'This tenant no longer exists.'));
        }
        return _Detail(vm: vm);
      },
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.vm});
  final TenantDetailVm vm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = vm.tenant;
    final cur = vm.current;
    final calc = ref.watch(rentCalculatorProvider);
    final month = ref.watch(currentMonthProvider);
    final today = ref.watch(todayProvider);

    String? reminded;
    if (t.lastRemindedAt != null) {
      final d = DateOnly.fromDateTime(t.lastRemindedAt!);
      reminded = d == today ? 'Reminded today' : 'Last reminded ${d.toDisplay()}';
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.name, overflow: TextOverflow.ellipsis),
          Text(
            t.isActive
                ? 'Room ${vm.roomLabel}'
                : 'Moved out ${t.moveOutDate!.toDisplay()} · was in room ${vm.roomLabel}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: Colors.white70),
          ),
        ]),
        actions: [
          if (t.isActive)
            IconButton(
                tooltip: 'Edit tenant',
                icon: const Icon(Icons.edit),
                onPressed: () => showTenantForm(context, tenantId: t.id)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
        children: [
          if (cur != null) _StatusCard(s: cur, oldDues: vm.oldDues, reminded: reminded),
          if (cur == null && t.isActive)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text('Not billed yet. Rent starts from ${t.billingFrom.toLongName()}.',
                    style: const TextStyle(color: AppColors.muted)),
              ),
            ),
          if (!t.isActive && vm.oldDues > 0)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  const Expanded(child: Text('Unpaid rent', style: TextStyle(fontWeight: FontWeight.w600))),
                  Pill('Unpaid ${formatRupees(vm.oldDues)}', tone: PillTone.red),
                ]),
              ),
            ),
          const SectionTitle('Profile'),
          Card(
            child: Column(children: [
              KeyValueRow('Phone', formatIndianMobile(t.phone),
                  onTap: () => ref.read(messageLauncherProvider).dial(t.phone)),
              const Divider(height: 1),
              KeyValueRow('Room', vm.roomLabel),
              const Divider(height: 1),
              KeyValueRow('Rent', '${formatRupees(calc.rentFor(t, month))}/month'),
              const Divider(height: 1),
              KeyValueRow('Joined', t.joiningDate.toDisplay()),
              if (t.billingFrom != t.joiningDate.monthKey) ...[
                const Divider(height: 1),
                KeyValueRow('Billing from', t.billingFrom.toShortName()),
              ],
              if (t.rentHistory.length > 1) ...[
                const Divider(height: 1),
                KeyValueRow(
                    'Rent changes',
                    t.rentHistory
                        .map((c) => '${formatRupees(c.amount)} from ${c.effectiveFrom.toShortName()}')
                        .join('\n')),
              ],
            ]),
          ),
          const SectionTitle('Payment history'),
          if (vm.history.isEmpty)
            const EmptyState(icon: '🧾', text: 'No months billed yet.')
          else
            Card(
              child: Column(children: [
                for (var i = 0; i < vm.history.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _MonthBlock(s: vm.history[i]),
                ],
              ]),
            ),
          const SizedBox(height: 20),
          if (t.isActive)
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.red, side: const BorderSide(color: AppColors.red, width: 1.5)),
              onPressed: () => showMoveOutSheet(context, t.id),
              child: const Text('Mark as moved out'),
            )
          else ...[
            OutlinedButton(onPressed: () => _undoMoveOut(context, ref), child: const Text('Undo move-out')),
            const SizedBox(height: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.red, side: const BorderSide(color: AppColors.red, width: 1.5)),
              onPressed: () => _deletePermanently(context, ref),
              child: const Text('Delete permanently'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _undoMoveOut(BuildContext context, WidgetRef ref) async {
    final t = vm.tenant;
    final occ =
        (ref.read(roomOccupancyProvider).valueOrNull ?? const <RoomOccupancy>[]).where((o) => o.vacant > 0).toList();
    if (occ.isEmpty) {
      showSnack(context, 'No vacant beds. Free a bed or add a room first.');
      return;
    }
    final preferred = occ.where((o) => o.room.id == t.roomId).firstOrNull;
    final roomId = preferred != null
        ? preferred.room.id
        : await showModalBottomSheet<String>(
            context: context,
            showDragHandle: true,
            builder: (c) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text('Old room is full or gone. Choose a room',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ),
                for (final o in occ)
                  ListTile(
                    title: Text('Room ${o.room.roomNumber}'),
                    subtitle: Text('${o.vacant} bed${o.vacant == 1 ? '' : 's'} free'),
                    onTap: () => Navigator.pop(c, o.room.id),
                  ),
              ]),
            ),
          );
    if (roomId == null || !context.mounted) return;
    final r = ref.read(tenantControllerProvider).undoMoveOut(t.id, roomId);
    switch (r) {
      case Ok():
        showSnack(context, '${t.name} is active again.');
      case Fail(:final failure):
        showSnack(context, failure.message);
    }
  }

  Future<void> _deletePermanently(BuildContext context, WidgetRef ref) async {
    final t = vm.tenant;
    final n = vm.history.fold(0, (s, h) => s + h.payments.length);
    final ok = await confirmSheet(context,
        title: 'Delete ${t.name} permanently?',
        message: 'This deletes ${t.name} and all $n payment${n == 1 ? '' : 's'} permanently. This cannot be undone. '
            'Needs internet.',
        confirmLabel: 'Delete permanently');
    if (!ok || !context.mounted) return;
    final r = await ref.read(tenantControllerProvider).deletePermanently(t.id);
    if (!context.mounted) return;
    switch (r) {
      case Ok():
        context.go('/tenants');
        showSnack(context, '${t.name} deleted.');
      case Fail(:final failure):
        showSnack(context, failure.message);
    }
  }
}

class _StatusCard extends ConsumerWidget {
  const _StatusCard({required this.s, required this.oldDues, required this.reminded});
  final TenantMonthStatus s;
  final int oldDues;
  final String? reminded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paid = s.due == 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.month.toLongName(), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 4),
          Row(children: [
            Icon(paid ? Icons.check_circle : Icons.error, color: paid ? AppColors.green : AppColors.red, size: 28),
            const SizedBox(width: 8),
            Text(paid ? 'Paid' : 'Due ${formatRupees(s.due)}',
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w700, color: paid ? AppColors.green : AppColors.red)),
          ]),
          if (s.state == RentState.partial)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Paid ${formatRupees(s.paid)} of ${formatRupees(s.expected)}',
                  style: const TextStyle(color: AppColors.muted)),
            ),
          if (s.overdueDays > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Overdue by ${s.overdueDays} day${s.overdueDays == 1 ? '' : 's'}',
                  style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            if (oldDues > 0) Pill('Old dues ${formatRupees(oldDues)}', tone: PillTone.red),
            if (reminded != null)
              Pill(reminded!, tone: reminded == 'Reminded today' ? PillTone.green : PillTone.neutral),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            if (!paid) ...[
              Expanded(
                child: WhatsAppButton(
                  label: 'Remind',
                  onPressed: () => sendReminder(context, ref, s, ReminderSource.tenantDetail),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(40)),
                onPressed: () => showPaymentSheet(context, tenantId: s.tenant.id, month: s.month),
                child: const Text('Mark paid'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _MonthBlock extends StatelessWidget {
  const _MonthBlock({required this.s});
  final TenantMonthStatus s;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: s.payments.isEmpty ? () => showPaymentSheet(context, tenantId: s.tenant.id, month: s.month) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(s.month.toLongName(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15))),
              StatusChip(s),
            ]),
            if (s.payments.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('No payment · tap to add', style: TextStyle(fontSize: 13, color: AppColors.muted)),
              ),
            for (final p in s.payments)
              InkWell(
                onTap: () => showPaymentSheet(context, tenantId: s.tenant.id, month: s.month, payment: p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(
                      child: Text('${formatRupees(p.amount)} · ${p.mode.label} · ${p.paidOn.toDisplay()}',
                          style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                    ),
                    if (p.hasPendingWrites)
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(Icons.cloud_upload_outlined, size: 16, color: AppColors.muted),
                      ),
                    const Text('Edit', style: TextStyle(color: AppColors.brand, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
          ]),
        ),
      );
}
