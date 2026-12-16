const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { before, test } = require('node:test');

const authUrl = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const databasePath = 'projects/demo-gigfire/databases/(default)';
const documentsUrl = `http://127.0.0.1:8080/v1/${databasePath}/documents`;
const storageUrl = 'http://127.0.0.1:9199/v0/b/demo-gigfire.appspot.com/o';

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

test('only the owner can create and get an individual profile', async () => {
  const profilePath = `users/${owner.localId}`;
  const fields = profileFields(owner);
  const missing = await documentRequest(profilePath, { user: owner });
  assert.equal(missing.status, 404, await missing.text());

  for (const user of [undefined, otherUser]) {
    const denied = await createProfile(profilePath, { user, fields });
    assert.equal(denied.status, 403, await denied.text());
  }

  const invalid = await createProfile(profilePath, {
    user: owner,
    fields: { ...fields, role: { stringValue: 'admin' } },
  });
  assert.equal(invalid.status, 403, await invalid.text());

  const created = await createProfile(profilePath, { user: owner, fields });
  assert.equal(created.status, 200, await created.text());

  const own = await documentRequest(profilePath, { user: owner });
  assert.equal(own.status, 200);
  const saved = (await own.json()).fields;
  assert.equal(saved.name.stringValue, 'GigFire worker');
  assert.equal(saved.email.stringValue, owner.email);
  assert.equal(saved.photoUrl.nullValue, null);
  assert.equal(saved.loginType.stringValue, 'email/password');
  assert.equal(saved.createdAt.timestampValue, saved.lastLogin.timestampValue);

  const deniedRequests = [
    documentRequest(profilePath, {}),
    documentRequest(profilePath, { user: otherUser }),
    documentRequest('users', { user: owner }),
    documentRequest(profilePath, {
      user: owner, method: 'PATCH', fields: { name: { stringValue: 'Changed' } },
    }),
  ];
  for (const response of await Promise.all(deniedRequests)) {
    assert.equal(response.status, 403, await response.text());
  }
});

test('a later sign-in advances lastLogin without changing createdAt', async () => {
  const profilePath = `users/${owner.localId}`;
  const initial = profileFields(owner);
  await new Promise((resolve) => setTimeout(resolve, 1100));
  const nextSession = await authenticate('signInWithPassword', owner.email);
  assert.equal(nextSession.localId, owner.localId);
  const updatedFields = { ...profileFields(nextSession), createdAt: initial.createdAt };

  const deniedChanges = [
    { ...updatedFields, createdAt: updatedFields.lastLogin },
    { ...updatedFields, email: { stringValue: otherUser.email } },
    { ...updatedFields, loginType: { stringValue: 'google' } },
    { ...updatedFields, lastLogin: initial.lastLogin },
  ];
  for (const fields of deniedChanges) {
    const denied = await documentRequest(profilePath, { user: nextSession, method: 'PATCH', fields });
    assert.equal(denied.status, 403, await denied.text());
  }

  const updated = await documentRequest(profilePath, { user: nextSession, method: 'PATCH', fields: updatedFields });
  assert.equal(updated.status, 200);
  const saved = (await updated.json()).fields;
  assert.equal(Date.parse(saved.createdAt.timestampValue), Date.parse(initial.createdAt.timestampValue));
  assert.ok(Date.parse(saved.lastLogin.timestampValue) > Date.parse(saved.createdAt.timestampValue));
});

test('a Google session stores the Google name, email, and picture', async () => {
  const googleProfile = {
    sub: randomUUID(),
    email: `${randomUUID()}@example.test`,
    email_verified: true,
    name: 'Google Worker',
    picture: 'https://example.test/profile.jpg',
  };
  const googleUser = await signInWithGoogle(googleProfile);
  const fields = {
    ...profileFields(googleUser),
    name: { stringValue: googleUser.displayName },
    photoUrl: { stringValue: googleUser.photoUrl },
    loginType: { stringValue: 'google' },
  };
  const profilePath = `users/${googleUser.localId}`;
  const created = await createProfile(profilePath, { user: googleUser, fields });
  assert.equal(created.status, 200, await created.text());
  const own = await documentRequest(profilePath, { user: googleUser });
  assert.equal(own.status, 200);
  const saved = (await own.json()).fields;
  assert.equal(saved.name.stringValue, 'Google Worker');
  assert.equal(saved.email.stringValue, googleProfile.email);
  assert.equal(saved.photoUrl.stringValue, googleProfile.picture);
  assert.equal(saved.loginType.stringValue, 'google');
  assert.equal(saved.createdAt.timestampValue, saved.lastLogin.timestampValue);
});

test('linking Google preserves the original password and both sessions update one document', async () => {
  const original = await registerUser();
  const path = `users/${original.localId}`;
  const fields = profileFields(original);
  assert.equal((await createProfile(path, { user: original, fields })).status, 200);
  const googleProfile = { sub: randomUUID(), email: original.email, email_verified: true };
  const linked = await signInWithGoogle(googleProfile, original.idToken);
  assert.equal(linked.localId, original.localId);

  const google = await signInWithGoogle(googleProfile);
  assert.equal(google.localId, original.localId);
  const googleFields = {
    ...profileFields(google), createdAt: fields.createdAt, loginType: { stringValue: 'google' },
  };
  const updatedWithGoogle = await documentRequest(path, { user: google, method: 'PATCH', fields: googleFields });
  assert.equal(updatedWithGoogle.status, 200, await updatedWithGoogle.text());

  const password = await authenticate('signInWithPassword', original.email);
  assert.equal(password.localId, original.localId);
  const updatedWithPassword = await documentRequest(path, {
    user: password, method: 'PATCH', fields: { ...profileFields(password), createdAt: fields.createdAt },
  });
  assert.equal(updatedWithPassword.status, 200, await updatedWithPassword.text());
});

test('a Google account can add email/password to its existing UID', async () => {
  const profile = { sub: randomUUID(), email: `${randomUUID()}@example.test`, email_verified: true };
  const google = await signInWithGoogle(profile);
  const linked = await authRequest('update', {
    idToken: google.idToken, password: 'emulator-only-password',
  });
  assert.equal(linked.localId, google.localId);
  assert.equal((await authenticate('signInWithPassword', profile.email)).localId, google.localId);
  assert.equal((await signInWithGoogle(profile)).localId, google.localId);
});

test('only the owner can update a profile picture or upload a supported photo', async () => {
  const path = `users/${owner.localId}`;
  const uploadUrl = `${storageUrl}?uploadType=media&name=${encodeURIComponent(`profilePhotos/${owner.localId}/test-image`)}`;
  const photoBytes = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jp4sAAAAASUVORK5CYII=', 'base64');
  const upload = (user, contentType) => fetch(uploadUrl, {
    method: 'POST',
    headers: { Authorization: `Firebase ${user.idToken}`, 'Content-Type': contentType },
    body: photoBytes,
  });
  for (const [user, contentType] of [[otherUser, 'image/png'], [owner, 'text/plain']]) {
    const denied = await upload(user, contentType);
    assert.equal(denied.status, 403, await denied.text());
  }
  const stored = await upload(owner, 'image/png');
  assert.equal(stored.status, 200, await stored.text());

  const photoUrl = 'https://example.test/profile.png';
  const update = (user, url) => documentRequest(`${path}?updateMask.fieldPaths=photoUrl`, {
    user, method: 'PATCH', fields: { photoUrl: { stringValue: url } },
  });
  for (const [user, url] of [[otherUser, photoUrl], [owner, 'http://example.test/profile.png']]) {
    const denied = await update(user, url);
    assert.equal(denied.status, 403, await denied.text());
  }
  const updated = await update(owner, photoUrl);
  assert.equal(updated.status, 200);
  const saved = (await updated.json()).fields;
  assert.equal(saved.photoUrl.stringValue, photoUrl);
  assert.equal(saved.email.stringValue, owner.email);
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

  const updated = await documentRequest(`${taskPath}?updateMask.fieldPaths=completed`, {
    user: owner, method: 'PATCH', fields: { completed: { booleanValue: true } },
  });
  assert.equal(updated.status, 200, await updated.text());

  const edited = await documentRequest(`${taskPath}?updateMask.fieldPaths=title`, {
    user: owner, method: 'PATCH', fields: { title: { stringValue: 'Final delivery' } },
  });
  assert.equal(edited.status, 200);
  const saved = (await edited.json()).fields;
  assert.equal(saved.title.stringValue, 'Final delivery');
  assert.equal(saved.completed.booleanValue, true);
  assert.equal(saved.dueDate.stringValue, taskFields().dueDate.stringValue);

  const reopened = await documentRequest(`${taskPath}?updateMask.fieldPaths=completed`, {
    user: owner, method: 'PATCH', fields: { completed: { booleanValue: false } },
  });
  assert.equal(reopened.status, 200);
  assert.equal((await reopened.json()).fields.completed.booleanValue, false);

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
      [listPath, {}],
      [listPath, { method: 'DELETE' }],
      [`${listPath}/tasks`, {}],
      [taskPath, {}],
      [taskPath, { method: 'PATCH', fields: taskFields() }],
      [taskPath, { method: 'DELETE' }],
      [`${listPath}/tasks/another`, { method: 'PATCH', fields: taskFields() }],
    ];
    for (const [path, options] of checks) {
      const response = await documentRequest(path, { user, ...options });
      assert.equal(response.status, 403, await response.text());
    }
  }
});

test('the personal task feed works before a list document exists and orders by due date', async () => {
  const path = `users/${otherUser.localId}/lists/personal`;
  assert.equal((await documentRequest(path, { user: otherUser })).status, 404);

  for (const [id, date] of [['a-later', '2026-12-31'], ['z-earlier', '2026-12-20']]) {
    const created = await documentRequest(`${path}/tasks/${id}`, {
      user: otherUser, method: 'PATCH', fields: { ...taskFields(), dueDate: { stringValue: date } },
    });
    assert.equal(created.status, 200, await created.text());
  }

  const result = await documentRequest(`${path}/tasks?orderBy=dueDate`, { user: otherUser });
  assert.equal(result.status, 200);
  const { documents } = await result.json();
  assert.deepEqual(documents.map((task) => task.fields.dueDate.stringValue), ['2026-12-20', '2026-12-31']);

  const denied = await documentRequest(`${path}/tasks?orderBy=dueDate`, { user: owner });
  assert.equal(denied.status, 403, await denied.text());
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

test('shared lists require an atomic one-time invite and revoke task access when a member is removed', async () => {
  const outsider = await registerUser();
  const id = randomUUID();
  const list = `sharedLists/${id}`;
  const task = `${list}/tasks/delivery`;
  const code = randomUUID().replaceAll('-', '').slice(0, 20);
  const invite = `sharedListInvites/${code}`;
  const ownerMembership = sharedMembers(owner);
  const joinedMembership = sharedMembers(owner, otherUser);

  const write = (path, user, fields) => documentRequest(path, { user, method: 'PATCH', fields });
  const expectStatus = async (request, status) => {
    const response = await request;
    assert.equal(response.status, status, await response.text());
  };

  await expectStatus(write(list, owner, { name: { stringValue: 'Launch' }, ownerUid: { stringValue: owner.localId }, ...ownerMembership }), 200);
  await expectStatus(write(task, owner, taskFields()), 200);
  await expectStatus(documentRequest(list, { user: otherUser }), 403);
  await expectStatus(documentRequest(`${list}/tasks?orderBy=dueDate`, { user: otherUser }), 403);
  await expectStatus(documentRequest(task, {}), 403);

  const invitation = {
    listId: { stringValue: id }, createdBy: { stringValue: owner.localId },
    expiresAt: { timestampValue: new Date(Date.now() + 60_000).toISOString() },
  };
  await expectStatus(write(invite, otherUser, { ...invitation, createdBy: { stringValue: otherUser.localId } }), 403);
  await expectStatus(write(invite, owner, invitation), 200);
  await expectStatus(documentRequest('sharedListInvites', { user: otherUser }), 403);
  await expectStatus(documentRequest(invite, { user: otherUser }), 200);
  await expectStatus(documentRequest(invite, {}), 403);

  const listJoin = { ...joinedMembership, lastInviteCode: { stringValue: code } };
  const inviteJoin = { acceptedBy: { stringValue: otherUser.localId } };
  await expectStatus(commitChanges(otherUser, [[list, listJoin]]), 403);
  await expectStatus(commitChanges(otherUser, [[invite, inviteJoin]]), 403);
  await expectStatus(commitChanges(otherUser, [[list, listJoin], [invite, inviteJoin]]), 200);
  await expectStatus(documentRequest(invite, { user: outsider }), 403);
  await expectStatus(commitChanges(outsider, [
    [list, { ...sharedMembers(owner, otherUser, outsider), lastInviteCode: { stringValue: code } }],
    [invite, { acceptedBy: { stringValue: outsider.localId } }],
  ]), 403);

  const catalog = await fetch(`${documentsUrl}:runQuery`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${otherUser.idToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ structuredQuery: {
      from: [{ collectionId: 'sharedLists' }],
      where: { fieldFilter: { field: { fieldPath: 'memberUids' }, op: 'ARRAY_CONTAINS', value: { stringValue: otherUser.localId } } },
    } }),
  });
  assert.equal(catalog.status, 200);
  assert.ok((await catalog.json()).some(({ document }) => document?.name.endsWith(`/${list}`)));

  await expectStatus(documentRequest(`${list}/tasks?orderBy=dueDate`, { user: otherUser }), 200);
  await expectStatus(write(`${task}?updateMask.fieldPaths=completed`, otherUser, { completed: { booleanValue: true } }), 200);
  await expectStatus(write(`${list}/tasks/invoice`, otherUser, taskFields()), 200);
  await expectStatus(documentRequest(`${list}/tasks/invoice`, { user: otherUser, method: 'DELETE' }), 200);
  const updated = await documentRequest(task, { user: owner });
  assert.equal((await updated.json()).fields.completed.booleanValue, true);
  await expectStatus(write(`${list}?updateMask.fieldPaths=name`, otherUser, { name: { stringValue: 'Changed' } }), 403);
  await expectStatus(write(`${list}?updateMask.fieldPaths=name`, owner, { name: { stringValue: 'Updated launch' } }), 200);
  await expectStatus(commitChanges(otherUser, [[list, { ownerUid: { stringValue: otherUser.localId }, ...sharedMembers(otherUser) }]]), 403);
  await expectStatus(commitChanges(owner, [[list, ownerMembership]]), 200);
  await expectStatus(documentRequest(list, { user: otherUser }), 403);
  await expectStatus(write(task, otherUser, taskFields()), 403);
  await expectStatus(documentRequest(task, { user: owner }), 200);

  const secondCode = randomUUID().replaceAll('-', '').slice(0, 20);
  const secondInvite = `sharedListInvites/${secondCode}`;
  await expectStatus(write(secondInvite, owner, invitation), 200);
  await expectStatus(commitChanges(otherUser, [
    [list, { ...joinedMembership, lastInviteCode: { stringValue: secondCode } }],
    [secondInvite, inviteJoin],
  ]), 200);
  await expectStatus(commitChanges(otherUser, [[list, ownerMembership]]), 200);
  await expectStatus(documentRequest(task, { user: otherUser }), 403);
});

function sharedMembers(...users) {
  return {
    memberUids: { arrayValue: { values: users.map((user) => ({ stringValue: user.localId })) } },
    memberNames: { mapValue: { fields: Object.fromEntries(users.map((user, index) => [user.localId, { stringValue: `Worker ${index + 1}` }])) } },
  };
}

function commitChanges(user, changes) {
  return fetch(`${documentsUrl}:commit`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${user.idToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ writes: changes.map(([path, fields]) => ({
      update: { name: `${databasePath}/documents/${path}`, fields },
      updateMask: { fieldPaths: Object.keys(fields) },
      currentDocument: { exists: true },
    })) }),
  });
}

function registerUser() {
  return authenticate('signUp', `${randomUUID()}@example.test`);
}

function authenticate(method, email) {
  return authRequest(method, { email, password: 'emulator-only-password' });
}

function signInWithGoogle(profile, idToken) {
  return authRequest('signInWithIdp', {
    idToken,
    requestUri: 'http://localhost',
    postBody: new URLSearchParams({ providerId: 'google.com', id_token: JSON.stringify(profile) }).toString(),
  });
}

async function authRequest(method, fields) {
  const response = await fetch(`${authUrl}/accounts:${method}?key=emulator-test`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ...fields, returnSecureToken: true }),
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

function createProfile(path, { user, fields = {} }) {
  const headers = { 'Content-Type': 'application/json' };
  if (user) headers.Authorization = `Bearer ${user.idToken}`;
  return fetch(`${documentsUrl}:commit`, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      writes: [{
        update: { name: `${databasePath}/documents/${path}`, fields },
        currentDocument: { exists: false },
      }],
    }),
  });
}

function profileFields(user) {
  const payload = JSON.parse(Buffer.from(user.idToken.split('.')[1], 'base64url').toString());
  const loginTime = { timestampValue: new Date(payload.auth_time * 1000).toISOString() };
  return {
    name: { stringValue: 'GigFire worker' },
    email: { stringValue: payload.email },
    photoUrl: { nullValue: null },
    loginType: { stringValue: 'email/password' },
    createdAt: loginTime,
    lastLogin: loginTime,
  };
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
