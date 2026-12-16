import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/shared_list_repository.dart';

typedef SharedListsState = ({
  List<SharedTaskList>? lists,
  bool loadFailed,
  bool busy,
  String? issue,
});

class SharedListsCubit extends Cubit<SharedListsState> {
  SharedListsCubit(this._repository, this._uid)
    : super((lists: null, loadFailed: false, busy: false, issue: null)) {
    _watch();
  }

  final SharedListRepository _repository;
  final String _uid;
  StreamSubscription<List<SharedTaskList>>? _subscription;

  void _watch() {
    _subscription = _repository
        .watchLists(_uid)
        .listen(
          (lists) => emit((
            lists: lists,
            loadFailed: false,
            busy: state.busy,
            issue: state.issue,
          )),
          onError: (Object _) => emit((
            lists: state.lists,
            loadFailed: true,
            busy: state.busy,
            issue: state.issue,
          )),
        );
  }

  Future<void> retry() async {
    emit((
      lists: state.lists,
      loadFailed: false,
      busy: state.busy,
      issue: state.issue,
    ));
    await _subscription?.cancel();
    if (!isClosed) _watch();
  }

  Future<String?> create(String name) => _submit(
    () => _repository.createList(_uid, name),
    'Couldn’t create the shared list. Try again.',
  );

  Future<String?> join(String code) => _submit(
    () => _repository.joinList(_uid, code),
    'Couldn’t join the shared list. Check your connection and try again.',
  );

  Future<String?> _submit(
    Future<String> Function() operation,
    String fallback,
  ) async {
    if (isClosed || state.busy) return null;
    emit((
      lists: state.lists,
      loadFailed: state.loadFailed,
      busy: true,
      issue: null,
    ));
    String? issue;
    try {
      return await operation();
    } on InvalidSharedInvite {
      issue =
          'This invite is invalid, expired, or already used. Ask the owner for a new code.';
    } on Exception {
      issue = fallback;
    } finally {
      if (!isClosed) {
        emit((
          lists: state.lists,
          loadFailed: state.loadFailed,
          busy: false,
          issue: issue,
        ));
      }
    }
    return null;
  }

  @override
  Future<void> close() async {
    final cancellation = _subscription?.cancel();
    await super.close();
    await cancellation;
  }
}
