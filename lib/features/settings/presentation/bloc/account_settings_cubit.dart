import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../auth/domain/auth_repository.dart';
import '../../../auth/domain/user_profile_repository.dart';
import '../../../auth/presentation/auth_failure_message.dart';

typedef AccountSettingsState = ({
  AccountSignInMethods? methods,
  bool busy,
  String? message,
  bool failed,
});

class AccountSettingsCubit extends Cubit<AccountSettingsState> {
  AccountSettingsCubit(this._auth, this._profiles, this._uid)
    : super((methods: null, busy: false, message: null, failed: false));

  final AuthRepository _auth;
  final UserProfileRepository _profiles;
  final String _uid;
  final _picker = ImagePicker();

  late final photoUrl = _profiles.watchPhotoUrl(_uid);

  Future<void> load() => _run(() async => null);

  Future<void> changePhoto() => _run(() async {
    final photo = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (photo == null || isClosed) return null;
    if (await photo.length() > maxProfilePhotoBytes) {
      throw ProfilePhotoIssue.tooLarge;
    }
    final bytes = await photo.readAsBytes();
    if (isClosed) return null;
    await _profiles.uploadProfilePhoto(_uid, bytes);
    return 'Profile photo updated.';
  }, fallback: 'Couldn’t upload your profile photo. Try again.');

  Future<void> linkGoogle() => _run(() async {
    if (!await _auth.linkGoogle()) return null;
    return 'Google is linked to this account.';
  });

  Future<void> setPassword(String password) => _run(() async {
    if (!await _auth.setEmailPassword(password)) return null;
    return 'You can now sign in with Google or your email and password.';
  });

  Future<void> verifyEmail() => _run(() async {
    await _auth.sendEmailVerification();
    return 'Check your inbox for a link to verify your email.';
  });

  Future<void> _run(
    Future<String?> Function() action, {
    String fallback = 'Couldn’t update your account. Try again.',
  }) async {
    if (isClosed || state.busy) return;
    var methods = state.methods;
    emit((methods: methods, busy: true, message: null, failed: false));
    String? message;
    var failed = false;
    try {
      message = await action();
      if (isClosed) return;
      methods = await _auth.readSignInMethods();
    } on AuthException catch (error) {
      failed = true;
      message = authFailureMessage(error.failure);
    } on ProfilePhotoIssue catch (issue) {
      failed = true;
      message = switch (issue) {
        ProfilePhotoIssue.tooLarge => 'Choose a photo smaller than 5 MB.',
        ProfilePhotoIssue.unsupportedImage =>
          'Choose a JPEG, PNG, or WebP photo.',
      };
    } on Exception {
      failed = true;
      message = fallback;
    }
    if (!isClosed) {
      emit((methods: methods, busy: false, message: message, failed: failed));
    }
  }
}
