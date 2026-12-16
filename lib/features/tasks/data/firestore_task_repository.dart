import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/task.dart';
import '../domain/task_repository.dart';

class FirestoreTaskRepository implements TaskRepository {
  const FirestoreTaskRepository({this.sharedListId});

  final String? sharedListId;

  CollectionReference<Map<String, dynamic>> _tasks(String uid) {
    final firestore = FirebaseFirestore.instance;
    final listId = sharedListId;
    final list = listId == null
        ? firestore
              .collection('users')
              .doc(uid)
              .collection('lists')
              .doc('personal')
        : firestore.collection('sharedLists').doc(listId);
    return list.collection('tasks');
  }

  @override
  Stream<TaskFeed> watchTasks(String uid) async* {
    yield* _tasks(uid)
        .orderBy('dueDate')
        .snapshots(includeMetadataChanges: true)
        .map(
          (snapshot) => (
            tasks: List.unmodifiable(snapshot.docs.map(_readTask)),
            fromCache: snapshot.metadata.isFromCache,
            hasPendingWrites: snapshot.metadata.hasPendingWrites,
          ),
        );
  }

  @override
  Future<void> createTask(String uid, TaskDetails details) async {
    await _tasks(uid).doc().set({
      ..._fields(details),
      'completed': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> updateTask(
    String uid,
    String taskId,
    TaskDetails details,
  ) async {
    await _tasks(uid).doc(taskId).update(_fields(details));
  }

  @override
  Future<void> setCompleted(String uid, String taskId, bool completed) async {
    await _tasks(uid).doc(taskId).update({
      'completed': completed,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> deleteTask(String uid, String taskId) async {
    await _tasks(uid).doc(taskId).delete();
  }

  Map<String, Object> _fields(TaskDetails details) => {
    'title': details.title,
    'description': details.description,
    'dueDate': _dateKey(details.dueDate),
    'priority': details.priority.name,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  GigTask _readTask(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final title = data['title'];
    final description = data['description'];
    final date = data['dueDate'];
    final priority = data['priority'];
    final completed = data['completed'];
    final dueDate = date is String ? DateTime.tryParse(date) : null;
    if (title is! String ||
        description is! String ||
        dueDate == null ||
        _dateKey(dueDate) != date ||
        completed is! bool) {
      throw const FormatException('Invalid task fields');
    }

    return GigTask(
      id: document.id,
      completed: completed,
      details: (
        title: title,
        description: description,
        dueDate: dueDate,
        priority: TaskPriority.values.byName(priority as String),
      ),
    );
  }

  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
