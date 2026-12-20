import '../../../core/money.dart';
import '../../owner/domain/owner.dart';
import '../../rent/domain/tenant_month_status.dart';

class ReminderBuilder {
  const ReminderBuilder();

  static const placeholders = ['name', 'pg_name', 'room', 'month', 'rent', 'due_amount', 'due_date'];

  String build({required String template, required Owner owner, required TenantMonthStatus s}) {
    final values = <String, String>{
      'name': s.tenant.name,
      'pg_name': owner.pgName,
      'room': s.roomLabel,
      'month': s.month.toLongName(),
      // L-6: numbers without ₹; the template writes ₹ itself.
      'rent': formatIndianNumber(s.expected),
      'due_amount': formatIndianNumber(s.due),
      'due_date': s.month.dayOf(owner.rentDueDay).toDisplay(),
    };
    return template.replaceAllMapped(
      RegExp(r'\{(\w+)\}'),
      (m) => values[m[1]] ?? m[0]!, // unknown placeholders kept as typed
    );
  }

  Uri whatsAppUri(String phone10, String text) =>
      Uri.parse('https://wa.me/91$phone10?text=${Uri.encodeComponent(text)}');

  Uri smsUri(String phone10, String text) => Uri.parse('sms:+91$phone10?body=${Uri.encodeComponent(text)}');
}
