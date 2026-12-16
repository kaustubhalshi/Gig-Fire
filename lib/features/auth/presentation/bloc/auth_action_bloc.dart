import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/auth_repository.dart';

sealed class AuthRequested {
  const AuthRequested();
}

final class EmailAuthRequested extends AuthRequested {
  const EmailAuthRequested({
    required this.email,
    required this.password,
    this.registrationName,
  });

  final String email;
  final String password;
  final String? registrationName;
}

final class GoogleAuthRequested extends AuthRequested {
  const GoogleAuthRequested();
}

final class PasswordResetRequested extends AuthRequested {
  const PasswordResetRequested(this.email);

  final String email;
}

final class SignOutRequested extends AuthRequested {
  const SignOutRequested();
}

enum AuthActionStatus { idle, busy, succeeded, failed }

typedef AuthActionState = ({AuthActionStatus status, AuthFailure? failure});

class AuthActionBloc extends Bloc<AuthRequested, AuthActionState> {
  AuthActionBloc(this._repository)
    : super((status: AuthActionStatus.idle, failure: null)) {
    on<AuthRequested>(_onRequested);
  }

  final AuthRepository _repository;

  Future<void> _onRequested(
    AuthRequested event,
    Emitter<AuthActionState> emit,
  ) async {
    if (state.status == AuthActionStatus.busy) return;
    emit((status: AuthActionStatus.busy, failure: null));

    try {
      switch (event) {
        case EmailAuthRequested(
          :final email,
          :final password,
          :final registrationName,
        ):
          if (registrationName != null) {
            await _repository.register(
              name: registrationName,
              email: email,
              password: password,
            );
          } else {
            await _repository.signIn(email: email, password: password);
          }
        case GoogleAuthRequested():
          await _repository.signInWithGoogle();
        case PasswordResetRequested(:final email):
          await _repository.sendPasswordReset(email);
        case SignOutRequested():
          await _repository.signOut();
      }
      emit((status: AuthActionStatus.succeeded, failure: null));
    } on AuthException catch (error) {
      emit((status: AuthActionStatus.failed, failure: error.failure));
    } on Exception {
      emit((status: AuthActionStatus.failed, failure: AuthFailure.unknown));
    }
  }
}
