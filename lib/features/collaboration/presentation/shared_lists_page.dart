import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/gigfire_components.dart';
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
          appBar: const GigPageBar(title: Text('Shared lists')),
          body: PageContent(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GigPanel(
                  padding: const EdgeInsets.all(14),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      GigButton(
                        onPressed: state.busy ? null : () => _create(context),
                        icon: Icons.add_rounded,
                        label: 'New shared list',
                      ),
                      GigButton(
                        onPressed: state.busy ? null : () => _join(context),
                        icon: Icons.key_rounded,
                        label: 'Join with code',
                        style: GigButtonStyle.secondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (state.busy || (lists == null && !state.loadFailed))
                  const GigLoading('Loading shared lists'),
                if (state.issue case final issue?)
                  GigFeedback(issue, error: true),
                if (state.loadFailed) ...[
                  const GigFeedback('Couldn’t load shared lists.', error: true),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: context.read<SharedListsCubit>().retry,
                      child: const Text('Retry'),
                    ),
                  ),
                ],
                if (lists != null && lists.isEmpty && !state.busy)
                  GigPanel(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const GigIconBadge(
                          Icons.group_outlined,
                          emphasis: true,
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
                for (final list in lists ?? const <SharedTaskList>[])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GigPanel(
                      child: GigTile(
                        leading: const GigIconBadge(
                          Icons.groups_outlined,
                          emphasis: true,
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        title: list.name,
                        subtitle:
                            '${list.ownerUid == uid ? 'Owner' : 'Editor'} · ${list.members.length} ${list.members.length == 1 ? 'member' : 'members'}',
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
