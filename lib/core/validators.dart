import 'date_only.dart';
import 'money.dart';
import 'phone.dart';

/// Field validators from LLD 7.6. Each returns null when valid, else an English message.
class Validators {
  Validators._();

  static String? loginMobile(String raw) =>
      normalizeIndianMobile(raw) == null ? 'Enter a valid 10-digit Indian mobile number.' : null;

  static String? otp(String code) => RegExp(r'^\d{6}$').hasMatch(code) ? null : 'Enter all 6 digits.';

  static String? pgName(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return 'Please enter your PG name.';
    if (s.length > 80) return 'Keep it under 80 letters.';
    return null;
  }

  static String? dueDay(int? d) => (d == null || d < 1 || d > 28) ? 'Choose a day from 1 to 28.' : null;

  static String? reminderTemplate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return 'Message cannot be empty.';
    if (s.length > 1000) return 'Keep it under 1000 letters.';
    return null;
  }

  static final _roomRe = RegExp(r'^[A-Za-z0-9 /-]+$');

  static String? roomNumber(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return 'Room number is required.';
    if (s.length > 10) return 'Keep the room number to 10 characters.';
    if (!_roomRe.hasMatch(s)) return 'Use letters, numbers, - or / only.';
    return null;
  }

  static String? totalBeds(int? beds) =>
      (beds == null || beds < 1 || beds > 20) ? 'Beds must be between 1 and 20.' : null;

  static String cleanName(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');

  static String? tenantName(String raw) {
    final s = cleanName(raw);
    if (s.isEmpty) return 'Name is required.';
    if (s.length > 80) return 'Keep the name under 80 letters.';
    return null;
  }

  static String? tenantPhone(String raw) =>
      normalizeIndianMobile(raw) == null ? 'Enter a 10-digit Indian mobile number.' : null;

  static String? rent(String raw) {
    final v = parseRupees(raw);
    if (v == null || v <= 0) return 'Rent must be more than ₹0.';
    if (v > 1000000) return 'Rent looks too high.';
    return null;
  }

  static String? joiningDate(DateOnly? d, DateOnly today) {
    if (d == null) return 'Choose the joining date.';
    if (d > today.addDays(31)) return 'Joining date can\'t be more than a month ahead.';
    if (d < DateOnly(today.year - 10, today.month, today.day > 28 ? 28 : today.day)) {
      return 'Joining date is too far in the past.';
    }
    return null;
  }

  static String? paymentAmount(String raw) {
    final v = parseRupees(raw);
    if (v == null || v <= 0) return 'Enter an amount more than ₹0.';
    if (v > 1000000) return 'Amount looks too high.';
    return null;
  }

  static String? paymentDate(DateOnly? d, DateOnly today) {
    if (d == null) return 'Choose the payment date.';
    if (d > today) return 'Payment date can\'t be in the future.';
    return null;
  }

  static String? note(String raw) => raw.length > 200 ? 'Keep the note under 200 letters.' : null;

  static String? moveOutDate(DateOnly? d, DateOnly joining, DateOnly today) {
    if (d == null || d < joining || d > today) {
      return 'Move-out date must be between joining date and today.';
    }
    return null;
  }
}
