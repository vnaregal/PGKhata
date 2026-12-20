import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/result.dart';
import '../../../core/widgets/common.dart';
import '../../rent/application/rent_providers.dart';
import '../../rent/domain/tenant_month_status.dart';
import '../../tenants/presentation/tenant_form_sheet.dart';
import '../application/room_controller.dart';
import '../application/room_providers.dart';
import 'room_form_sheet.dart';
import 'rooms_tab.dart';

class RoomDetailScreen extends ConsumerWidget {
  const RoomDetailScreen({super.key, required this.roomId});
  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final occ = ref.watch(roomOccupancyByIdProvider(roomId));
    final loading = ref.watch(roomOccupancyProvider).isLoading;
    if (occ == null) {
      if (!loading) {
        // Deleted (maybe on another phone): go back to Rooms.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) context.go('/rooms');
        });
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final month = ref.watch(currentMonthProvider);
    final statuses = {
      for (final s in ref.watch(monthStatusesProvider(month)).valueOrNull ?? const <TenantMonthStatus>[]) s.tenant.id: s
    };
    final tenants = [...occ.tenants]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    Future<void> delete() async {
      final ok = await confirmSheet(context,
          title: 'Delete room ${occ.room.roomNumber}?', message: 'This cannot be undone.', confirmLabel: 'Delete room');
      if (!ok || !context.mounted) return;
      final r = ref.read(roomControllerProvider).deleteRoom(roomId);
      switch (r) {
        case Ok():
          context.go('/rooms');
          showSnack(context, 'Room ${occ.room.roomNumber} deleted');
        case Fail(:final failure):
          showSnack(context, failure.message);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Room ${occ.room.roomNumber}'),
        actions: [
          IconButton(
              tooltip: 'Edit room',
              icon: const Icon(Icons.edit),
              onPressed: () => showRoomForm(context, roomId: roomId)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
        children: [
          StatRow([
            StatCard(value: '${occ.room.totalBeds}', label: 'Beds'),
            StatCard(value: '${occ.occupied}', label: 'Occupied'),
            StatCard(
                value: '${occ.vacant < 0 ? 0 : occ.vacant}',
                label: 'Vacant',
                color: occ.vacant > 0 ? AppColors.amber : AppColors.green),
          ]),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: BedDots(total: occ.room.totalBeds, occupied: occ.occupied),
            ),
          ),
          const SectionTitle('Tenants in this room'),
          if (tenants.isEmpty)
            const EmptyState(icon: '🛏️', text: 'Nobody stays here yet.')
          else
            Card(
              child: Column(children: [
                for (var i = 0; i < tenants.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    minVerticalPadding: 12,
                    leading: Avatar(tenants[i].name,
                        tone: (statuses[tenants[i].id]?.due ?? 0) > 0 ? PillTone.red : PillTone.green),
                    title: Text(tenants[i].name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: StatusChip(statuses[tenants[i].id]),
                    onTap: () => context.go('/tenants/${tenants[i].id}'),
                  ),
                ],
              ]),
            ),
          const SizedBox(height: 16),
          if (occ.vacant > 0)
            FilledButton.icon(
              onPressed: () => showTenantForm(context, presetRoomId: roomId),
              icon: const Icon(Icons.person_add),
              label: const Text('Add tenant to this room'),
            ),
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.red, side: const BorderSide(color: AppColors.red, width: 1.5)),
            onPressed: occ.occupied > 0 ? null : delete,
            child: const Text('Delete room'),
          ),
          if (occ.occupied > 0)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('A room can be deleted only when nobody stays in it.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ),
        ],
      ),
    );
  }
}
