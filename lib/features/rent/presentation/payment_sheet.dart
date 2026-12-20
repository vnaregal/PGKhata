import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/date_only.dart';
import '../../../core/failures.dart';
import '../../../core/money.dart';
import '../../../core/month_key.dart';
import '../../../core/result.dart';
import '../../../core/widgets/common.dart';
import '../../tenants/application/tenant_providers.dart';
import '../application/payment_controller.dart';
import '../application/rent_providers.dart';
import '../domain/payment.dart';
import '../domain/tenant_month_status.dart';

/// Add a payment for (tenant, month), or edit [payment].
Future<void> showPaymentSheet(BuildContext context,
        {required String tenantId, required MonthKey month, Payment? payment}) =>
    showAppSheet<void>(context, (_) => PaymentSheet(tenantId: tenantId, month: month, payment: payment));

class PaymentSheet extends ConsumerStatefulWidget {
  const PaymentSheet({super.key, required this.tenantId, required this.month, this.payment});
  final String tenantId;
  final MonthKey month;
  final Payment? payment;
  @override
  ConsumerState<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<PaymentSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  late DateOnly _paidOn;
  PaymentMode _mode = PaymentMode.cash;
  Map<String, String> _errors = const {};
  bool _initialised = false;

  bool get _editing => widget.payment != null;

  @override
  void initState() {
    super.initState();
    final today = ref.read(todayProvider);
    final owner = ref.read(ownerValueProvider);
    final p = widget.payment;
    if (p != null) {
      _amount.text = '${p.amount}';
      _note.text = p.note;
      _paidOn = p.paidOn;
      _mode = p.mode;
      _initialised = true;
    } else {
      // Today for the current month; the due date for past months (prototype).
      _paidOn = widget.month == today.monthKey ? today : widget.month.dayOf(owner?.rentDueDay ?? 5);
    }
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  TenantMonthStatus? _status() {
    final rows = ref.watch(monthStatusesProvider(widget.month)).valueOrNull;
    if (rows == null) return null;
    for (final r in rows) {
      if (r.tenant.id == widget.tenantId) return r;
    }
    return null;
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final d = await showDatePicker(
      context: context,
      initialDate: _paidOn.toDateTime(),
      firstDate: DateTime(today.year - 10),
      lastDate: today.toDateTime(),
      helpText: 'Payment date',
    );
    if (d != null) setState(() => _paidOn = DateOnly.fromDateTime(d));
  }

  void _save(TenantMonthStatus s) {
    final c = ref.read(paymentControllerProvider);
    final p = widget.payment;
    if (p != null) {
      final r = c.updatePayment(p, amount: _amount.text, paidOn: _paidOn, mode: _mode, note: _note.text);
      _handle(r, () => 'Payment updated');
      return;
    }
    final amount = parseRupees(_amount.text) ?? 0;
    final r = c.addPayment(
        tenantId: widget.tenantId,
        month: widget.month,
        amount: _amount.text,
        paidOn: _paidOn,
        mode: _mode,
        note: _note.text);
    _handle(r, () {
      final after = s.due - amount;
      final type = s.due == 0 ? 'extra' : (after <= 0 ? 'full' : 'partial');
      c.logMarked(type: type, mode: _mode, current: widget.month == ref.read(currentMonthProvider));
      final name = s.tenant.name;
      if (after <= 0) return '$name: paid in full for ${widget.month.toShortName()} ✓';
      return '$name: partly paid. Balance ${formatRupees(after)} (still red)';
    });
  }

  void _handle(Result<Object?> r, String Function() okMessage) {
    switch (r) {
      case Ok():
        final msg = okMessage();
        Navigator.pop(context);
        showSnack(context, msg);
      case Fail(:final failure):
        setState(() => _errors = failure is ValidationFailure ? failure.fieldErrors : {'form': failure.message});
    }
  }

  Future<void> _delete() async {
    final p = widget.payment!;
    final ok = await confirmSheet(context,
        title: 'Delete this payment?',
        message:
            '${formatRupees(p.amount)} paid on ${p.paidOn.toDisplay()} will be removed. The tenant\'s balance goes up by the same amount.',
        confirmLabel: 'Delete payment');
    if (!ok || !mounted) return;
    ref.read(paymentControllerProvider).deletePayment(p.id);
    Navigator.pop(context);
    showSnack(context, 'Payment deleted');
  }

  @override
  Widget build(BuildContext context) {
    final s = _status();
    final tenant = ref.watch(tenantByIdProvider(widget.tenantId));
    if (s == null || tenant == null) {
      return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
    }
    // "Paid so far" excludes the payment being edited.
    final otherPaid = s.paid - (widget.payment?.amount ?? 0);
    final balanceBefore = (s.expected - otherPaid).clamp(0, 1 << 31);
    if (!_initialised) {
      _initialised = true;
      if (s.due > 0) _amount.text = '${s.due}';
    }
    final amount = parseRupees(_amount.text);
    String? hint;
    Color hintColor = AppColors.muted;
    if (amount != null && amount > 0) {
      final after = s.expected - otherPaid - amount;
      if (after > 0) {
        hint = 'After this: balance ${formatRupees(after)} → stays red (partial)';
        hintColor = AppColors.red;
      } else if (after == 0) {
        hint = 'After this: fully paid → turns green ✓';
        hintColor = AppColors.green;
      } else {
        hint = 'Extra ${formatRupees(-after)} will not carry to next month.';
        hintColor = AppColors.amber;
      }
    }
    final others = s.payments.where((p) => p.id != widget.payment?.id).toList();

    return SheetScaffold(
      title: _editing ? 'Edit payment' : 'Mark paid',
      lead: '${tenant.name} · Room ${s.roomLabel} · ${widget.month.toLongName()}\n'
          'Rent ${formatRupees(s.expected)} · Paid so far ${formatRupees(otherPaid)} · Balance ${formatRupees(balanceBefore)}',
      children: [
        if (!_editing && s.due == 0)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.greenBg, borderRadius: BorderRadius.circular(10)),
            child: const Text('This month is already fully paid. You can still add an extra payment.',
                style: TextStyle(color: AppColors.green, fontSize: 13)),
          ),
        TextField(
          controller: _amount,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
          decoration: InputDecoration(labelText: 'Amount', prefixText: '₹ ', errorText: _errors['amount']),
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(hint, style: TextStyle(fontSize: 13, color: hintColor, fontWeight: FontWeight.w600)),
          ),
        const SizedBox(height: 14),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(10),
          child: InputDecorator(
            decoration: InputDecoration(
                labelText: 'Payment date', errorText: _errors['paidOn'], suffixIcon: const Icon(Icons.calendar_today)),
            child: Text(_paidOn.toDisplay(), style: const TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(height: 14),
        const Text('Mode', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.muted)),
        const SizedBox(height: 6),
        SegmentedButton<PaymentMode>(
          segments: [for (final m in PaymentMode.values) ButtonSegment(value: m, label: Text(m.label))],
          selected: {_mode},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _mode = v.first),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _note,
          maxLength: 200,
          decoration: InputDecoration(labelText: 'Note (optional)', errorText: _errors['note']),
        ),
        if (_errors['form'] != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_errors['form']!, style: const TextStyle(color: AppColors.red)),
          ),
        FilledButton(onPressed: () => _save(s), child: Text(_editing ? 'Save' : 'Save payment')),
        if (_editing) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.red, side: const BorderSide(color: AppColors.red, width: 1.5)),
            onPressed: _delete,
            child: const Text('Delete this payment'),
          ),
        ],
        if (!_editing && others.isNotEmpty) ...[
          const SectionTitle('Payments this month'),
          for (final p in others)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${formatRupees(p.amount)} · ${p.mode.label}'),
              subtitle: Text(p.paidOn.toDisplay() + (p.note.isEmpty ? '' : ' · ${p.note}')),
              trailing: TextButton(
                onPressed: () {
                  final parent = Navigator.of(context).context;
                  Navigator.pop(context);
                  showPaymentSheet(parent, tenantId: widget.tenantId, month: widget.month, payment: p);
                },
                child: const Text('Edit'),
              ),
            ),
        ],
      ],
    );
  }
}
