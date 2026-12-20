import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/common.dart';
import '../../shell/presentation/home_shell.dart';
import '../application/room_providers.dart';
import '../domain/room.dart';
import 'room_form_sheet.dart';

class RoomsTab extends ConsumerWidget {
  const RoomsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final occAsync = ref.watch(roomOccupancyProvider);
    final summary = ref.watch(roomsSummaryProvider);
    final onlyVacant = ref.watch(vacancyFilterProvider);

    return Scaffold(
      appBar: const TabAppBar(title: 'Rooms'),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-rooms',
        onPressed: () => showRoomForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add room'),
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
      ),
      body: occAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => ErrorState(onRetry: () => ref.invalidate(roomsProvider)),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: '🛏️',
              text: 'Add your first room to start tracking beds.',
              action: FilledButton(onPressed: () => showRoomForm(context), child: const Text('Add room')),
            );
          }
          final shown = onlyVacant ? list.where((o) => o.vacant > 0).toList() : list;
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            children: [
              if (summary != null)
                StatRow([
                  StatCard(value: '${summary.rooms}', label: 'Rooms'),
                  StatCard(value: '${summary.beds}', label: 'Beds'),
                  StatCard(
                    value: '${summary.vacant}',
                    label: 'Vacant',
                    color: summary.vacant > 0 ? AppColors.amber : AppColors.green,
                  ),
                ]),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(spacing: 8, children: [
                  ChoiceChip(
                    label: const Text('All rooms'),
                    selected: !onlyVacant,
                    onSelected: (_) => ref.read(vacancyFilterProvider.notifier).state = false,
                  ),
                  ChoiceChip(
                    label: const Text('Only with vacancy'),
                    selected: onlyVacant,
                    onSelected: (_) => ref.read(vacancyFilterProvider.notifier).state = true,
                  ),
                ]),
              ),
              if (shown.isEmpty)
                const EmptyState(icon: '✅', text: 'No rooms with vacancy.')
              else
                Card(
                  child: Column(children: [
                    for (var i = 0; i < shown.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      RoomRow(occ: shown[i], onTap: () => context.go('/rooms/${shown[i].room.id}')),
                    ],
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}

class RoomRow extends StatelessWidget {
  const RoomRow({super.key, required this.occ, this.onTap});
  final RoomOccupancy occ;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final vacant = occ.vacant;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Container(
            width: 52,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: vacant > 0 ? AppColors.amberBg : AppColors.brandLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                child: Text(occ.room.roomNumber,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: vacant > 0 ? AppColors.amber : AppColors.brandDark)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Room ${occ.room.roomNumber}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              const SizedBox(height: 2),
              Text('${occ.occupied} of ${occ.room.totalBeds} beds occupied',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted)),
              const SizedBox(height: 6),
              BedDots(total: occ.room.totalBeds, occupied: occ.occupied),
            ]),
          ),
          const SizedBox(width: 8),
          if (vacant > 0)
            Pill('$vacant vacant', tone: PillTone.amber)
          else if (vacant < 0)
            Pill('Over by ${-vacant}', tone: PillTone.amber)
          else
            const Pill('Full'),
        ]),
      ),
    );
  }
}

class BedDots extends StatelessWidget {
  const BedDots({super.key, required this.total, required this.occupied});
  final int total;
  final int occupied;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Wrap(spacing: 3, runSpacing: 3, children: [
          for (var i = 0; i < total; i++)
            Container(
              width: 14,
              height: 10,
              decoration: BoxDecoration(
                color: i < occupied ? AppColors.brand : Colors.white,
                borderRadius: BorderRadius.circular(3),
                border: i < occupied ? null : Border.all(color: AppColors.amber, width: 1.5),
              ),
            ),
        ]),
      );
}
