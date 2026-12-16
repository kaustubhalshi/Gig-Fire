import 'dart:typed_data';

import 'auth_repository.dart';

const maxProfileNameLength = 120;
const maxProfilePhotoBytes = 5 * 1024 * 1024;

enum UserProfileSyncResult { saved, nameRequired }

enum ProfilePhotoIssue implements Exception { unsupportedImage, tooLarge }

abstract interface class UserProfileRepository {
  Future<UserProfileSyncResult> syncLogin(
    AuthProfileSession session, {
    String? name,
  });

  Stream<String?> watchPhotoUrl(String uid);

  Future<void> uploadProfilePhoto(String uid, Uint8List bytes);
}
