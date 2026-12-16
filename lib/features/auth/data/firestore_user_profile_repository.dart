import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../domain/auth_repository.dart';
import '../domain/user_profile_repository.dart';

class FirestoreUserProfileRepository implements UserProfileRepository {
  const FirestoreUserProfileRepository();

  DocumentReference<Map<String, dynamic>> _profile(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  @override
  Future<UserProfileSyncResult> syncLogin(
    AuthProfileSession session, {
    String? name,
  }) {
    final firestore = FirebaseFirestore.instance;
    final document = _profile(session.uid);
    final lastLogin = Timestamp.fromDate(session.authenticatedAt);
    final loginType = switch (session.loginType) {
      AuthLoginType.google => 'google',
      AuthLoginType.emailPassword => 'email/password',
    };

    return firestore.runTransaction<UserProfileSyncResult>((transaction) async {
      final existing = (await transaction.get(document)).data();
      final existingName = _usableName(existing?['name']);
      final providerName = _usableName(session.name);
      final chosenName = session.loginType == AuthLoginType.google
          ? providerName ?? _usableName(name) ?? existingName
          : _usableName(name) ?? existingName ?? providerName;
      if (chosenName == null) return UserProfileSyncResult.nameRequired;

      final previousLogin = existing?['lastLogin'];
      if (previousLogin is Timestamp &&
          previousLogin.compareTo(lastLogin) > 0) {
        return UserProfileSyncResult.saved;
      }

      final createdAt = existing?['createdAt'];
      final photoUrl =
          _usablePhotoUrl(existing?['photoUrl']) ??
          _usablePhotoUrl(session.photoUrl);
      if (previousLogin == lastLogin &&
          createdAt is Timestamp &&
          existing?['name'] == chosenName &&
          existing?['loginType'] == loginType &&
          existing?['email'] == session.email &&
          existing?.containsKey('photoUrl') == true &&
          existing?['photoUrl'] == photoUrl) {
        return UserProfileSyncResult.saved;
      }

      transaction.set(document, {
        'name': chosenName,
        'email': session.email,
        'photoUrl': photoUrl,
        'loginType': loginType,
        'lastLogin': lastLogin,
        if (createdAt == null) 'createdAt': lastLogin,
      }, SetOptions(merge: true));
      return UserProfileSyncResult.saved;
    });
  }

  @override
  Stream<String?> watchPhotoUrl(String uid) => _profile(uid).snapshots().map(
    (snapshot) => _usablePhotoUrl(snapshot.data()?['photoUrl']),
  );

  @override
  Future<void> uploadProfilePhoto(String uid, Uint8List bytes) async {
    if (bytes.length > maxProfilePhotoBytes) throw ProfilePhotoIssue.tooLarge;
    final header = String.fromCharCodes(bytes.take(12));
    final contentType = switch (header) {
      _ when header.startsWith('\xff\xd8\xff') => 'image/jpeg',
      _ when header.startsWith('\x89PNG\r\n\x1a\n') => 'image/png',
      _
          when header.length == 12 &&
              header.startsWith('RIFF') &&
              header.endsWith('WEBP') =>
        'image/webp',
      _ => throw ProfilePhotoIssue.unsupportedImage,
    };

    final fileId = FirebaseFirestore.instance.collection('users').doc().id;
    final image = FirebaseStorage.instance.ref('profilePhotos/$uid/$fileId');
    await image.putData(bytes, SettableMetadata(contentType: contentType));
    final url = await image.getDownloadURL();
    await _profile(uid).update({'photoUrl': url});
  }

  String? _usablePhotoUrl(Object? value) {
    if (value is! String || value.length > 2048) return null;
    final uri = Uri.tryParse(value);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? value
        : null;
  }

  String? _usableName(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty || trimmed.length > maxProfileNameLength
        ? null
        : trimmed;
  }
}
