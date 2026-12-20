class FsPaths {
  FsPaths._();
  static String owner(String uid) => 'owners/$uid';
  static String rooms(String uid) => 'owners/$uid/rooms';
  static String tenants(String uid) => 'owners/$uid/tenants';
  static String payments(String uid) => 'owners/$uid/payments';
}
