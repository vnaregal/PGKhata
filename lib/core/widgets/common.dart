import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../features/rent/domain/tenant_month_status.dart';
import '../money.dart';

enum PillTone { green, red, amber, neutral }

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.tone = PillTone.neutral, this.icon});
  final String text;
  final PillTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (tone) {
      PillTone.green => (AppColors.green, AppColors.greenBg),
      PillTone.red => (AppColors.red, AppColors.redBg),
      PillTone.amber => (AppColors.amber, AppColors.amberBg),
      PillTone.neutral => (AppColors.muted, AppColors.neutralBg),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
        Flexible(
          child: Text(text,
              overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
        ),
      ]),
    );
  }
}

/// Status = colour + icon + text, never colour alone (FR-RENT-02).
class StatusChip extends StatelessWidget {
  const StatusChip(this.s, {super.key});
  final TenantMonthStatus? s;

  @override
  Widget build(BuildContext context) {
    final st = s;
    if (st == null || st.state == RentState.notBilled) {
      return const Pill('Not billed', icon: Icons.remove_circle_outline);
    }
    final label = st.due == 0 ? 'Paid' : 'Due ${formatRupees(st.due)}';
    return Semantics(
      label: st.due == 0
          ? '${st.tenant.name}, paid'
          : '${st.tenant.name}, due ${st.due} rupees${st.overdueDays > 0 ? ', overdue ${st.overdueDays} days' : ''}',
      excludeSemantics: true,
      child: st.due == 0
          ? Pill(label, tone: PillTone.green, icon: Icons.check)
          : Pill(label, tone: PillTone.red, icon: Icons.circle),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.value, required this.label, this.color});
  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(children: [
          FittedBox(
            child:
                Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: color ?? AppColors.ink)),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted), textAlign: TextAlign.center),
        ]),
      );
}

class StatRow extends StatelessWidget {
  const StatRow(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: children[i]),
          ],
        ]),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text, this.action});
  final String icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(icon, style: const TextStyle(fontSize: 42)),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      );
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, this.onRetry});
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: '⚠️',
        text: 'Something went wrong. Please try again.',
        action: onRetry == null ? null : OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(text.toUpperCase(),
            style:
                const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 0.5)),
      );
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.tone = PillTone.neutral});
  final String name;
  final PillTone tone;

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final a = parts.first.characters.first;
    final b = parts.length > 1 ? parts.last.characters.first : '';
    return (a + b).toUpperCase();
  }

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: 20,
        backgroundColor: switch (tone) {
          PillTone.green => AppColors.green,
          PillTone.red => AppColors.red,
          PillTone.amber => AppColors.amber,
          PillTone.neutral => const Color(0xFF8A97A3),
        },
        child: Text(initials(name),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
      );
}

class KeyValueRow extends StatelessWidget {
  const KeyValueRow(this.k, this.v, {super.key, this.onTap});
  final String k;
  final String v;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Text(k, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(v,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 15, color: onTap == null ? AppColors.ink : AppColors.brand)),
            ),
          ]),
        ),
      );
}

void showSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 3)));
}

/// Destructive confirmation; never one tap.
Future<bool> confirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = true,
}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (c) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(message, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel'))),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.red) : null,
              onPressed: () => Navigator.pop(c, true),
              child: Text(confirmLabel),
            ),
          ),
        ]),
      ]),
    ),
  );
  return r ?? false;
}

/// Standard scrollable bottom-sheet body with title.
class SheetScaffold extends StatelessWidget {
  const SheetScaffold({super.key, required this.title, this.lead, required this.children});
  final String title;
  final String? lead;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            if (lead != null) ...[
              const SizedBox(height: 4),
              Text(lead!, style: const TextStyle(fontSize: 14, color: AppColors.muted)),
            ],
            const SizedBox(height: 16),
            ...children,
          ]),
        ),
      );
}

Future<T?> showAppSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: builder,
    );

class WhatsAppButton extends StatelessWidget {
  const WhatsAppButton({super.key, required this.onPressed, this.label = 'Remind'});
  final VoidCallback onPressed;
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Send WhatsApp reminder',
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.whatsappDark,
            minimumSize: const Size(48, 40),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: const StadiumBorder(),
            textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          onPressed: onPressed,
          icon: const Icon(Icons.chat, size: 16),
          label: Text(label),
        ),
      );
}

/// ‹ Month YYYY › bar.
class MonthPickerBar extends StatelessWidget {
  const MonthPickerBar({super.key, required this.label, this.onPrev, this.onNext});
  final String label;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(children: [
          IconButton(
              tooltip: 'Previous month',
              onPressed: onPrev,
              icon: const Icon(Icons.chevron_left),
              color: AppColors.brand),
          Expanded(
              child: Text(label,
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          IconButton(
              tooltip: 'Next month', onPressed: onNext, icon: const Icon(Icons.chevron_right), color: AppColors.brand),
        ]),
      );
}
