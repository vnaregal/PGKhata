import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/date_only.dart';
import '../../../core/failures.dart';
import '../../../core/result.dart';
import '../../../core/widgets/common.dart';
import '../../rooms/application/room_providers.dart';
import '../application/tenant_controller.dart';
import '../application/tenant_providers.dart';

Future<void> showMoveOutSheet(BuildContext context, String tenantId) =>
    showAppSheet<void>(context, (_) => MoveOutSheet(tenantId: tenantId));

class MoveOutSheet extends ConsumerStatefulWidget {
  const MoveOutSheet({super.key, required this.tenantId});
  final String tenantId;
  @override
  ConsumerState<MoveOutSheet> createState() => _MoveOutSheetState();
}

class _MoveOutSheetState extends ConsumerState<MoveOutSheet> {
  late DateOnly _date;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _date = ref.read(todayProvider);
  }

  Future<void> _pick(DateOnly joining) async {
    final today = ref.read(todayProvider);
    final d = await showDatePicker(
      context: context,
      initialDate: _date.toDateTime(),
      firstDate: joining.toDateTime(),
      lastDate: today.toDateTime(),
      helpText: 'Move-out date',
    );
    if (d != null) setState(() => _date = DateOnly.fromDateTime(d));
  }

  Future<void> _confirm(String name) async {
    setState(() => _saving = true);
    final r = await ref.read(tenantControllerProvider).moveOut(widget.tenantId, _date);
    if (!mounted) return;
    setState(() => _saving = false);
    switch (r) {
      case Ok():
        final router = GoRouter.of(context);
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        router.go('/tenants');
        messenger.showSnackBar(SnackBar(content: Text('$name moved out. Bed is now vacant.')));
      case Fail(:final failure):
        setState(() => _error = failure is ValidationFailure ? failure.message : failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(tenantByIdProvider(widget.tenantId));
    if (t == null) return const SizedBox(height: 120);
    final room = ref.watch(roomsByIdProvider)[t.roomId]?.roomNumber ?? '';
    return SheetScaffold(
      title: 'Move out ${t.name}?',
      lead: 'The bed in room $room becomes vacant. Payment history is kept under Past tenants. '
          'The move-out month is billed in full.',
      children: [
        InkWell(
          onTap: () => _pick(t.joiningDate),
          borderRadius: BorderRadius.circular(10),
          child: InputDecorator(
            decoration: InputDecoration(
                labelText: 'Move-out date',
                errorText: _error,
                errorMaxLines: 3,
                suffixIcon: const Icon(Icons.calendar_today)),
            child: Text(_date.toDisplay(), style: const TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.red),
          onPressed: _saving ? null : () => _confirm(t.name),
          child: const Text('Mark as moved out'),
        ),
      ],
    );
  }
}
