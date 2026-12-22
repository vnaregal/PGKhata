import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../core/widgets/common.dart';
import '../../rooms/application/room_providers.dart';
import '../application/subscription_providers.dart';
import '../domain/subscription.dart';

const kPlayStoreUrl = 'https://play.google.com/store/apps/details?id=in.pgkhata.app';

/// Reachable only while the subscription switch is on (see appRedirect).
/// This version can't take payments: that arrives in an app update (LLD 21.7).
class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(subscriptionConfigProvider).plans;
    final current = ref.watch(planStatusProvider).plan;
    final beds = ref.watch(roomsSummaryProvider)?.beds ?? 0;

    Future<void> openStore() async {
      ref.read(analyticsProvider).log('upgrade_tapped', {'plan': current?.id.firestoreValue ?? 'unknown'});
      final ok = await ref.read(messageLauncherProvider).openUrl(Uri.parse(kPlayStoreUrl));
      if (!ok && context.mounted) showSnack(context, 'Couldn\'t open the Play Store.');
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Plans')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 16, 12, 32), children: [
        Text('Your PG has $beds bed${beds == 1 ? '' : 's'}.',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        const Text(
            'Everything you have added stays, whichever plan you are on. A plan only sets how many beds you can add.',
            style: TextStyle(fontSize: 14, color: AppColors.muted)),
        const SizedBox(height: 16),
        for (final p in plans) _PlanCard(plan: p, isCurrent: p.id == current?.id),
        const SizedBox(height: 8),
        const Text('Paying for a plan needs the latest version of PG Khata.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: AppColors.muted)),
        const SizedBox(height: 8),
        FilledButton(onPressed: openStore, child: const Text('Update from Play Store')),
      ]),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.isCurrent});
  final Plan plan;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final offer = plan.offerYearly;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(plan.id.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
            if (isCurrent) const Pill('Current plan', tone: PillTone.green, icon: Icons.check),
          ]),
          const SizedBox(height: 4),
          Text('Up to ${plan.bedLimit} beds', style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 8),
          if (plan.priceYearly == 0)
            const Text('₹0', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))
          else ...[
            Text(
                '${formatRupees(plan.priceYearly)} a year'
                '${plan.priceMonthly > 0 ? ' or ${formatRupees(plan.priceMonthly)} a month' : ''}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            if (offer != null) ...[
              const SizedBox(height: 6),
              Pill('Launch offer: ${formatRupees(offer)} for the first year', tone: PillTone.amber),
            ],
          ],
        ]),
      ),
    );
  }
}
