const assert = require('node:assert/strict');
const { createHash, randomUUID } = require('node:crypto');
const test = require('node:test');
const { createWelcomeHandler, createWelcomeReservation } = require('./welcome');

const now = Date.UTC(2026, 11, 17, 10);
const authTime = now / 1000;
const request = {
  auth: { uid: 'signed-in-user', token: { auth_time: authTime, firebase: { sign_in_provider: 'google.com' } } },
  data: { uid: 'signed-in-user', token: 'this-installation-token' },
};

function fixture({ reserveResult = true, sendError } = {}) {
  const reservations = [];
  const messages = [];
  const logs = [];
  const handle = createWelcomeHandler({
    now: () => now,
    reserve: async (scope) => {
      reservations.push(scope);
      return reserveResult;
    },
    send: async (message) => {
      messages.push(message);
      if (sendError) throw sendError;
    },
    logFailure: (code) => logs.push(code),
  });
  return { handle, reservations, messages, logs };
}

test('a fresh authenticated sign-in targets exactly the supplied Android installation', async () => {
  const { handle, reservations, messages } = fixture();
  assert.deepEqual(await handle(request), { sent: true });
  assert.deepEqual(reservations, [{
    uid: request.auth.uid,
    authTime,
    tokenHash: createHash('sha256').update(request.data.token).digest('hex'),
    now,
  }]);
  assert.deepEqual(messages, [{
    token: request.data.token,
    notification: { title: 'Welcome to GigFire', body: 'You’re signed in. Tap to view your tasks.' },
    android: {
      restrictedPackageName: 'com.kaustubh.gigfire',
      priority: 'high',
      ttl: 60000,
      notification: { channelId: 'gigfire_updates' },
    },
  }]);
});

test('requests without a matching recent sign-in cannot send', async () => {
  const { handle, reservations, messages } = fixture();
  await assert.rejects(handle({ data: request.data }), { code: 'unauthenticated' });
  await assert.rejects(handle({ ...request, data: { ...request.data, uid: 'other-user' } }), { code: 'permission-denied' });
  await assert.rejects(handle({ ...request, data: { ...request.data, token: 'bad token' } }), { code: 'invalid-argument' });
  const stale = { ...request.auth, token: { ...request.auth.token, auth_time: authTime - 601 } };
  await assert.rejects(handle({ ...request, auth: stale }), { code: 'failed-precondition' });
  assert.deepEqual(reservations, []);
  assert.deepEqual(messages, []);
});

test('a duplicate or expired FCM registration does not send a second notification', async () => {
  const duplicate = fixture({ reserveResult: false });
  assert.deepEqual(await duplicate.handle(request), { sent: false });
  assert.deepEqual(duplicate.messages, []);

  const expired = fixture({ sendError: { code: 'messaging/registration-token-not-registered' } });
  assert.deepEqual(await expired.handle(request), { sent: false });
  assert.deepEqual(expired.logs, []);
});

test('Firestore coordinates duplicate requests and allows a later sign-in', {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const { initializeApp, deleteApp } = require('firebase-admin/app');
  const { getFirestore } = require('firebase-admin/firestore');
  const app = initializeApp({ projectId: 'demo-gigfire' });
  const firestore = getFirestore(app);
  const reserve = createWelcomeReservation(firestore);
  const scope = { uid: randomUUID(), authTime, tokenHash: 'first-installation-hash', now };

  try {
    const requests = await Promise.all([reserve(scope), reserve(scope)]);
    assert.deepEqual(requests.sort(), [false, true]);
    assert.equal(await reserve({ ...scope, authTime: authTime + 1, now: now + 1000 }), true);

    for (let device = 1; device <= 4; device++) {
      assert.equal(await reserve({ ...scope, tokenHash: `installation-${device}` }), true);
    }
    await assert.rejects(reserve({ ...scope, tokenHash: 'excess-installation' }), { code: 'resource-exhausted' });
  } finally {
    await firestore.terminate();
    await deleteApp(app);
  }
});
