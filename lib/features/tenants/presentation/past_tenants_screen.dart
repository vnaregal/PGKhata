import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/common.dart';
import '../../rooms/application/room_providers.dart';
import '../application/tenant_providers.dart';

class PastTenantsScreen extends ConsumerWidget {
  const PastTenantsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final past = ref.watch(pastTenantsProvider);
    final rooms = ref.watch(roomsByIdProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Past tenants')),
      body: past.isEmpty
          ? const EmptyState(icon: '📭', text: 'No past tenants.')
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: Column(children: [
                    for (var i = 0; i < past.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        minVerticalPadding: 12,
                        leading: Avatar(past[i].name),
                        title: Text(past[i].name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                            'Was in room ${roomLabelFor(past[i], rooms)} · left ${past[i].moveOutDate!.toDisplay()}',
                            style: const TextStyle(color: AppColors.muted)),
                        onTap: () => context.go('/tenants/${past[i].id}'),
                      ),
                    ],
                  ]),
                ),
              ],
            ),
    );
  }
}
