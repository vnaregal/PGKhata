import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pg_khata/app/providers.dart';
import 'package:pg_khata/core/clock.dart';
import 'package:pg_khata/core/failures.dart';
import 'package:pg_khata/features/rooms/application/room_controller.dart';
import 'package:pg_khata/features/rooms/application/room_providers.dart';
import 'package:pg_khata/features/rooms/presentation/room_form_sheet.dart';
import 'package:pg_khata/features/subscription/application/subscription_providers.dart';
import 'package:pg_khata/features/subscription/presentation/plan_tile.dart';
import 'package:pg_khata/features/subscription/presentation/plans_screen.dart';

const uid = 'u1';

Future<FakeFirebaseFirestore> seed(
    {Map<String, dynamic>? config, Map<String, dynamic>? entitlement, int beds = 8}) async {
  final db = FakeFirebaseFirestore();
  if (config != null) await db.doc('config/app').set(config);
  if (entitlement != null) await db.doc('entitlements/$uid').set(entitlement);
  await db.doc('owners/$uid/rooms/r1').set({'roomNumber': '101', 'roomKey': '101', 'totalBeds': beds});
  return db;
}

ProviderContainer containerFor(FakeFirebaseFirestore db) {
  final c = ProviderContainer(overrides: [
    firestoreProvider.overrideWithValue(db),
    uidProvider.overrideWithValue(uid),
    clockProvider.overrideWithValue(FixedClock(DateTime(2027, 4, 10, 9))),
  ]);
  c.listen(planStatusProvider, (_, __) {});
  c.listen(roomOccupancyProvider, (_, __) {});
  return c;
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

Future<List<int>> bedsIn(FakeFirebaseFirestore db) async =>
    [for (final d in (await db.collection('owners/$uid/rooms').get()).docs) d['totalBeds'] as int]..sort();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RoomController and the bed limit', () {
    Future<(ProviderContainer, FakeFirebaseFirestore)> start(
        {Map<String, dynamic>? config, Map<String, dynamic>? entitlement, int beds = 8}) async {
      final db = await seed(config: config, entitlement: entitlement, beds: beds);
      final c = containerFor(db);
      addTearDown(c.dispose);
      await settle();
      return (c, db);
    }

    test('CT-SB-01 no config document: adding beyond 10 beds works', () async {
      final (c, db) = await start();
      expect(c.read(roomControllerProvider).addRoom('102', 20).isOk, isTrue);
      await settle();
      expect(await bedsIn(db), [8, 20]);
    });

    test('CT-SB-02 switched on: room over the limit is refused and not saved', () async {
      final (c, db) = await start(config: {'subscriptionEnabled': true});
      final f = c.read(roomControllerProvider).addRoom('102', 3).failureOrNull;
      expect((f! as BusinessRuleFailure).rule, BusinessRule.planBedLimit);
      expect(f.message, contains('10 beds'));
      await settle();
      expect(await bedsIn(db), [8]);
      expect(c.read(roomControllerProvider).addRoom('102', 2).isOk, isTrue);
    });

    test('CT-SB-03 owner with 18 beds keeps them: rename and shrink work, growing does not', () async {
      final (c, _) = await start(config: {'subscriptionEnabled': true}, beds: 18);
      final rooms = c.read(roomControllerProvider);
      expect(rooms.updateRoom('r1', '101A', 18).isOk, isTrue);
      expect(rooms.updateRoom('r1', '101A', 17).isOk, isTrue);
      await settle();
      final f = rooms.updateRoom('r1', '101A', 19).failureOrNull;
      expect((f! as BusinessRuleFailure).rule, BusinessRule.planBedLimit);
    });

    test('CT-SB-04 Pro owner gets 50 beds until the plan ends', () async {
      final (c, db) = await start(config: {
        'subscriptionEnabled': true
      }, entitlement: {
        'plan': 'pro',
        'validUntil': Timestamp.fromDate(DateTime(2028)),
      });
      expect(c.read(roomControllerProvider).addRoom('102', 20).isOk, isTrue);
      await db.doc('entitlements/$uid').update({'validUntil': Timestamp.fromDate(DateTime(2027, 4, 1))});
      await settle();
      expect(c.read(planStatusProvider).bedLimit, 10);
    });

    test('CT-SB-05 flipping the switch in Firebase applies without a restart', () async {
      final (c, db) = await start(config: {'subscriptionEnabled': false});
      expect(c.read(planStatusProvider).bedLimit, isNull);
      await db.doc('config/app').set({'subscriptionEnabled': true});
      await settle();
      expect(c.read(planStatusProvider).bedLimit, 10);
    });
  });

  group('Screens', () {
    Future<void> show(WidgetTester t, Widget child, {Map<String, dynamic>? config, int beds = 8}) async {
      final db = await seed(config: config, beds: beds);
      final c = containerFor(db);
      addTearDown(c.dispose);
      await t.pumpWidget(UncontrolledProviderScope(container: c, child: MaterialApp(home: Scaffold(body: child))));
      await t.pumpAndSettle();
    }

    testWidgets('WT-SB-01 off: settings says free during launch and has nothing to tap', (t) async {
      await show(t, const PlanTile());
      expect(find.text('Free during the launch period'), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('WT-SB-02 on: settings shows the plan and beds used', (t) async {
      await show(t, const PlanTile(), config: {'subscriptionEnabled': true});
      expect(find.text('Free plan'), findsOneWidget);
      expect(find.text('8 of 10 beds used'), findsOneWidget);
    });

    testWidgets('WT-SB-06 on, already above the limit: wording stays sensible', (t) async {
      await show(t, const PlanTile(), config: {'subscriptionEnabled': true}, beds: 18);
      expect(find.text('18 beds · this plan covers up to 10'), findsOneWidget);
    });

    testWidgets('WT-SB-03 plans screen shows prices from Firebase', (t) async {
      await show(t, const PlansScreen(), config: {'subscriptionEnabled': true, 'proPriceYearly': 1499});
      expect(find.text('Current plan'), findsOneWidget);
      expect(find.textContaining('₹1,499 a year'), findsOneWidget);
    });

    testWidgets('WT-SB-04 room form over the limit offers the plans', (t) async {
      await show(t, const RoomFormSheet(), config: {'subscriptionEnabled': true});
      await t.enterText(find.byType(TextField).first, '102');
      await t.enterText(find.byType(TextField).last, '5');
      await t.tap(find.widgetWithText(FilledButton, 'Add room'));
      await t.pumpAndSettle();
      expect(find.text('See plans'), findsOneWidget);
    });

    testWidgets('WT-SB-05 room form with the switch off never mentions plans', (t) async {
      await show(t, const RoomFormSheet());
      expect(find.text('See plans'), findsNothing);
    });
  });
}
