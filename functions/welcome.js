const { createHash } = require('node:crypto');
const { HttpsError } = require('firebase-functions/v2/https');

const signInWindowMs = 10 * 60 * 1000;
const rateWindowMs = 60 * 1000;
const maxWelcomesPerMinute = 6;
const supportedProviders = new Set(['google.com', 'password']);

function hash(value) {
  return createHash('sha256').update(value).digest('hex');
}

function createWelcomeReservation(firestore) {
  return async ({ uid, authTime, tokenHash, now }) => {
    const state = firestore.collection('signInWelcomeState').doc(hash(uid));
    return firestore.runTransaction(async (transaction) => {
      const snapshot = await transaction.get(state);
      const attempts = (snapshot.get('attempts') ?? [])
        .filter((attempt) => now - attempt.at < signInWindowMs);

      if (attempts.some((attempt) => attempt.authTime === authTime && attempt.tokenHash === tokenHash)) {
        return false;
      }
      if (attempts.filter((attempt) => now - attempt.at < rateWindowMs).length >= maxWelcomesPerMinute) {
        throw new HttpsError('resource-exhausted', 'Too many sign-in notifications.');
      }

      // Reserve before sending so concurrent requests cannot send the same welcome.
      transaction.set(state, { attempts: [...attempts, { at: now, authTime, tokenHash }] });
      return true;
    });
  };
}

function createWelcomeHandler({ reserve, send, logFailure, now = Date.now }) {
  return async (request) => {
    const auth = request.auth;
    if (!auth) throw new HttpsError('unauthenticated', 'Sign in to GigFire first.');

    const { uid, token } = request.data ?? {};
    if (uid !== auth.uid) throw new HttpsError('permission-denied', 'The sign-in session changed.');
    if (typeof token !== 'string' || token.length === 0 || token.length > 4096 || /\s/.test(token)) {
      throw new HttpsError('invalid-argument', 'A valid device registration token is required.');
    }

    const authTime = auth.token.auth_time;
    const requestedAt = now();
    const age = requestedAt - authTime * 1000;
    if (!supportedProviders.has(auth.token.firebase?.sign_in_provider) ||
        !Number.isInteger(authTime) || age < -rateWindowMs || age >= signInWindowMs) {
      throw new HttpsError('failed-precondition', 'A recent GigFire sign-in is required.');
    }

    const reserved = await reserve({ uid: auth.uid, authTime, tokenHash: hash(token), now: requestedAt });
    if (!reserved) return { sent: false };

    try {
      await send({
        token,
        notification: {
          title: 'Welcome to GigFire!',
          body: 'Discover features and make your everyday tasks easier.',
        },
        android: {
          restrictedPackageName: 'com.kaustubh.gigfire',
          priority: 'high',
          ttl: rateWindowMs,
          notification: { channelId: 'gigfire_updates' },
        },
      });
      return { sent: true };
    } catch (error) {
      if (error.code === 'messaging/registration-token-not-registered' ||
          error.code === 'messaging/invalid-registration-token') {
        return { sent: false };
      }
      logFailure(error.code ?? 'unknown');
      throw new HttpsError('unavailable', 'The welcome notification could not be sent.');
    }
  };
}

module.exports = { createWelcomeHandler, createWelcomeReservation };
