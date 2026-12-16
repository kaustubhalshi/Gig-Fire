abstract interface class AuthRepository {
  Stream<String?> watchUserId();

  Future<AuthProfileSession> readProfileSession(String uid);

  Future<void> signIn({required String email, required String password});

  Future<void> register({
    required String name,
    required String email,
    required String password,
  });

  Future<void> signInWithGoogle();

  Future<AccountSignInMethods> readSignInMethods();

  Future<bool> linkGoogle();

  Future<bool> setEmailPassword(String password);

  Future<void> sendEmailVerification();

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}

enum AuthLoginType { google, emailPassword }

typedef AuthProfileSession = ({
  String uid,
  String email,
  String? photoUrl,
  AuthLoginType loginType,
  DateTime authenticatedAt,
  String? name,
});

typedef AccountSignInMethods = ({
  String email,
  bool emailVerified,
  bool passwordLinked,
  bool googleLinked,
});

enum AuthFailure {
  invalidCredentials,
  invalidEmail,
  weakPassword,
  emailInUse,
  disabledAccount,
  network,
  rateLimited,
  signInMethodConflict,
  linkGoogleFirst,
  googleEmailMismatch,
  credentialInUse,
  googleUnavailable,
  unavailable,
  unknown,
}

final class AuthException implements Exception {
  const AuthException(this.failure);

  final AuthFailure failure;
}
