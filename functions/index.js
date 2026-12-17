const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { logger } = require('firebase-functions');
const { onCall } = require('firebase-functions/v2/https');
const { createWelcomeHandler, createWelcomeReservation } = require('./welcome');

initializeApp();

exports.sendSignInWelcome = onCall(
  { region: 'asia-south1', timeoutSeconds: 30 },
  createWelcomeHandler({
    reserve: createWelcomeReservation(getFirestore()),
    send: (message) => getMessaging().send(message),
    logFailure: (code) => logger.warn('Unable to send GigFire sign-in welcome', { code }),
  }),
);
