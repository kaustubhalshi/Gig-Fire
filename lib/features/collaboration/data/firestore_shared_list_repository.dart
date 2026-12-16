import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../tasks/data/firestore_task_repository.dart';
import '../../tasks/domain/task_repository.dart';
import '../domain/shared_list_repository.dart';

class FirestoreSharedListRepository implements SharedListRepository {
  const FirestoreSharedListRepository();

  FirebaseFirestore get _store => FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _lists =>
      _store.collection('sharedLists');

  CollectionReference<Map<String, dynamic>> get _invites =>
      _store.collection('sharedListInvites');

  @override
  Stream<List<SharedTaskList>> watchLists(String uid) async* {
    yield* _lists
        .where('memberUids', arrayContains: uid)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => _readList(doc.id, doc.data())).toList()
                ..sort(
                  (first, second) => first.name.toLowerCase().compareTo(
                    second.name.toLowerCase(),
                  ),
                ),
        );
  }

  @override
  Stream<SharedTaskList?> watchList(String uid, String listId) async* {
    var checkedAccess = false;
    await for (final snapshot
        in _lists.doc(listId).snapshots(includeMetadataChanges: true)) {
      if (!checkedAccess && snapshot.metadata.isFromCache) continue;
      checkedAccess = true;
      final data = snapshot.data();
      if (data == null || !(data['memberUids'] as List).contains(uid)) {
        yield null;
      } else {
        yield _readList(snapshot.id, data);
      }
    }
  }

  @override
  TaskRepository tasksFor(String listId) =>
      FirestoreTaskRepository(sharedListId: listId);

  @override
  Future<String> createList(String uid, String name) async {
    final doc = _lists.doc();
    final memberName = _currentName(uid);
    await _store.runTransaction((transaction) async {
      transaction.set(doc, {
        'name': name,
        'ownerUid': uid,
        'memberUids': [uid],
        'memberNames': {uid: memberName},
      });
    });
    return doc.id;
  }

  @override
  Future<void> renameList(String listId, String name) =>
      _store.runTransaction((transaction) async {
        transaction.update(_lists.doc(listId), {'name': name});
      });

  @override
  Future<SharedListInvite> createInvite(String uid, String listId) async {
    final doc = _invites.doc();
    final expiresAt = DateTime.now().add(const Duration(hours: 24));
    await _store.runTransaction((transaction) async {
      transaction.set(doc, {
        'createdBy': uid,
        'listId': listId,
        'expiresAt': Timestamp.fromDate(expiresAt),
      });
    });
    return (code: doc.id, expiresAt: expiresAt);
  }

  @override
  Future<void> revokeInvite(String code) =>
      _store.runTransaction((transaction) async {
        transaction.delete(_invites.doc(code));
      });

  @override
  Future<String> joinList(String uid, String code) async {
    if (!RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(code)) {
      throw const InvalidSharedInvite();
    }
    final memberName = _currentName(uid);
    final invite = _invites.doc(code);
    try {
      return await _store.runTransaction((transaction) async {
        final data = (await transaction.get(invite)).data();
        final listId = data?['listId'];
        if (data == null ||
            listId is! String ||
            data.containsKey('acceptedBy')) {
          throw const InvalidSharedInvite();
        }
        transaction.update(_lists.doc(listId), {
          'memberUids': FieldValue.arrayUnion([uid]),
          FieldPath(['memberNames', uid]): memberName,
          'lastInviteCode': code,
        });
        transaction.update(invite, {'acceptedBy': uid});
        return listId;
      });
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied' || error.code == 'not-found') {
        throw const InvalidSharedInvite();
      }
      rethrow;
    }
  }

  @override
  Future<void> removeMember(String listId, String memberUid) =>
      _store.runTransaction((transaction) async {
        transaction.update(_lists.doc(listId), {
          'memberUids': FieldValue.arrayRemove([memberUid]),
          FieldPath(['memberNames', memberUid]): FieldValue.delete(),
        });
      });

  String _currentName(String uid) {
    final user = FirebaseAuth.instance.currentUser;
    if (user?.uid != uid) throw FirebaseAuthException(code: 'user-mismatch');
    final name = user?.displayName?.trim();
    return name != null && name.isNotEmpty && name.length <= 120
        ? name
        : 'Collaborator';
  }

  SharedTaskList _readList(String id, Map<String, dynamic> data) =>
      SharedTaskList(
        id: id,
        name: data['name'] as String,
        ownerUid: data['ownerUid'] as String,
        members: Map<String, String>.unmodifiable(data['memberNames'] as Map),
      );
}
