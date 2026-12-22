
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');

const {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  deleteDoc,
} = require('firebase/firestore');

const fs = require('fs');

let env;

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'clinicops-test',
    firestore: {
      rules: fs.readFileSync('../firestore.rules', 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

afterAll(() => env.cleanup());

beforeEach(() => env.clearFirestore());

const staff = () => env.authenticatedContext('u1').firestore();
const staff2 = () => env.authenticatedContext('u2').firestore();
const anon = () => env.unauthenticatedContext().firestore();

const expected = (q = 10, by = 'u1') => ({
  medicineName: 'Paracetamol',
  expectedQuantity: q,
  uploadedBy: by,
});

const count = (q = 5, by = 'u1') => ({
  medicineName: 'Paracetamol',
  countedQuantity: q,
  userId: by,
});

const seedSession = (status) =>
  env.withSecurityRulesDisabled((c) =>
    setDoc(doc(c.firestore(), 'stockCountSessions/s1'), {
      createdBy: 'u1',
      status,
    }),
  );

test('signed-out users cannot read or write', async () => {
  await assertFails(getDoc(doc(anon(), 'expectedStock/a')));
  await assertFails(setDoc(doc(anon(), 'expectedStock/a'), expected()));

  await assertFails(
    getDoc(doc(anon(), 'stockCountSessions/s1')),
  );

  await assertFails(
    setDoc(doc(anon(), 'stockCountSessions/s1'), {
      createdBy: 'u1',
      status: 'draft',
    }),
  );
});

test('signed-in staff can save valid expected quantity', async () => {
  await assertSucceeds(
    setDoc(doc(staff(), 'expectedStock/a'), expected(0)),
  );

  await assertSucceeds(
    getDoc(doc(staff(), 'expectedStock/a')),
  );
});

test('invalid expected quantities are rejected', async () => {
  await assertFails(
    setDoc(doc(staff(), 'expectedStock/a'), expected(-1)),
  );

  await assertFails(
    setDoc(doc(staff(), 'expectedStock/a'), expected(1.5)),
  );

  await assertFails(
    setDoc(doc(staff(), 'expectedStock/a'), expected('9')),
  );

  await assertFails(
    setDoc(doc(staff(), 'expectedStock/a'), expected(5, 'someone-else')),
  );
});

test('expected stock cannot be deleted', async () => {
  await assertSucceeds(
    setDoc(doc(staff(), 'expectedStock/a'), expected()),
  );

  await assertFails(
    deleteDoc(doc(staff(), 'expectedStock/a')),
  );
});

test('session creation requires the creator own UID', async () => {
  await assertSucceeds(
    setDoc(doc(staff(), 'stockCountSessions/s1'), {
      createdBy: 'u1',
      status: 'draft',
    }),
  );

  await assertFails(
    setDoc(doc(staff(), 'stockCountSessions/s2'), {
      createdBy: 'other',
      status: 'draft',
    }),
  );
});

test('another staff member can read and continue a draft session', async () => {
  await seedSession('draft');

  await assertSucceeds(
    getDoc(doc(staff2(), 'stockCountSessions/s1')),
  );

  await assertSucceeds(
    setDoc(
      doc(staff2(), 'stockCountSessions/s1/counts/c1'),
      count(5, 'u2'),
    ),
  );

  await assertSucceeds(
    updateDoc(doc(staff2(), 'stockCountSessions/s1'), {
      itemCount: 1,
    }),
  );

  await assertSucceeds(
    updateDoc(doc(staff2(), 'stockCountSessions/s1'), {
      status: 'finished',
    }),
  );
});

test('finished sessions are read-only for everyone', async () => {
  await seedSession('finished');

  await assertSucceeds(
    getDoc(doc(staff(), 'stockCountSessions/s1')),
  );

  await assertSucceeds(
    getDoc(doc(staff2(), 'stockCountSessions/s1')),
  );

  await assertFails(
    updateDoc(doc(staff(), 'stockCountSessions/s1'), {
      itemCount: 3,
    }),
  );

  await assertFails(
    updateDoc(doc(staff2(), 'stockCountSessions/s1'), {
      status: 'draft',
    }),
  );

  await assertFails(
    setDoc(
      doc(staff2(), 'stockCountSessions/s1/counts/c1'),
      count(5, 'u2'),
    ),
  );
});

test('session creator cannot be changed or session deleted', async () => {
  await seedSession('draft');

  await assertFails(
    updateDoc(doc(staff2(), 'stockCountSessions/s1'), {
      createdBy: 'u2',
    }),
  );

  await assertFails(
    deleteDoc(doc(staff2(), 'stockCountSessions/s1')),
  );
});

test('counts can be recorded by any staff in a draft session', async () => {
  await seedSession('draft');

  await assertSucceeds(
    setDoc(
      doc(staff2(), 'stockCountSessions/s1/counts/c1'),
      count(0, 'u2'),
    ),
  );

  await assertFails(
    setDoc(
      doc(staff2(), 'stockCountSessions/s1/counts/c2'),
      count(-4, 'u2'),
    ),
  );

  await assertFails(
    setDoc(
      doc(staff2(), 'stockCountSessions/s1/counts/c3'),
      count(2, 'u1'),
    ),
  );

  await assertFails(
    deleteDoc(
      doc(staff2(), 'stockCountSessions/s1/counts/c1'),
    ),
  );
});

test('users: own document readable only, never writable', async () => {
  await env.withSecurityRulesDisabled((c) =>
    setDoc(doc(c.firestore(), 'users/u1'), { name: 'A' }),
  );

  await assertSucceeds(
    getDoc(doc(staff(), 'users/u1')),
  );

  await assertFails(
    getDoc(doc(staff(), 'users/u2')),
  );

  await assertFails(
    setDoc(doc(staff(), 'users/u1'), { name: 'B' }),
  );
});

test('signed-in users can read reports', async () => { await assertSucceeds(getDoc(doc(staff(), 'reports/r1'))); await assertSucceeds(getDoc(doc(staff2(), 'reports/r1'))); });
test('only valid approved reports can be created', async () => { const valid = { kind: 'daily', date: new Date(), type: 'aiAssisted', status: 'approved', body: 'Daily report', approvedBy: 'Siti', approvedAt: new Date() }; await assertSucceeds(setDoc(doc(staff(), 'reports/r1'), valid)); await assertFails(setDoc(doc(staff(), 'reports/r2'), { ...valid, status: 'saved' })); await assertFails(setDoc(doc(staff(), 'reports/r3'), { ...valid, body: '' })); await assertFails(setDoc(doc(staff(), 'reports/r6'), { ...valid, body: '   ' })); const missingApprover = { ...valid }; delete missingApprover.approvedBy; await assertFails(setDoc(doc(staff(), 'reports/r4'), missingApprover)); const missingTime = { ...valid }; delete missingTime.approvedAt; await assertFails(setDoc(doc(staff(), 'reports/r5'), missingTime)); });
test('reports cannot be updated or deleted', async () => { await env.withSecurityRulesDisabled(c => setDoc(doc(c.firestore(), 'reports/r1'), { status: 'approved', body: 'Report', approvedBy: 'Siti', approvedAt: new Date() })); await assertFails(updateDoc(doc(staff(), 'reports/r1'), { body: 'Changed' })); await assertFails(deleteDoc(doc(staff(), 'reports/r1'))); });
test('aiUsage and aiLogs are inaccessible to signed-in clients', async () => { for (const collection of ['aiUsage', 'aiLogs']) { await assertFails(getDoc(doc(staff(), collection + '/r1'))); await assertFails(setDoc(doc(staff(), collection + '/r1'), { value: 1 })); } });
