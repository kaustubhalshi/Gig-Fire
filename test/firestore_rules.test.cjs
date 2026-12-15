const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { before, test } = require('node:test');

const authUrl = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const documentsUrl = 'http://127.0.0.1:8080/v1/projects/demo-gigfire/databases/(default)/documents';

let owner;
let otherUser;
let listPath;

before(async () => {
  [owner, otherUser] = await Promise.all([registerUser(), registerUser()]);
  listPath = `users/${owner.localId}/lists/personal`;

  const created = await documentRequest(listPath, {
    user: owner,
    method: 'PATCH',
    fields: { name: { stringValue: 'Personal' } },
  });
  assert.equal(created.status, 200, await created.text());
});

test('the owner can create, list, read, update, and delete tasks', async () => {
  const taskPath = `${listPath}/tasks/client-delivery`;
  const created = await documentRequest(taskPath, {
    user: owner, method: 'PATCH', fields: taskFields(),
  });
  assert.equal(created.status, 200, await created.text());

  const listed = await documentRequest(`${listPath}/tasks`, { user: owner });
  assert.equal(listed.status, 200);
  const { documents } = await listed.json();
  assert.equal(documents.length, 1);
  assert.equal(documents[0].fields.title.stringValue, 'Client delivery');

  const completed = { ...taskFields(), completed: { booleanValue: true } };
  const updated = await documentRequest(taskPath, {
    user: owner, method: 'PATCH', fields: completed,
  });
  assert.equal(updated.status, 200, await updated.text());

  const retrieved = await documentRequest(taskPath, { user: owner });
  assert.equal(retrieved.status, 200);
  assert.equal((await retrieved.json()).fields.completed.booleanValue, true);

  const removed = await documentRequest(taskPath, { user: owner, method: 'DELETE' });
  assert.equal(removed.status, 200, await removed.text());
  assert.equal((await documentRequest(taskPath, { user: owner })).status, 404);
});

test('signed-out users and other accounts cannot access a private list', async () => {
  const taskPath = `${listPath}/tasks/private`;
  const seeded = await documentRequest(taskPath, {
    user: owner, method: 'PATCH', fields: taskFields(),
  });
  assert.equal(seeded.status, 200, await seeded.text());

  for (const user of [undefined, otherUser]) {
    const checks = [
      documentRequest(listPath, { user }),
      documentRequest(listPath, { user, method: 'DELETE' }),
      documentRequest(`${listPath}/tasks`, { user }),
      documentRequest(taskPath, { user }),
      documentRequest(taskPath, { user, method: 'PATCH', fields: taskFields() }),
      documentRequest(taskPath, { user, method: 'DELETE' }),
      documentRequest(`${listPath}/tasks/another`, {
        user, method: 'PATCH', fields: taskFields(),
      }),
    ];
    for (const response of await Promise.all(checks)) {
      assert.equal(response.status, 403, await response.text());
    }
  }
});

test('the owner cannot write tasks with invalid priority, completion, or due-date fields', async () => {
  const taskPath = `${listPath}/tasks/invalid`;
  for (const invalid of [
    { priority: { stringValue: 'urgent' } },
    { completed: { stringValue: 'true' } },
    { dueDate: { stringValue: '2026-13-01' } },
  ]) {
    const denied = await documentRequest(taskPath, {
      user: owner, method: 'PATCH', fields: { ...taskFields(), ...invalid },
    });
    assert.equal(denied.status, 403, await denied.text());
  }
});

async function registerUser() {
  const response = await fetch(`${authUrl}/accounts:signUp?key=emulator-test`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      email: `${randomUUID()}@example.test`,
      password: 'emulator-only-password',
      returnSecureToken: true,
    }),
  });
  const user = await response.json();
  assert.equal(response.status, 200, user.error?.message);
  return user;
}

function documentRequest(path, { user, method = 'GET', fields }) {
  const headers = {};
  if (user) headers.Authorization = `Bearer ${user.idToken}`;
  if (fields) headers['Content-Type'] = 'application/json';
  return fetch(`${documentsUrl}/${path}`, {
    method,
    headers,
    body: fields ? JSON.stringify({ fields }) : undefined,
  });
}

function taskFields() {
  return {
    title: { stringValue: 'Client delivery' },
    description: { stringValue: 'Deliver the finished work' },
    dueDate: { stringValue: '2026-12-31' },
    priority: { stringValue: 'medium' },
    completed: { booleanValue: false },
  };
}
