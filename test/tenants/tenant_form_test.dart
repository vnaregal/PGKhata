import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pg_khata/app/providers.dart';
import 'package:pg_khata/core/clock.dart';
import 'package:pg_khata/features/tenants/presentation/tenant_form_sheet.dart';

void main() {
  testWidgets('WT-TF-01 add tenant shows the rupee sign and a clean room label', (t) async {
    final db = FakeFirebaseFirestore();
    await db.doc('owners/u1/rooms/r1').set({'roomNumber': '101', 'roomKey': '101', 'totalBeds': 3});
    await t.pumpWidget(ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        uidProvider.overrideWithValue('u1'),
        clockProvider.overrideWithValue(FixedClock(DateTime(2027, 4, 10, 9))),
      ],
      child: const MaterialApp(home: Scaffold(body: TenantFormSheet())),
    ));
    await t.pumpAndSettle();

    final rent = find.widgetWithText(TextField, 'Monthly rent');
    await t.enterText(rent, '6500');
    await t.pumpAndSettle();
    expect(find.descendant(of: rent, matching: find.text('\u20B9 ')), findsOneWidget);

    await t.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pumpAndSettle();
    expect(find.text('Room 101 \u00B7 3 beds free'), findsWidgets);
  });
}
