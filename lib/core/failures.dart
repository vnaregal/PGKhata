/// Business rules that controllers enforce before writing.
enum BusinessRule {
  roomNotFound('Room not found.'),
  roomFull('This room is full. Choose another room.'),
  roomHasTenants('Tenants stay in this room. Move them out first.'),
  duplicateRoom('This room number already exists.'),
  bedsBelowOccupied('Beds can\'t be fewer than the tenants staying here.'),
  planBedLimit('Your plan\'s bed limit is reached. Upgrade to add more.'),
  tenantNotFound('Tenant not found.'),
  notBilledInMonth('This tenant is not billed for that month.'),
  joinDateHidesPayments('Payments exist before this date. Delete them first.'),
  paymentsAfterMoveOut('There are payments after this date. Delete them first or pick a later date.'),
  paymentNotFound('This payment no longer exists.'),
  notSignedIn('Please log in again.'),
  ownerMissing('Finish setting up your PG first.');

  const BusinessRule(this.message);
  final String message;
}

sealed class AppFailure {
  const AppFailure();
  String get message;
}

class ValidationFailure extends AppFailure {
  const ValidationFailure(this.fieldErrors);
  final Map<String, String> fieldErrors;
  @override
  String get message => fieldErrors.values.first;
}

class BusinessRuleFailure extends AppFailure {
  const BusinessRuleFailure(this.rule, [this.customMessage]);
  final BusinessRule rule;
  final String? customMessage;
  @override
  String get message => customMessage ?? rule.message;
}

class NetworkFailure extends AppFailure {
  const NetworkFailure();
  @override
  String get message => 'No internet. Connect and try again.';
}

class AuthFailure extends AppFailure {
  const AuthFailure(this.code, this.message);
  final String code;
  @override
  final String message;
}

class PermissionFailure extends AppFailure {
  const PermissionFailure();
  @override
  String get message => 'A change couldn\'t be saved. Please check and try again.';
}

class NotFoundFailure extends AppFailure {
  const NotFoundFailure();
  @override
  String get message => 'This item no longer exists.';
}

class QuotaFailure extends AppFailure {
  const QuotaFailure();
  @override
  String get message => 'Service is busy. Try again in a while.';
}

class UnknownFailure extends AppFailure {
  const UnknownFailure(this.error);
  final Object error;
  @override
  String get message => 'Something went wrong. Please try again.';
}
