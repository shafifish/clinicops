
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

beforeEach(async () => {
  await env.clearFirestore();

  // Seed active user profiles for normal test accounts.
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await setDoc(doc(db, 'users/u1'), {
      name: 'Staff One',
      email: 'staff1@example.com',
      role: 'staff',
      accountStatus: 'active',
    });

    await setDoc(doc(db, 'users/u2'), {
      name: 'Staff Two',
      email: 'staff2@example.com',
      role: 'staff',
      accountStatus: 'active',
    });
  });
});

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

// 1. Unauthenticated access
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

// 2. Expected stock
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

// 3. Stock-count sessions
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

// 4. Stock-count entries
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

// 5. User profiles
test('users: own document readable only, never writable', async () => {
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

// 6. Reports
test('signed-in users can read reports', async () => {
  await assertSucceeds(
    getDoc(doc(staff(), 'reports/r1')),
  );

  await assertSucceeds(
    getDoc(doc(staff2(), 'reports/r1')),
  );
});

test('reports accept only valid type and status combinations', async () => {
  const standardSaved = {
    createdBy: 'u1',
    kind: 'daily',
    date: new Date(),
    type: 'standard',
    status: 'saved',
    body: 'Daily report',
  };

  const aiApproved = {
    createdBy: 'u1',
    kind: 'daily',
    date: new Date(),
    type: 'aiAssisted',
    status: 'approved',
    body: 'AI-assisted report',
    approvedBy: 'Siti',
    approvedAt: new Date(),
  };

  await assertSucceeds(
    setDoc(doc(staff(), 'reports/standard-saved'), standardSaved),
  );

  await assertSucceeds(
    setDoc(doc(staff(), 'reports/ai-approved'), aiApproved),
  );

  await assertFails(
    setDoc(doc(staff(), 'reports/standard-approved'), {
      ...standardSaved,
      status: 'approved',
      approvedBy: 'Siti',
      approvedAt: new Date(),
    }),
  );

  await assertFails(
    setDoc(doc(staff(), 'reports/ai-saved'), {
      ...aiApproved,
      status: 'saved',
    }),
  );

  await assertFails(
    setDoc(doc(staff(), 'reports/empty'), {
      ...standardSaved,
      body: '',
    }),
  );

  await assertFails(
    setDoc(doc(staff(), 'reports/whitespace'), {
      ...standardSaved,
      body: '   ',
    }),
  );

  const missingApprover = { ...aiApproved };
  delete missingApprover.approvedBy;

  await assertFails(
    setDoc(doc(staff(), 'reports/missing-approver'), missingApprover),
  );

  const missingTime = { ...aiApproved };
  delete missingTime.approvedAt;

  await assertFails(
    setDoc(doc(staff(), 'reports/missing-time'), missingTime),
  );

  const whitespaceApprover = {
    ...aiApproved,
    approvedBy: '   ',
  };

  await assertFails(
    setDoc(
      doc(staff(), 'reports/whitespace-approver'),
      whitespaceApprover,
    ),
  );
});

test('staff cannot create a report using another user UID', async () => {
  await assertFails(
    setDoc(doc(staff(), 'reports/wrong-creator'), {
      createdBy: 'u2',
      kind: 'daily',
      date: new Date(),
      type: 'standard',
      status: 'saved',
      body: 'Daily report',
    }),
  );
});

test('reports cannot be updated or deleted', async () => {
  await env.withSecurityRulesDisabled((c) =>
    setDoc(doc(c.firestore(), 'reports/r1'), {
      type: 'aiAssisted',
      status: 'approved',
      body: 'Report',
      approvedBy: 'Siti',
      approvedAt: new Date(),
    }),
  );

  await assertFails(
    updateDoc(doc(staff(), 'reports/r1'), {
      body: 'Changed',
    }),
  );

  await assertFails(
    deleteDoc(doc(staff(), 'reports/r1')),
  );
});

// 7. Account status security
test('disabled accounts cannot access protected clinic data', async () => {
  await env.withSecurityRulesDisabled((context) =>
    setDoc(doc(context.firestore(), 'users/u3'), {
      name: 'Disabled Staff',
      email: 'disabled@example.com',
      role: 'staff',
      accountStatus: 'disabled',
    }),
  );

  const disabledStaff = env.authenticatedContext('u3').firestore();

  await assertSucceeds(
    getDoc(doc(disabledStaff, 'users/u3')),
  );

  await assertFails(
    getDoc(doc(disabledStaff, 'expectedStock/a')),
  );

  await assertFails(
    setDoc(doc(disabledStaff, 'expectedStock/a'), expected(10, 'u3')),
  );

  await assertFails(
    getDoc(doc(disabledStaff, 'stockCountSessions/s1')),
  );

  await assertFails(
    getDoc(doc(disabledStaff, 'reports/r1')),
  );
});

test('users without profiles cannot access protected clinic data', async () => {
  const missingProfileStaff = env.authenticatedContext('u4').firestore();

  await assertFails(
    getDoc(doc(missingProfileStaff, 'expectedStock/a')),
  );

  await assertFails(
    setDoc(
      doc(missingProfileStaff, 'expectedStock/a'),
      expected(10, 'u4'),
    ),
  );

  await assertFails(
    getDoc(doc(missingProfileStaff, 'stockCountSessions/s1')),
  );

  await assertFails(
    getDoc(doc(missingProfileStaff, 'reports/r1')),
  );
});

test('active accounts can access protected clinic data', async () => {
  await assertSucceeds(
    getDoc(doc(staff(), 'users/u1')),
  );

  await assertSucceeds(
    setDoc(doc(staff(), 'expectedStock/a'), expected(10)),
  );

  await assertSucceeds(
    getDoc(doc(staff(), 'expectedStock/a')),
  );
});

// 8. Restricted collections
test('aiUsage and aiLogs are inaccessible to signed-in clients', async () => {
  for (const collection of ['aiUsage', 'aiLogs']) {
    await assertFails(
      getDoc(doc(staff(), collection + '/r1')),
    );

    await assertFails(
      setDoc(doc(staff(), collection + '/r1'), { value: 1 }),
    );
  }
});

// 9. Shift handover security
test('active staff can read handover records', async () => {
  await env.withSecurityRulesDisabled((context) =>
    setDoc(doc(context.firestore(), 'handovers/h1'), {
      shift: 'Morning',
      notes: 'Check remaining stock.',
      selectedTasks: [],
      createdBy: 'u1',
      createdAt: new Date(),
    }),
  );

  await assertSucceeds(
    getDoc(doc(staff(), 'handovers/h1')),
  );

  await assertSucceeds(
    getDoc(doc(staff2(), 'handovers/h1')),
  );
});

test('active staff can create a handover using their own UID', async () => {
  await assertSucceeds(
    setDoc(doc(staff(), 'handovers/h2'), {
      shift: 'Morning',
      notes: 'Shift update.',
      selectedTasks: [],
      createdBy: 'u1',
      createdAt: new Date(),
    }),
  );
});

test('staff cannot create a handover using another user UID', async () => {
  await assertFails(
    setDoc(doc(staff(), 'handovers/h3'), {
      shift: 'Evening',
      notes: 'Shift update.',
      selectedTasks: [],
      createdBy: 'u2',
      createdAt: new Date(),
    }),
  );
});

test('staff cannot update or delete existing handovers', async () => {
  await env.withSecurityRulesDisabled((context) =>
    setDoc(doc(context.firestore(), 'handovers/h4'), {
      shift: 'Morning',
      notes: 'Original notes.',
      selectedTasks: [],
      createdBy: 'u1',
      createdAt: new Date(),
    }),
  );

  await assertFails(
    updateDoc(doc(staff(), 'handovers/h4'), {
      notes: 'Modified notes.',
    }),
  );

  await assertFails(
    deleteDoc(doc(staff(), 'handovers/h4')),
  );
});

test('unauthenticated users cannot access handovers', async () => {
  await assertFails(
    getDoc(doc(anon(), 'handovers/h1')),
  );

  await assertFails(
    setDoc(doc(anon(), 'handovers/h5'), {
      shift: 'Morning',
      notes: 'Unauthorised entry.',
      selectedTasks: [],
      createdBy: 'u1',
      createdAt: new Date(),
    }),
  );
});

test('disabled staff cannot access handovers', async () => {
  await env.withSecurityRulesDisabled((context) =>
    setDoc(doc(context.firestore(), 'users/u3'), {
      name: 'Disabled Staff',
      email: 'disabled@example.com',
      role: 'staff',
      accountStatus: 'disabled',
    }),
  );

  const disabledStaff = env.authenticatedContext('u3').firestore();

  await assertFails(
    getDoc(doc(disabledStaff, 'handovers/h1')),
  );

  await assertFails(
    setDoc(doc(disabledStaff, 'handovers/h6'), {
      shift: 'Morning',
      notes: 'Disabled account.',
      selectedTasks: [],
      createdBy: 'u3',
      createdAt: new Date(),
    }),
  );
});
