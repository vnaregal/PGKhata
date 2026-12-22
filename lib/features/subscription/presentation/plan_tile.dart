import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/common.dart';
import '../../rooms/application/room_providers.dart';
import '../application/subscription_providers.dart';

/// Settings row. While the switch is off it only tells owners the app is free
/// for now, so a later charge is not a surprise.
class PlanTile extends ConsumerWidget {
  const PlanTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(planStatusProvider);
    if (!status.enabled) return const KeyValueRow('Plan', 'Free during the launch period');
    final beds = ref.watch(roomsSummaryProvider)?.beds ?? 0;
    final plan = status.plan;
    return ListTile(
      leading: const Icon(Icons.workspace_premium_outlined),
      title: Text(plan == null ? 'Your plan' : '${plan.id.label} plan'),
      subtitle: plan == null
          ? null
          : Text(beds > plan.bedLimit
              ? '$beds beds · this plan covers up to ${plan.bedLimit}'
              : '$beds of ${plan.bedLimit} beds used'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/plans'),
    );
  }
}
