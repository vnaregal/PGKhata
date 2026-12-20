import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/date_only.dart';
import '../../../core/failures.dart';
import '../../../core/natural_sort.dart';
import '../../../core/phone.dart';
import '../../../core/result.dart';
import '../../../core/widgets/common.dart';
import '../../rooms/application/room_providers.dart';
import '../../rooms/domain/room.dart';
import '../application/tenant_controller.dart';
import '../application/tenant_providers.dart';
import '../data/contact_picker.dart';

/// Add (tenantId == null) or edit a tenant.
Future<void> showTenantForm(BuildContext context, {String? tenantId, String? presetRoomId}) =>
    showAppSheet<void>(context, (_) => TenantFormSheet(tenantId: tenantId, presetRoomId: presetRoomId));

class TenantFormSheet extends ConsumerStatefulWidget {
  const TenantFormSheet({super.key, this.tenantId, this.presetRoomId});
  final String? tenantId;
  final String? presetRoomId;
  @override
  ConsumerState<TenantFormSheet> createState() => _TenantFormSheetState();
}

class _TenantFormSheetState extends ConsumerState<TenantFormSheet> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _rent = TextEditingController();
  late DateOnly _joining;
  String? _roomId;
  bool _settled = true;
  bool _fromContacts = false;
  bool _saving = false;
  Map<String, String> _errors = const {};

  bool get _editing => widget.tenantId != null;

  @override
  void initState() {
    super.initState();
    _joining = ref.read(todayProvider);
    _roomId = widget.presetRoomId;
    if (_editing) {
      final t = ref.read(tenantByIdProvider(widget.tenantId!));
      if (t != null) {
        _name.text = t.name;
        _phone.text = t.phone;
        _rent.text = '${ref.read(rentCalculatorProvider).rentFor(t, ref.read(currentMonthProvider))}';
        _joining = t.joiningDate;
        _roomId = t.roomId;
      }
    }
    _phone.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _rent.dispose();
    super.dispose();
  }

  Future<void> _pickContact() async {
    final c = await ContactPickerService().pick();
    if (c == null || !mounted) return;
    final phones = c.phones.map(normalizeIndianMobile).whereType<String>().toSet().toList();
    if (phones.isEmpty) {
      showSnack(context, 'This contact\'s number isn\'t a 10-digit Indian mobile.');
      return;
    }
    var chosen = phones.first;
    if (phones.length > 1) {
      final pick = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final p in phones) ListTile(title: Text(formatIndianMobile(p)), onTap: () => Navigator.pop(c, p)),
          ]),
        ),
      );
      if (pick == null) return;
      chosen = pick;
    }
    setState(() {
      _phone.text = chosen;
      if (_name.text.trim().isEmpty && (c.name ?? '').trim().isNotEmpty) _name.text = c.name!.trim();
      _fromContacts = true;
    });
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final d = await showDatePicker(
      context: context,
      initialDate: _joining.toDateTime(),
      firstDate: DateTime(today.year - 10, today.month),
      lastDate: today.addDays(31).toDateTime(),
      helpText: 'Joining date',
    );
    if (d != null) setState(() => _joining = DateOnly.fromDateTime(d));
  }

  Future<void> _save() async {
    if (_saving) return;
    final form = TenantForm(
      name: _name.text,
      phone: _phone.text,
      rent: _rent.text,
      joiningDate: _joining,
      roomId: _roomId,
      earlierMonthsSettled: _settled,
      fromContacts: _fromContacts,
    );
    final c = ref.read(tenantControllerProvider);
    setState(() => _saving = true);
    final Result<String> r = _editing ? await c.updateTenant(widget.tenantId!, form) : c.addTenant(form);
    if (!mounted) return;
    setState(() => _saving = false);
    switch (r) {
      case Ok(:final value):
        Navigator.pop(context);
        showSnack(context, _editing ? value : '${form.name.trim()} added');
      case Fail(:final failure):
        setState(() => _errors = failure is ValidationFailure ? failure.fieldErrors : {'form': failure.message});
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(currentMonthProvider);
    final occ = ref.watch(roomOccupancyProvider).valueOrNull ?? const <RoomOccupancy>[];
    final tenant = _editing ? ref.watch(tenantByIdProvider(widget.tenantId!)) : null;
    final rooms = occ.where((o) => o.vacant > 0 || o.room.id == tenant?.roomId).toList()
      ..sort((a, b) => compareNatural(a.room.roomNumber, b.room.roomNumber));
    if (_roomId != null && !rooms.any((o) => o.room.id == _roomId)) _roomId = null;
    final normalized = normalizeIndianMobile(_phone.text);
    final dup = normalized == null
        ? null
        : ref.watch(duplicateActivePhoneProvider((phone: normalized, excludeId: widget.tenantId)));
    final dupRoom = dup == null ? null : roomLabelFor(dup, ref.watch(roomsByIdProvider));
    final showSettled = !_editing && _joining.monthKey < current;

    return SheetScaffold(
      title: _editing ? 'Edit tenant' : 'Add tenant',
      children: [
        TextField(
          controller: _name,
          autofocus: !_editing,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          inputFormatters: [LengthLimitingTextInputFormatter(80)],
          decoration: InputDecoration(labelText: 'Name', errorText: _errors['name']),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+ \-]')),
            LengthLimitingTextInputFormatter(16)
          ],
          decoration: InputDecoration(
            labelText: 'Mobile number',
            prefixText: '+91  ',
            errorText: _errors['phone'],
            helperText:
                dup == null ? null : 'This number already belongs to ${dup.name} (room $dupRoom). You can still save.',
            helperMaxLines: 2,
            helperStyle: const TextStyle(color: AppColors.amber),
            suffixIcon:
                IconButton(tooltip: 'Pick from contacts', icon: const Icon(Icons.contacts), onPressed: _pickContact),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _rent,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
          decoration: InputDecoration(
            labelText: 'Monthly rent',
            prefixText: 'â‚¹ ',
            errorText: _errors['rent'],
            helperText: _editing ? 'Changes apply from this month onward.' : null,
          ),
        ),
        const SizedBox(height: 14),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(10),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: 'Joining date',
              errorText: _errors['joiningDate'],
              suffixIcon: const Icon(Icons.calendar_today),
            ),
            child: Text(_joining.toDisplay(), style: const TextStyle(fontSize: 16)),
          ),
        ),
        if (showSettled) ...[
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _settled,
            onChanged: (v) => setState(() => _settled = v),
            title: const Text('Rent for earlier months is already settled'),
            subtitle: Text(_settled
                ? 'Rent is counted from ${current.toLongName()}.'
                : 'Months from ${_joining.monthKey.toLongName()} will show as dues.'),
          ),
        ],
        const SizedBox(height: 14),
        if (rooms.isEmpty)
          const Text('No vacant beds. Add a room first.', style: TextStyle(color: AppColors.red))
        else
          DropdownButtonFormField<String>(
            initialValue: _roomId,
            isExpanded: true,
            decoration: InputDecoration(labelText: 'Room', errorText: _errors['roomId']),
            items: [
              for (final o in rooms)
                DropdownMenuItem(
                  value: o.room.id,
                  child: Text(o.room.id == tenant?.roomId
                      ? 'Room ${o.room.roomNumber} Â· current room'
                      : 'Room ${o.room.roomNumber} Â· ${o.vacant} bed${o.vacant == 1 ? '' : 's'} free'),
                ),
            ],
            onChanged: (v) => setState(() => _roomId = v),
          ),
        if (_errors['form'] != null) ...[
          const SizedBox(height: 10),
          Text(_errors['form']!, style: const TextStyle(color: AppColors.red)),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _saving || rooms.isEmpty ? null : _save,
          child: Text(_editing ? 'Save' : 'Add tenant'),
        ),
      ],
    );
  }
}
