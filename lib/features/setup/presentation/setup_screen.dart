import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/failures.dart';
import '../../../core/result.dart';
import '../../owner/domain/owner.dart';
import '../../settings/application/settings_controller.dart';

class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});
  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _name = TextEditingController();
  int _day = kDefaultDueDay;
  Map<String, String> _errors = const {};
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final r = ref.read(settingsControllerProvider).completeSetup(_name.text, _day);
    switch (r) {
      case Ok():
        setState(() => _saving = true); // router moves to /rent when the owner doc appears
      case Fail(:final failure):
        setState(() => _errors = failure is ValidationFailure ? failure.fieldErrors : {'pgName': failure.message});
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 40, 22, 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Set up your PG', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('Two quick details and you\'re ready.',
                  style: TextStyle(color: AppColors.muted, fontSize: 16)),
              const SizedBox(height: 28),
              TextField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                maxLength: 80,
                decoration: InputDecoration(
                    labelText: 'PG name', hintText: 'e.g. Sri Sai PG', errorText: _errors['pgName'], counterText: ''),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int>(
                initialValue: _day,
                decoration: InputDecoration(
                  labelText: 'Rent due day',
                  helperText: 'Tenants show "Overdue" after this day each month.',
                  errorText: _errors['dueDay'],
                ),
                items: [for (var d = 1; d <= 28; d++) DropdownMenuItem(value: d, child: Text('$d of every month'))],
                onChanged: (v) => setState(() => _day = v ?? kDefaultDueDay),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Text('Start using PG Khata'),
              ),
            ]),
          ),
        ),
      );
}
