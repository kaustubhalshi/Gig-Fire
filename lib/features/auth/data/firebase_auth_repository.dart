import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._preferences);

  final SharedPreferencesAsync _preferences;
  late final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _google = GoogleSignIn.instance;
  late final Future<void> _googleReady = _google.initialize();
  final _knownPasswordAccounts = <String, bool>{};
  Future<void>? _registration;

  User get _currentUser =>
      _auth.currentUser ?? (throw const AuthException(AuthFailure.unavailable));

  @override
  Stream<String?> watchUserId() async* {
    if (Firebase.apps.isEmpty) {
      yield null;
      return;
    }
    yield* _auth.authStateChanges().map((user) => user?.uid).distinct();
  }

  @override
  Future<AuthProfileSession> readProfileSession(String uid) async {
    final registration = _registration;
    if (registration != null) {
      try {
        await registration;
      } on AuthException {
        // A signed-in account can still complete its profile in the app.
      }
    }

    final user = _auth.currentUser;
    if (user == null || user.uid != uid) {
      throw const AuthException(AuthFailure.unavailable);
    }

    final token = await user.getIdTokenResult();
    final authenticatedAt = token.authTime;
    final loginType = switch (token.signInProvider) {
      'google.com' => AuthLoginType.google,
      'password' => AuthLoginType.emailPassword,
      _ => throw const AuthException(AuthFailure.unavailable),
    };
    if (authenticatedAt == null || _auth.currentUser?.uid != uid) {
      throw const AuthException(AuthFailure.unavailable);
    }

    final googleProfile = loginType == AuthLoginType.google
        ? user.providerData
              .where((info) => info.providerId == 'google.com')
              .firstOrNull
        : null;
    final email = user.email;
    if (email == null || email.isEmpty) {
      throw const AuthException(AuthFailure.unavailable);
    }
    return (
      uid: uid,
      email: email,
      photoUrl: googleProfile?.photoURL ?? user.photoURL,
      loginType: loginType,
      authenticatedAt: authenticatedAt,
      name: googleProfile?.displayName ?? user.displayName,
    );
  }

  @override
  Future<void> signIn({required String email, required String password}) {
    return _withFirebase(() async {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      await _rememberPasswordAccount(credential.user);
    });
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final registration = _withFirebase(() async {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await _rememberPasswordAccount(credential.user);
      await credential.user?.updateDisplayName(name.trim());
    });
    _registration = registration;
    try {
      await registration;
    } finally {
      if (identical(_registration, registration)) _registration = null;
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    if (Firebase.apps.isEmpty) {
      throw const AuthException(AuthFailure.unavailable);
    }

    return _withFirebase(() async {
      final google = await _chooseGoogleAccount();
      if (google == null) return;
      if (await _requiresGoogleLink(google.email)) {
        throw const AuthException(AuthFailure.linkGoogleFirst);
      }
      await _auth.signInWithCredential(google.credential);
    });
  }

  @override
  Future<AccountSignInMethods> readSignInMethods() async {
    final user = _currentUser;
    return (
      email: user.email ?? '',
      emailVerified: user.emailVerified,
      passwordLinked: _hasProvider(user, 'password'),
      googleLinked: _hasProvider(user, 'google.com'),
    );
  }

  @override
  Future<bool> linkGoogle() => _withFirebase(() async {
    final user = _currentUser;
    final google = await _chooseGoogleAccount();
    if (google == null) return false;
    _verifyGoogleMatchesUser(user, google.email);
    final result = await user.linkWithCredential(google.credential);
    await _rememberPasswordAccount(result.user);
    return true;
  });

  @override
  Future<bool> setEmailPassword(String password) => _withFirebase(() async {
    final user = _currentUser;
    final google = await _chooseGoogleAccount();
    if (google == null) return false;
    _verifyGoogleMatchesUser(user, google.email);
    final result = await user.reauthenticateWithCredential(google.credential);
    final current = result.user;
    if (current == null) throw const AuthException(AuthFailure.unavailable);
    _verifyGoogleMatchesUser(current, google.email);
    // The authenticated account gains a password without an email change.
    await current.updatePassword(password);
    return true;
  });

  @override
  Future<void> sendEmailVerification() => _withFirebase(() async {
    await _currentUser.sendEmailVerification();
  });

  Future<({String email, OAuthCredential credential})?>
  _chooseGoogleAccount() async {
    try {
      await _googleReady;
      final account = await _google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException(AuthFailure.googleUnavailable);
      }
      return (
        email: account.email,
        credential: GoogleAuthProvider.credential(idToken: idToken),
      );
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      throw const AuthException(AuthFailure.googleUnavailable);
    }
  }

  void _verifyGoogleMatchesUser(User user, String googleEmail) {
    if (_auth.currentUser?.uid != user.uid) {
      throw const AuthException(AuthFailure.unavailable);
    }
    if (user.email?.trim().toLowerCase() != googleEmail.trim().toLowerCase()) {
      throw const AuthException(AuthFailure.googleEmailMismatch);
    }
  }

  bool _hasProvider(User user, String id) =>
      user.providerData.any((provider) => provider.providerId == id);

  String _passwordProtectionKey(String email) =>
      'protectPassword:${email.trim().toLowerCase()}';

  Future<bool> _requiresGoogleLink(String email) async {
    final key = _passwordProtectionKey(email);
    try {
      return _knownPasswordAccounts[key] ??
          await _preferences.getBool(key) ??
          false;
    } on Exception {
      return false;
    }
  }

  Future<void> _rememberPasswordAccount(User? user) async {
    final email = user?.email;
    if (user == null || email == null) return;
    final key = _passwordProtectionKey(email);
    final requiresLink =
        _hasProvider(user, 'password') &&
        !_hasProvider(user, 'google.com') &&
        !user.emailVerified;
    _knownPasswordAccounts[key] = requiresLink;
    try {
      if (requiresLink) {
        await _preferences.setBool(key, true);
      } else {
        await _preferences.remove(key);
      }
    } on Exception {
      // The current app session can still use the in-memory value.
    }
  }

  @override
  Future<void> sendPasswordReset(String email) {
    return _withFirebase(() async {
      try {
        await _auth.sendPasswordResetEmail(email: email);
      } on FirebaseAuthException catch (error) {
        // Show the same confirmation for known and unknown addresses.
        if (error.code != 'user-not-found') rethrow;
      }
    });
  }

  @override
  Future<void> signOut() {
    return _withFirebase(() async {
      final user = _auth.currentUser;
      if (user != null &&
          _hasProvider(user, 'password') &&
          !_hasProvider(user, 'google.com')) {
        try {
          await user.reload();
        } on FirebaseAuthException {
          // Keep the cached verification state if offline.
        }
        if (_auth.currentUser?.uid == user.uid) {
          await _rememberPasswordAccount(_auth.currentUser);
        }
      }
      final usesGoogle = _auth.currentUser?.providerData.any(
        (provider) => provider.providerId == GoogleAuthProvider.PROVIDER_ID,
      );
      if (usesGoogle == true) {
        try {
          await _googleReady;
          await _google.signOut();
        } on Exception {
          // Clear the Firebase session even if Google’s local cleanup fails.
        }
      }
      await _auth.signOut();
    });
  }

  Future<T> _withFirebase<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on FirebaseException catch (error) {
      final failure = switch (error.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => AuthFailure.invalidCredentials,
        'invalid-email' => AuthFailure.invalidEmail,
        'weak-password' ||
        'password-does-not-meet-requirements' => AuthFailure.weakPassword,
        'email-already-in-use' => AuthFailure.emailInUse,
        'user-disabled' => AuthFailure.disabledAccount,
        'network-request-failed' => AuthFailure.network,
        'too-many-requests' => AuthFailure.rateLimited,
        'account-exists-with-different-credential' =>
          AuthFailure.signInMethodConflict,
        'credential-already-in-use' ||
        'provider-already-linked' => AuthFailure.credentialInUse,
        'operation-not-allowed' ||
        'no-app' ||
        'not-initialized' => AuthFailure.unavailable,
        _ => AuthFailure.unknown,
      };
      throw AuthException(failure);
    }
  }
}
