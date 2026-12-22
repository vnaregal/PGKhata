import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/failures.dart';
import '../../../core/result.dart';
import '../../../core/widgets/common.dart';
import '../application/room_controller.dart';
import '../application/room_providers.dart';

/// Add (roomId == null) or edit a room.
Future<void> showRoomForm(BuildContext context, {String? roomId}) =>
    showAppSheet<void>(context, (_) => RoomFormSheet(roomId: roomId));

class RoomFormSheet extends ConsumerStatefulWidget {
  const RoomFormSheet({super.key, this.roomId});
  final String? roomId;
  @override
  ConsumerState<RoomFormSheet> createState() => _RoomFormSheetState();
}

class _RoomFormSheetState extends ConsumerState<RoomFormSheet> {
  late final TextEditingController _number;
  late final TextEditingController _beds;
  Map<String, String> _errors = const {};
  bool _planLimitHit = false;

  @override
  void initState() {
    super.initState();
    final occ = widget.roomId == null ? null : ref.read(roomOccupancyByIdProvider(widget.roomId!));
    _number = TextEditingController(text: occ?.room.roomNumber ?? '');
    _beds = TextEditingController(text: '${occ?.room.totalBeds ?? 2}');
  }

  @override
  void dispose() {
    _number.dispose();
    _beds.dispose();
    super.dispose();
  }

  void _save() {
    final c = ref.read(roomControllerProvider);
    final beds = int.tryParse(_beds.text.trim());
    final number = _number.text.trim();
    final Result<Object?> r =
        widget.roomId == null ? c.addRoom(number, beds) : c.updateRoom(widget.roomId!, number, beds);
    switch (r) {
      case Ok():
        Navigator.pop(context);
        showSnack(context, widget.roomId == null ? 'Room $number added' : 'Room updated');
      case Fail(:final failure):
        setState(() {
          _planLimitHit = failure is BusinessRuleFailure && failure.rule == BusinessRule.planBedLimit;
          _errors = switch (failure) {
            ValidationFailure(:final fieldErrors) => fieldErrors,
            _ => {_planLimitHit ? 'totalBeds' : 'roomNumber': failure.message},
          };
        });
    }
  }

  void _openPlans() {
    final router = GoRouter.of(context);
    Navigator.pop(context);
    router.push('/plans');
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.roomId != null;
    final occ = editing ? ref.watch(roomOccupancyByIdProvider(widget.roomId!)) : null;
    return SheetScaffold(
      title: editing ? 'Edit room' : 'Add room',
      lead: editing ? null : 'Vacant beds are calculated automatically from tenants.',
      children: [
        TextField(
          controller: _number,
          autofocus: !editing,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.next,
          inputFormatters: [LengthLimitingTextInputFormatter(10)],
          decoration:
              InputDecoration(labelText: 'Room number', hintText: 'e.g. 101 or G-2', errorText: _errors['roomNumber']),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _beds,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
            labelText: 'Total beds',
            errorText: _errors['totalBeds'],
            errorMaxLines: 3,
            helperText: occ != null && occ.occupied > 0
                ? '${occ.occupied} tenant${occ.occupied == 1 ? '' : 's'} stay here, so beds can\'t go below ${occ.occupied}.'
                : '1 to 20 beds',
            helperMaxLines: 2,
          ),
        ),
        const SizedBox(height: 20),
        if (_planLimitHit) ...[
          OutlinedButton(onPressed: _openPlans, child: const Text('See plans')),
          const SizedBox(height: 10),
        ],
        FilledButton(onPressed: _save, child: Text(editing ? 'Save' : 'Add room')),
        if (editing) ...[
          const SizedBox(height: 4),
          const Text('Renaming a room keeps its tenants.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.muted)),
        ],
      ],
    );
  }
}
