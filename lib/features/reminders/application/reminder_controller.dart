import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../owner/domain/owner.dart';
import '../../rent/domain/tenant_month_status.dart';

enum ReminderSource { rent, reminders, tenantDetail }

enum ReminderOutcome { openedWhatsApp, openedSms, whatsAppMissing, failed }

final reminderControllerProvider = Provider((ref) => ReminderController(ref));

class ReminderController {
  ReminderController(this._ref);
  final Ref _ref;

  String? messageFor(TenantMonthStatus s, {Owner? owner}) {
    final o = owner ?? _ref.read(ownerValueProvider);
    if (o == null) return null;
    return _ref.read(reminderBuilderProvider).build(template: o.reminderTemplate, owner: o, s: s);
  }

  Future<ReminderOutcome> send(TenantMonthStatus s, ReminderSource src) async {
    final uid = _ref.read(uidProvider);
    final text = messageFor(s);
    if (uid == null || text == null) return ReminderOutcome.failed;
    final builder = _ref.read(reminderBuilderProvider);
    final ok = await _ref.read(messageLauncherProvider).openWhatsApp(builder.whatsAppUri(s.tenant.phone, text));
    if (ok) {
      _ref.read(tenantRepositoryProvider).setReminded(uid, s.tenant.id, _ref.read(clockProvider).now());
      _ref
          .read(analyticsProvider)
          .log('reminder_opened', {'channel': 'whatsapp', 'source': _sourceName(src), 'overdue': s.overdueDays > 0});
      return ReminderOutcome.openedWhatsApp;
    }
    _ref.read(analyticsProvider).log('sms_fallback_offered');
    return ReminderOutcome.whatsAppMissing;
  }

  Future<ReminderOutcome> sendSms(TenantMonthStatus s, ReminderSource src) async {
    final uid = _ref.read(uidProvider);
    final text = messageFor(s);
    if (uid == null || text == null) return ReminderOutcome.failed;
    final ok = await _ref
        .read(messageLauncherProvider)
        .openSms(_ref.read(reminderBuilderProvider).smsUri(s.tenant.phone, text));
    if (!ok) return ReminderOutcome.failed;
    _ref.read(tenantRepositoryProvider).setReminded(uid, s.tenant.id, _ref.read(clockProvider).now());
    _ref
        .read(analyticsProvider)
        .log('reminder_opened', {'channel': 'sms', 'source': _sourceName(src), 'overdue': s.overdueDays > 0});
    return ReminderOutcome.openedSms;
  }

  static String _sourceName(ReminderSource s) => switch (s) {
        ReminderSource.rent => 'rent',
        ReminderSource.reminders => 'reminders',
        ReminderSource.tenantDetail => 'tenant_detail',
      };
}
