import 'package:flutter_test/flutter_test.dart';
import 'package:pg_khata/core/firestore_converters.dart';
import 'package:pg_khata/features/subscription/domain/subscription.dart';

final now = DateTime(2027, 4, 10, 9);

PlanStatus statusOf({bool enabled = true, Entitlement? entitlement, bool known = true}) => PlanStatus.resolve(
      config: SubscriptionConfig(enabled: enabled),
      entitlement: entitlement,
      entitlementKnown: known,
      now: now,
    );

void main() {
  group('Config from Firestore', () {
    test('UT-SB-01 missing document means off', () {
      expect(FsConvert.subscriptionConfigFrom(null).enabled, isFalse);
    });
    test('UT-SB-02 only a real true switches it on', () {
      expect(FsConvert.subscriptionConfigFrom({'subscriptionEnabled': true}).enabled, isTrue);
      expect(FsConvert.subscriptionConfigFrom({'subscriptionEnabled': 'true'}).enabled, isFalse);
      expect(FsConvert.subscriptionConfigFrom(<String, dynamic>{}).enabled, isFalse);
    });
    test('UT-SB-03 the switch alone uses the default limits', () {
      final c = FsConvert.subscriptionConfigFrom({'subscriptionEnabled': true});
      expect(c.plan(PlanId.free).bedLimit, 10);
      expect(c.plan(PlanId.pro).bedLimit, 50);
      expect(c.plan(PlanId.proPlus).bedLimit, 150);
    });
    test('UT-SB-04 limits and prices can be changed; bad values keep the default', () {
      final c = FsConvert.subscriptionConfigFrom({
        'subscriptionEnabled': true,
        'freeBedLimit': 15,
        'proPriceYearly': 1499,
        'proOfferYearly': 0,
        'proPlusPriceYearly': 'abc',
        'proPlusBedLimit': -1,
      });
      expect(c.plan(PlanId.free).bedLimit, 15);
      expect(c.plan(PlanId.pro).priceYearly, 1499);
      expect(c.plan(PlanId.pro).offerYearly, isNull, reason: '0 removes the offer');
      expect(c.plan(PlanId.proPlus).priceYearly, 3999);
      expect(c.plan(PlanId.proPlus).bedLimit, 150);
    });
  });

  group('Which plan applies', () {
    test('UT-SB-05 switch off: no limit, even with no entitlement', () {
      expect(statusOf(enabled: false).bedLimit, isNull);
    });
    test('UT-SB-06 switch on, never bought: Free with 10 beds', () {
      final s = statusOf();
      expect(s.plan?.id, PlanId.free);
      expect(s.bedLimit, 10);
    });
    test('UT-SB-07 valid Pro', () {
      final s = statusOf(entitlement: Entitlement(plan: PlanId.pro, validUntil: DateTime(2028)));
      expect(s.bedLimit, 50);
    });
    test('UT-SB-08 expired Pro falls back to Free', () {
      final s = statusOf(entitlement: Entitlement(plan: PlanId.pro, validUntil: DateTime(2027, 4, 9)));
      expect(s.plan?.id, PlanId.free);
    });
    test('UT-SB-09 plan not loaded yet: never block a possibly paying owner', () {
      final s = statusOf(known: false);
      expect(s.plan, isNull);
      expect(s.bedLimit, isNull);
    });
  });

  group('Bed limit', () {
    test('UT-SB-10 up to the limit is allowed, one more is not', () {
      expect(statusOf().allowsBeds(current: 8, next: 10), isTrue);
      expect(statusOf().allowsBeds(current: 8, next: 11), isFalse);
    });
    test('UT-SB-11 already above the limit: can stay or shrink, cannot grow', () {
      expect(statusOf().allowsBeds(current: 40, next: 40), isTrue);
      expect(statusOf().allowsBeds(current: 40, next: 38), isTrue);
      expect(statusOf().allowsBeds(current: 40, next: 41), isFalse);
    });
    test('UT-SB-12 switch off: any number', () {
      expect(statusOf(enabled: false).allowsBeds(current: 40, next: 400), isTrue);
    });
  });
}
