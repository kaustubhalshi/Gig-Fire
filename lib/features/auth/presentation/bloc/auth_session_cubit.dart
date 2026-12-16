import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/auth_repository.dart';
import '../../domain/user_profile_repository.dart';

enum AuthSessionStatus { checking, signedOut, signedIn }

enum UserProfileStatus {
  idle,
  syncing,
  nameRequired,
  savingName,
  nameSaveFailed,
  ready,
  failed,
}

typedef AuthSessionState = ({
  AuthSessionStatus status,
  UserProfileStatus profile,
});

class AuthSessionCubit extends Cubit<AuthSessionState> {
  AuthSessionCubit(this._auth, this._profiles)
    : super((
        status: AuthSessionStatus.checking,
        profile: UserProfileStatus.idle,
      )) {
    _subscription = _auth.watchUserId().listen(
      _onUserChanged,
      onError: (Object _) => _onUserChanged(null),
    );
  }

  final AuthRepository _auth;
  final UserProfileRepository _profiles;
  late final StreamSubscription<String?> _subscription;
  String? _uid;
  Object? _profileAttempt;

  String? get uid => _uid;

  void _onUserChanged(String? uid) {
    _uid = uid;
    _profileAttempt = null;
    emit((
      status: uid == null
          ? AuthSessionStatus.signedOut
          : AuthSessionStatus.signedIn,
      profile: UserProfileStatus.idle,
    ));
    if (uid != null) unawaited(syncUserProfile());
  }

  Future<void> syncUserProfile({String? name}) async {
    final uid = _uid;
    if (uid == null ||
        state.profile == UserProfileStatus.syncing ||
        state.profile == UserProfileStatus.savingName ||
        state.profile == UserProfileStatus.ready) {
      return;
    }

    final attempt = Object();
    _profileAttempt = attempt;
    emit((
      status: AuthSessionStatus.signedIn,
      profile: name == null
          ? UserProfileStatus.syncing
          : UserProfileStatus.savingName,
    ));

    var result = UserProfileStatus.ready;
    try {
      final session = await _auth.readProfileSession(uid);
      if (!identical(_profileAttempt, attempt)) return;
      final synced = await _profiles.syncLogin(session, name: name);
      if (synced == UserProfileSyncResult.nameRequired) {
        result = UserProfileStatus.nameRequired;
      }
    } on Exception {
      result = name == null
          ? UserProfileStatus.failed
          : UserProfileStatus.nameSaveFailed;
    }

    if (!isClosed && identical(_profileAttempt, attempt)) {
      emit((status: AuthSessionStatus.signedIn, profile: result));
    }
  }

  @override
  Future<void> close() async {
    _profileAttempt = null;
    await _subscription.cancel();
    return super.close();
  }
}
