import '../domain/auth_repository.dart';

String authFailureMessage(AuthFailure failure) => switch (failure) {
  AuthFailure.invalidCredentials =>
    'That email and password don’t match. If you already use Google for this account, sign in with Google and set an email password in Settings.',
  AuthFailure.invalidEmail => 'Enter a valid email address.',
  AuthFailure.weakPassword => 'Choose a stronger password and try again.',
  AuthFailure.emailInUse =>
    'An account already uses that email. Log in or reset your password.',
  AuthFailure.disabledAccount => 'This account is disabled.',
  AuthFailure.network => 'Check your internet connection and try again.',
  AuthFailure.rateLimited => 'Too many attempts. Wait a moment and try again.',
  AuthFailure.signInMethodConflict || AuthFailure.linkGoogleFirst =>
    'Sign in with your password, then choose Link Google in Settings to keep both methods on the same account.',
  AuthFailure.googleEmailMismatch =>
    'Choose the Google account that uses your GigFire email address.',
  AuthFailure.credentialInUse =>
    'That sign-in method is already linked. Check your account and try again.',
  AuthFailure.googleUnavailable =>
    'Google sign-in didn’t finish. Try again or sign in with email.',
  AuthFailure.unavailable =>
    'Sign-in is unavailable right now. Try again later.',
  AuthFailure.unknown => 'Something went wrong. Try again.',
};
