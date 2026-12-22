// Security rules tests (LLD 18.4). Run inside the emulator:
//   firebase emulators:exec --only firestore "npm --prefix rules-tests test"
import { after, before, beforeEach, describe, it } from 'node:test';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  deleteDoc,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
} from 'firebase/firestore';

const here = dirname(fileURLToPath(import.meta.url));
const A = 'ownerA';
const B = 'ownerB';
const PHONE_A = '+919845012345';

let env;

const ownerDoc = (over = {}) => ({
  phone: PHONE_A,
  pgName: 'Sri Sai PG',
  rentDueDay: 5,
  reminderTemplate: 'Hi {name}',
  schemaVersion: 1,
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...over,
});
const roomDoc = (over = {}) => ({
  roomNumber: 'G-2',
  roomKey: 'g-2',
  totalBeds: 3,
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...over,
});
const tenantDoc = (over = {}) => ({
  name: 'Ravi Kumar',
  phone: '9845012345',
  roomId: 'room1',
  rentAmount: 7500,
  rentHistory: [{ amount: 7500, effectiveFrom: '2026-12' }],
  joiningDate: '2026-12-03',
  billingFrom: '2026-12',
  status: 'active',
  moveOutDate: null,
  lastRoomNumber: null,
  lastRemindedAt: null,
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...over,
});
const paymentDoc = (over = {}) => ({
  tenantId: 'tenant1',
  month: '2026-12',
  amount: 7500,
  paidOn: '2026-12-04',
  mode: 'upi',
  note: '',
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...over,
});

const dbA = () => env.authenticatedContext(A, { phone_number: PHONE_A }).firestore();
const dbB = () => env.authenticatedContext(B, { phone_number: '+919900000000' }).firestore();

async function seedA() {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, `owners/${A}`), ownerDoc());
    await setDoc(doc(db, `owners/${A}/rooms/room1`), roomDoc());
    await setDoc(doc(db, `owners/${A}/tenants/tenant1`), tenantDoc());
    await setDoc(doc(db, `owners/${A}/payments/pay1`), paymentDoc());
  });
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-pg-khata',
    firestore: { rules: readFileSync(join(here, '..', 'firestore.rules'), 'utf8') },
  });
});
beforeEach(async () => env.clearFirestore());
after(async () => env?.cleanup());

describe('ownership', () => {
  it('RT-01 owner reads and writes own docs', async () => {
    const db = dbA();
    await assertSucceeds(setDoc(doc(db, `owners/${A}`), ownerDoc()));
    await assertSucceeds(setDoc(doc(db, `owners/${A}/rooms/r1`), roomDoc()));
    await assertSucceeds(setDoc(doc(db, `owners/${A}/tenants/t1`), tenantDoc()));
    await assertSucceeds(setDoc(doc(db, `owners/${A}/payments/p1`), paymentDoc()));
    await assertSucceeds(getDoc(doc(db, `owners/${A}/payments/p1`)));
  });

  it('RT-02 another owner cannot read or write', async () => {
    await seedA();
    const db = dbB();
    for (const p of ['', '/rooms/room1', '/tenants/tenant1', '/payments/pay1']) {
      await assertFails(getDoc(doc(db, `owners/${A}${p}`)));
    }
    await assertFails(setDoc(doc(db, `owners/${A}/rooms/x`), roomDoc()));
    await assertFails(deleteDoc(doc(db, `owners/${A}/payments/pay1`)));
  });

  it('RT-03 unauthenticated read denied', async () => {
    await seedA();
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), `owners/${A}`)));
  });

  it('RT-13 other paths denied', async () => {
    await assertFails(setDoc(doc(dbA(), 'other/x'), { a: 1 }));
  });
});

describe('owner doc', () => {
  it('RT-04 phone must match the signed-in number', async () => {
    await assertFails(setDoc(doc(dbA(), `owners/${A}`), ownerDoc({ phone: '+919999999999' })));
  });
  it('RT-05 phone and createdAt are immutable', async () => {
    await seedA();
    await assertFails(updateDoc(doc(dbA(), `owners/${A}`), { phone: '+919999999999', updatedAt: serverTimestamp() }));
    await assertFails(
      updateDoc(doc(dbA(), `owners/${A}`), { createdAt: Timestamp.fromMillis(0), updatedAt: serverTimestamp() }),
    );
    await assertSucceeds(updateDoc(doc(dbA(), `owners/${A}`), { pgName: 'New', updatedAt: serverTimestamp() }));
  });
  it('rejects due day 29', async () => {
    await assertFails(setDoc(doc(dbA(), `owners/${A}`), ownerDoc({ rentDueDay: 29 })));
  });
});

describe('validation', () => {
  it('RT-06 bad rooms', async () => {
    const db = dbA();
    await assertFails(setDoc(doc(db, `owners/${A}/rooms/r`), roomDoc({ totalBeds: 0 })));
    await assertFails(setDoc(doc(db, `owners/${A}/rooms/r`), roomDoc({ totalBeds: 21 })));
    await assertFails(setDoc(doc(db, `owners/${A}/rooms/r`), roomDoc({ extra: true })));
    await assertFails(setDoc(doc(db, `owners/${A}/rooms/r`), roomDoc({ roomKey: 'G-2' })));
  });
  it('RT-07 bad tenants', async () => {
    const db = dbA();
    await assertFails(setDoc(doc(db, `owners/${A}/tenants/t`), tenantDoc({ phone: '12345' })));
    await assertFails(setDoc(doc(db, `owners/${A}/tenants/t`), tenantDoc({ rentAmount: 0 })));
    await assertFails(setDoc(doc(db, `owners/${A}/tenants/t`), tenantDoc({ status: 'foo' })));
    await assertFails(setDoc(doc(db, `owners/${A}/tenants/t`), tenantDoc({ rentHistory: [] })));
  });
  it('RT-08 moved_out needs a move-out date', async () => {
    await seedA();
    await assertFails(
      updateDoc(doc(dbA(), `owners/${A}/tenants/tenant1`), { status: 'moved_out', updatedAt: serverTimestamp() }),
    );
    await assertSucceeds(
      updateDoc(doc(dbA(), `owners/${A}/tenants/tenant1`), {
        status: 'moved_out',
        moveOutDate: '2026-12-20',
        lastRoomNumber: 'G-2',
        updatedAt: serverTimestamp(),
      }),
    );
  });
  it('RT-09 tenant cannot be created as moved_out', async () => {
    await assertFails(
      setDoc(doc(dbA(), `owners/${A}/tenants/t`), tenantDoc({ status: 'moved_out', moveOutDate: '2026-12-20' })),
    );
  });
  it('RT-10 bad payments', async () => {
    const db = dbA();
    await assertFails(setDoc(doc(db, `owners/${A}/payments/p`), paymentDoc({ amount: -1 })));
    await assertFails(setDoc(doc(db, `owners/${A}/payments/p`), paymentDoc({ amount: 1.5 })));
    await assertFails(setDoc(doc(db, `owners/${A}/payments/p`), paymentDoc({ mode: 'card' })));
    await assertFails(setDoc(doc(db, `owners/${A}/payments/p`), paymentDoc({ month: '2026-13' })));
  });
  it('RT-11 payment month and tenant are immutable', async () => {
    await seedA();
    const ref = doc(dbA(), `owners/${A}/payments/pay1`);
    await assertFails(updateDoc(ref, { month: '2026-11', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { tenantId: 'other', updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(ref, { amount: 7000, updatedAt: serverTimestamp() }));
  });
  it('RT-12 createdAt must be server time', async () => {
    await assertFails(setDoc(doc(dbA(), `owners/${A}/rooms/r`), roomDoc({ createdAt: Timestamp.fromMillis(0) })));
  });
  it('RT-14 reminder timestamp from the phone clock is allowed', async () => {
    await seedA();
    await assertSucceeds(
      updateDoc(doc(dbA(), `owners/${A}/tenants/tenant1`), {
        lastRemindedAt: Timestamp.now(),
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe('subscription', () => {
  const seed = () =>
    env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'config/app'), { subscriptionEnabled: false });
      await setDoc(doc(db, `entitlements/${A}`), { plan: 'pro', validUntil: Timestamp.now() });
    });

  it('RT-15 a signed-in owner reads the switch, nobody writes it', async () => {
    await seed();
    await assertSucceeds(getDoc(doc(dbA(), 'config/app')));
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'config/app')));
    await assertFails(setDoc(doc(dbA(), 'config/app'), { subscriptionEnabled: true }));
    await assertFails(updateDoc(doc(dbA(), 'config/app'), { subscriptionEnabled: true }));
    await assertFails(deleteDoc(doc(dbA(), 'config/app')));
  });
  it('RT-16 an owner reads only their own plan', async () => {
    await seed();
    await assertSucceeds(getDoc(doc(dbA(), `entitlements/${A}`)));
    await assertFails(getDoc(doc(dbB(), `entitlements/${A}`)));
  });
  it('RT-17 an owner cannot give themselves a plan', async () => {
    await assertFails(setDoc(doc(dbA(), `entitlements/${A}`), { plan: 'pro_plus' }));
    await seed();
    await assertFails(updateDoc(doc(dbA(), `entitlements/${A}`), { plan: 'pro_plus' }));
  });
  it('RT-18 an owner can remove their plan record (account deletion)', async () => {
    await seed();
    await assertFails(deleteDoc(doc(dbB(), `entitlements/${A}`)));
    await assertSucceeds(deleteDoc(doc(dbA(), `entitlements/${A}`)));
  });
});
