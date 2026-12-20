import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/widgets/common.dart';
import '../../rent/application/rent_providers.dart';

/// Bottom navigation only. Each tab brings its own Scaffold (app bar + FAB),
/// and detail screens pushed inside a tab bring theirs.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(syncErrorsProvider, (_, next) {
      final f = next.valueOrNull;
      if (f != null) showSnack(context, f.message);
    });
    final badge = ref.watch(unpaidBadgeCountProvider);
    final idx = shell.currentIndex;
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == idx),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.bed_outlined), selectedIcon: Icon(Icons.bed), label: 'Rooms'),
          const NavigationDestination(
              icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Tenants'),
          const NavigationDestination(
              icon: Icon(Icons.currency_rupee_outlined), selectedIcon: Icon(Icons.currency_rupee), label: 'Rent'),
          NavigationDestination(
            icon: Badge(
                isLabelVisible: badge > 0, label: Text('$badge'), child: const Icon(Icons.notifications_outlined)),
            selectedIcon:
                Badge(isLabelVisible: badge > 0, label: Text('$badge'), child: const Icon(Icons.notifications)),
            label: 'Reminders',
          ),
        ],
      ),
    );
  }
}

/// Top bar: title, PG name, sync indicator, settings gear.
class TabAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const TabAppBar({super.key, required this.title});
  final String title;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owner = ref.watch(ownerValueProvider);
    final flavor = ref.watch(flavorProvider);
    return AppBar(
      toolbarHeight: 64,
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title),
        if (owner != null)
          Text('${owner.pgName}${flavor.isProd ? '' : '  ·  ${flavor.label}'}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: Colors.white70)),
      ]),
      actions: [
        const SyncIndicator(),
        IconButton(tooltip: 'Settings', icon: const Icon(Icons.settings), onPressed: () => context.push('/settings')),
      ],
    );
  }
}

class SyncIndicator extends ConsumerWidget {
  const SyncIndicator({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(pendingWritesProvider);
    if (n == 0) return const SizedBox.shrink();
    final msg = '$n change${n == 1 ? '' : 's'} waiting to sync';
    return IconButton(
      tooltip: msg,
      icon: const Icon(Icons.cloud_sync_outlined),
      onPressed: () => showSnack(context, '$msg. They will upload when you\'re back online.'),
    );
  }
}
