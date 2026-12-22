import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/date_only.dart';
import '../../../core/failures.dart';
import '../../../core/phone.dart';
import '../../../core/result.dart';
import '../../../core/widgets/common.dart';
import '../../owner/domain/owner.dart';
import '../../rent/application/rent_providers.dart';
import '../../rent/domain/tenant_month_status.dart';
import '../../subscription/presentation/plan_tile.dart';
import '../../tenants/domain/tenant.dart';
import '../application/settings_controller.dart';
import 'delete_account_flow.dart';

/// Hosted privacy policy (set before Play release).
const kPrivacyPolicyUrl = 'https://example.com/pg-khata/privacy';

final _packageInfoProvider = FutureProvider((ref) => PackageInfo.fromPlatform());

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _name = TextEditingController();
  final _template = TextEditingController();
  int _day = kDefaultDueDay;
  Owner? _loaded;
  Map<String, String> _errors = const {};

  @override
  void initState() {
    super.initState();
    _load(ref.read(ownerValueProvider));
    _template.addListener(() => setState(() {}));
    _name.addListener(() => setState(() {}));
  }

  void _load(Owner? o) {
    if (o == null) return;
    _loaded = o;
    _name.text = o.pgName;
    _template.text = o.reminderTemplate;
    _day = o.rentDueDay;
  }

  @override
  void dispose() {
    _name.dispose();
    _template.dispose();
    super.dispose();
  }

  bool get _dirty {
    final o = _loaded;
    if (o == null) return false;
    return _name.text.trim() != o.pgName || _template.text.trim() != o.reminderTemplate || _day != o.rentDueDay;
  }

  void _save() {
    final r = ref.read(settingsControllerProvider).save(pgName: _name.text, dueDay: _day, template: _template.text);
    switch (r) {
      case Ok():
        setState(() {
          _errors = const {};
          _loaded = ref
              .read(ownerValueProvider)
              ?.copyWith(pgName: _name.text.trim(), rentDueDay: _day, reminderTemplate: _template.text.trim());
        });
        showSnack(context, 'Settings saved');
      case Fail(:final failure):
        setState(() => _errors = failure is ValidationFailure ? failure.fieldErrors : {'pgName': failure.message});
    }
  }

  Future<void> _logout() async {
    final c = ref.read(settingsControllerProvider);
    final pending = ref.read(pendingWritesProvider);
    final synced = await c.waitForSync();
    if (!mounted) return;
    if (!synced) {
      final go = await confirmSheet(context,
          title: 'Changes not synced',
          message:
              '$pending change${pending == 1 ? ' is' : 's are'} not synced yet. If you log out now they will be lost.',
          confirmLabel: 'Log out anyway');
      if (!go) return;
    }
    await c.logout(hadPending: !synced);
  }

  /// Preview with the first unpaid tenant, or a sample tenant.
  String _preview(Owner owner) {
    final rows = ref.watch(reminderRowsProvider);
    final month = ref.watch(currentMonthProvider);
    final today = ref.watch(todayProvider);
    final previewOwner =
        owner.copyWith(pgName: _name.text.trim().isEmpty ? owner.pgName : _name.text.trim(), rentDueDay: _day);
    final TenantMonthStatus s = rows.isNotEmpty
        ? rows.first
        : ref.read(rentCalculatorProvider).status(
              Tenant(
                id: 'sample',
                name: 'Ravi Kumar',
                phone: '9845012345',
                roomId: 'sample',
                rentAmount: 7500,
                rentHistory: [RentChange(amount: 7500, effectiveFrom: month)],
                joiningDate: month.firstDay,
                billingFrom: month,
                status: TenantStatus.active,
              ),
              month,
              const [],
              dueDay: _day,
              today: today,
              roomLabel: '101',
            );
    return ref.read(reminderBuilderProvider).build(template: _template.text, owner: previewOwner, s: s);
  }

  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(ownerValueProvider);
    if (_loaded == null && owner != null) _load(owner);
    final flavor = ref.watch(flavorProvider);
    final info = ref.watch(_packageInfoProvider).valueOrNull;
    final user = ref.watch(authStateProvider).valueOrNull;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await confirmSheet(context,
            title: 'Discard changes?', message: 'Your changes are not saved.', confirmLabel: 'Discard');
        if (discard && context.mounted) {
          setState(() => _load(_loaded));
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: owner == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
                children: [
                  const SectionTitle('PG'),
                  TextField(
                    controller: _name,
                    maxLength: 80,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: 'PG name', errorText: _errors['pgName'], counterText: ''),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: _day,
                    decoration: const InputDecoration(labelText: 'Rent due day'),
                    items: [for (var d = 1; d <= 28; d++) DropdownMenuItem(value: d, child: Text('$d of every month'))],
                    onChanged: (v) => setState(() => _day = v ?? _day),
                  ),
                  const SectionTitle('Reminder message'),
                  TextField(
                    controller: _template,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: 1000,
                    decoration: InputDecoration(
                      errorText: _errors['template'],
                      helperText: '{name} {pg_name} {room} {month} {rent} {due_amount} {due_date}. '
                          'You can write it in Kannada or Hindi.',
                      helperMaxLines: 3,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() => _template.text = kDefaultReminderTemplate),
                      child: const Text('Restore default message'),
                    ),
                  ),
                  const Text('Preview',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.muted)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFE7FFDB), borderRadius: BorderRadius.circular(10)),
                    child: Text(_preview(owner), style: const TextStyle(fontSize: 14, height: 1.45)),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _dirty ? _save : null, child: const Text('Save settings')),
                  const SectionTitle('Plan'),
                  const Card(child: PlanTile()),
                  const SectionTitle('Account'),
                  Card(
                    child: Column(children: [
                      KeyValueRow('Logged in as', formatIndianMobile(user?.phoneNumber ?? owner.phone)),
                      const Divider(height: 1),
                      ListTile(leading: const Icon(Icons.logout), title: const Text('Log out'), onTap: _logout),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.delete_forever, color: AppColors.red),
                        title: const Text('Delete my account and data', style: TextStyle(color: AppColors.red)),
                        onTap: () => startDeleteAccount(context, ref),
                      ),
                    ]),
                  ),
                  const SectionTitle('About'),
                  Card(
                    child: Column(children: [
                      ListTile(
                        leading: const Icon(Icons.privacy_tip_outlined),
                        title: const Text('Privacy policy'),
                        onTap: () => ref.read(messageLauncherProvider).openUrl(Uri.parse(kPrivacyPolicyUrl)),
                      ),
                      const Divider(height: 1),
                      KeyValueRow('Version',
                          '${info?.version ?? ''} (${info?.buildNumber ?? ''})${flavor.isProd ? '' : ' · ${flavor.label}'}'),
                      const Divider(height: 1),
                      KeyValueRow('Today', DateOnly.fromDateTime(DateTime.now()).toDisplay()),
                    ]),
                  ),
                ],
              ),
      ),
    );
  }
}
