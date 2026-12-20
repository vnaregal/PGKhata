import 'package:meta/meta.dart';

const kDefaultReminderTemplate = 'Hi {name}, this is a reminder from {pg_name}. Your rent of ₹{due_amount} for {month} '
    'is due on {due_date}. Please pay at the earliest. Thank you.';

const kDefaultDueDay = 5;
const kSchemaVersion = 1;

@immutable
class Owner {
  const Owner({
    required this.id,
    required this.phone,
    required this.pgName,
    required this.rentDueDay,
    required this.reminderTemplate,
    this.schemaVersion = kSchemaVersion,
  });

  final String id; // = auth uid
  final String phone; // E.164 "+919845012345"
  final String pgName; // 1..80
  final int rentDueDay; // 1..28
  final String reminderTemplate; // 1..1000
  final int schemaVersion;

  Owner copyWith({String? pgName, int? rentDueDay, String? reminderTemplate}) => Owner(
        id: id,
        phone: phone,
        pgName: pgName ?? this.pgName,
        rentDueDay: rentDueDay ?? this.rentDueDay,
        reminderTemplate: reminderTemplate ?? this.reminderTemplate,
        schemaVersion: schemaVersion,
      );
}

/// Owner document as read from Firestore, plus whether it came from cache.
@immutable
class OwnerSnapshot {
  const OwnerSnapshot({required this.owner, required this.fromCache, this.hasPendingWrites = false});
  final Owner? owner;
  final bool fromCache;
  final bool hasPendingWrites;
}
