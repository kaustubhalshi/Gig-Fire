import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/page_content.dart';
import '../../auth/presentation/bloc/auth_session_cubit.dart';
import '../domain/shared_list_repository.dart';
import 'shared_list_dialogs.dart';
import 'shared_lists_cubit.dart';

class SharedListsPage extends StatelessWidget {
  const SharedListsPage({required this.onOpenList, super.key});

  final ValueChanged<String> onOpenList;

  @override
  Widget build(BuildContext context) {
    final uid = context.select((AuthSessionCubit session) => session.uid);
    if (uid == null) return const Scaffold();

    return BlocProvider(
      key: ValueKey(uid),
      create: (context) =>
          SharedListsCubit(context.read<SharedListRepository>(), uid),
      child: _SharedListsView(uid: uid, onOpenList: onOpenList),
    );
  }
}

class _SharedListsView extends StatelessWidget {
  const _SharedListsView({required this.uid, required this.onOpenList});

  final String uid;
  final ValueChanged<String> onOpenList;

  Future<void> _openAfter(BuildContext context, Future<String?> id) async {
    final listId = await id;
    if (context.mounted && listId != null) onOpenList(listId);
  }

  Future<void> _create(BuildContext context) async {
    final name = await askForSharedListName(context);
    if (context.mounted && name != null) {
      await _openAfter(context, context.read<SharedListsCubit>().create(name));
    }
  }

  Future<void> _join(BuildContext context) async {
    final code = await askForInviteCode(context);
    if (context.mounted && code != null) {
      await _openAfter(context, context.read<SharedListsCubit>().join(code));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<SharedListsCubit, SharedListsState>(
      builder: (context, state) {
        final lists = state.lists;
        return Scaffold(
          appBar: AppBar(title: const Text('Shared lists')),
          body: PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: state.busy ? null : () => _create(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('New shared list'),
                    ),
                    OutlinedButton.icon(
                      onPressed: state.busy ? null : () => _join(context),
                      icon: const Icon(Icons.key_rounded),
                      label: const Text('Join with code'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (state.busy || (lists == null && !state.loadFailed))
                  const LinearProgressIndicator(
                    semanticsLabel: 'Loading shared lists',
                  ),
                if (state.issue case final issue?)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      issue,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                if (state.loadFailed) ...[
                  const Text('Couldn’t load shared lists.'),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: context.read<SharedListsCubit>().retry,
                      child: const Text('Retry'),
                    ),
                  ),
                ],
                if (lists != null && lists.isEmpty && !state.busy)
                  Card.outlined(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.group_outlined,
                            color: theme.colorScheme.primary,
                            size: 32,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No shared lists yet',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Create a list to invite someone, or join with a code.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                for (final list in lists ?? const <SharedTaskList>[])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card.outlined(
                      child: ListTile(
                        leading: const Icon(Icons.groups_outlined),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        title: Text(list.name),
                        subtitle: Text(
                          '${list.ownerUid == uid ? 'Owner' : 'Editor'} · ${list.members.length} ${list.members.length == 1 ? 'member' : 'members'}',
                        ),
                        onTap: () => onOpenList(list.id),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
