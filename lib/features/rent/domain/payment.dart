import 'package:meta/meta.dart';

import '../../../core/date_only.dart';
import '../../../core/month_key.dart';

enum PaymentMode {
  cash('Cash'),
  upi('UPI'),
  bank('Bank'),
  other('Other');

  const PaymentMode(this.label);
  final String label;

  String get firestoreValue => name;
  static PaymentMode fromFirestore(String v) =>
      values.firstWhere((m) => m.name == v, orElse: () => throw FormatException('mode $v'));
}

@immutable
class Payment {
  const Payment({
    required this.id,
    required this.tenantId,
    required this.month,
    required this.amount,
    required this.paidOn,
    required this.mode,
    this.note = '',
    this.hasPendingWrites = false,
  });

  final String id;
  final String tenantId;
  final MonthKey month; // month the rent is FOR (D-6)
  final int amount; // 1..10,00,000
  final DateOnly paidOn;
  final PaymentMode mode;
  final String note; // 0..200
  final bool hasPendingWrites;

  Payment copyWith({int? amount, DateOnly? paidOn, PaymentMode? mode, String? note}) => Payment(
        id: id,
        tenantId: tenantId,
        month: month,
        amount: amount ?? this.amount,
        paidOn: paidOn ?? this.paidOn,
        mode: mode ?? this.mode,
        note: note ?? this.note,
      );
}

@immutable
class PaymentDraft {
  const PaymentDraft({
    required this.tenantId,
    required this.month,
    required this.amount,
    required this.paidOn,
    required this.mode,
    this.note = '',
  });
  final String tenantId;
  final MonthKey month;
  final int amount;
  final DateOnly paidOn;
  final PaymentMode mode;
  final String note;
}
