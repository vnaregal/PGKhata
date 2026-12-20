import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:flutter_native_contact_picker/model/contact.dart';

/// FR-TEN-04: system contact picker. Needs no READ_CONTACTS permission.
class PickedContact {
  const PickedContact(this.name, this.phones);
  final String? name;
  final List<String> phones;
}

class ContactPickerService {
  final _picker = FlutterNativeContactPicker();

  Future<PickedContact?> pick() async {
    try {
      final Contact? c = await _picker.selectContact();
      if (c == null) return null;
      return PickedContact(c.fullName, c.phoneNumbers ?? const []);
    } catch (_) {
      return null;
    }
  }
}
