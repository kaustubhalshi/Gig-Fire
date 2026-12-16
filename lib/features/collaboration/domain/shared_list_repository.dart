import '../../tasks/domain/task_repository.dart';

const maxSharedListNameLength = 80;

class SharedTaskList {
  const SharedTaskList({
    required this.id,
    required this.name,
    required this.ownerUid,
    required this.members,
  });

  final String id;
  final String name;
  final String ownerUid;
  final Map<String, String> members;
}

typedef SharedListInvite = ({String code, DateTime expiresAt});

class InvalidSharedInvite implements Exception {
  const InvalidSharedInvite();
}

abstract interface class SharedListRepository {
  Stream<List<SharedTaskList>> watchLists(String uid);

  Stream<SharedTaskList?> watchList(String uid, String listId);

  TaskRepository tasksFor(String listId);

  Future<String> createList(String uid, String name);

  Future<void> renameList(String listId, String name);

  Future<SharedListInvite> createInvite(String uid, String listId);

  Future<void> revokeInvite(String code);

  Future<String> joinList(String uid, String code);

  Future<void> removeMember(String listId, String memberUid);
}
