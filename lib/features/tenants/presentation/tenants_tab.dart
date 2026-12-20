import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../core/widgets/common.dart';
import '../../rooms/application/room_providers.dart';
import '../../shell/presentation/home_shell.dart';
import '../application/tenant_providers.dart';
import 'tenant_form_sheet.dart';

class TenantsTab extends ConsumerStatefulWidget {
  const TenantsTab({super.key});
  @override
  ConsumerState<TenantsTab> createState() => _TenantsTabState();
}

class _TenantsTabState extends ConsumerState<TenantsTab> {
  Timer? _debounce;
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(tenantSearchProvider));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () => ref.read(tenantSearchProvider.notifier).state = v);
  }

  @override
  Widget build(BuildContext context) {
    final tenantsAsync = ref.watch(tenantsProvider);
    final rows = ref.watch(tenantListRowsProvider);
    final active = ref.watch(activeTenantsProvider);
    final past = ref.watch(pastTenantsProvider);
    final hasRooms = (ref.watch(roomsProvider).valueOrNull ?? const []).isNotEmpty;
    final month = ref.watch(currentMonthProvider);

    Widget body;
    if (tenantsAsync.isLoading && !tenantsAsync.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else if (tenantsAsync.hasError && !tenantsAsync.hasValue) {
      body = ErrorState(onRetry: () => ref.invalidate(tenantsProvider));
    } else if (active.isEmpty && past.isEmpty) {
      body = hasRooms
          ? EmptyState(
              icon: '👥',
              text: 'Add your first tenant.',
              action: FilledButton(onPressed: () => showTenantForm(context), child: const Text('Add tenant')),
            )
          : EmptyState(
              icon: '🛏️',
              text: 'Add a room first, then add tenants to it.',
              action: FilledButton(onPressed: () => context.go('/rooms'), child: const Text('Go to Rooms')),
            );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        children: [
          TextField(
            controller: _search,
            onChanged: _onSearch,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search by name, phone or room',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        _onSearch('');
                        setState(() {});
                      }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
            child: Text(
                '${active.length} active tenant${active.length == 1 ? '' : 's'} · status for ${month.toLongName()}',
                style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          ),
          if (rows.isEmpty)
            EmptyState(icon: '🔍', text: active.isEmpty ? 'No active tenants.' : 'No tenant matches your search.')
          else
            Card(
              child: Column(children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  InkWell(
                    onTap: () => context.go('/tenants/${rows[i].tenant.id}'),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        Avatar(rows[i].tenant.name,
                            tone: rows[i].status == null
                                ? PillTone.neutral
                                : rows[i].status!.due > 0
                                    ? PillTone.red
                                    : PillTone.green),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(rows[i].tenant.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                            const SizedBox(height: 2),
                            Text(
                                'Room ${rows[i].roomLabel} · ${formatRupees(ref.read(rentCalculatorProvider).rentFor(rows[i].tenant, month))}/month',
                                style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                          ]),
                        ),
                        const SizedBox(width: 8),
                        StatusChip(rows[i].status),
                      ]),
                    ),
                  ),
                ],
              ]),
            ),
          if (past.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: () => context.go('/tenants/past'),
                icon: const Icon(Icons.history),
                label: Text('Past tenants (${past.length})'),
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: const TabAppBar(title: 'Tenants'),
      floatingActionButton: hasRooms
          ? FloatingActionButton.extended(
              heroTag: 'fab-tenants',
              onPressed: () => showTenantForm(context),
              icon: const Icon(Icons.add),
              label: const Text('Add tenant'),
              backgroundColor: AppColors.brand,
              foregroundColor: Colors.white,
            )
          : null,
      body: body,
    );
  }
}
