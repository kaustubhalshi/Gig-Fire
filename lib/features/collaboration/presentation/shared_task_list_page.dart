import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/gigfire_components.dart';
import '../../auth/presentation/bloc/auth_session_cubit.dart';
import '../../tasks/presentation/task_list_page.dart';
import '../domain/shared_list_repository.dart';
import 'shared_list_dialogs.dart';

class SharedTaskListPage extends StatelessWidget {
  const SharedTaskListPage({
    required this.listId,
    required this.onLeave,
    super.key,
  });

  final String listId;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final uid = context.select((AuthSessionCubit session) => session.uid);
    if (uid == null) return const Scaffold();

    return _SharedTaskListView(
      key: ValueKey((uid, listId)),
      uid: uid,
      listId: listId,
      onLeave: onLeave,
    );
  }
}

class _SharedTaskListView extends StatefulWidget {
  const _SharedTaskListView({
    required this.uid,
    required this.listId,
    required this.onLeave,
    super.key,
  });

  final String uid;
  final String listId;
  final VoidCallback onLeave;

  @override
  State<_SharedTaskListView> createState() => _SharedTaskListViewState();
}

class _SharedTaskListViewState extends State<_SharedTaskListView> {
  late final _repository = context.read<SharedListRepository>();
  late final _tasks = _repository.tasksFor(widget.listId);
  late var _list = _repository.watchList(widget.uid, widget.listId);
  var _busy = false;

  Future<void> _manage(SharedTaskList list) async {
    final action =
        await showModalBottomSheet<({String action, String? memberUid})>(
          context: context,
          useSafeArea: true,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (context) => _MembersSheet(list: list, uid: widget.uid),
        );
    if (!mounted || action == null) return;

    switch (action.action) {
      case 'invite':
        await _invite();
      case 'rename':
        final name = await askForSharedListName(context, name: list.name);
        if (mounted && name != null && name != list.name) {
          await _run(
            () => _repository.renameList(list.id, name),
            'Couldn’t rename this list.',
          );
        }
      case 'leave':
        if (await _confirm(
          'Leave shared list?',
          'You’ll need a new code to join this list again.',
          'Leave list',
        )) {
          final left = await _run(() async {
            await _repository.removeMember(list.id, widget.uid);
            return true;
          }, 'Couldn’t leave this list.');
          if (mounted && left == true) widget.onLeave();
        }
      case 'remove':
        final member = action.memberUid!;
        if (await _confirm(
          'Remove collaborator?',
          '${list.members[member]} will lose access to this list and its tasks.',
          'Remove access',
        )) {
          await _run(
            () => _repository.removeMember(list.id, member),
            'Couldn’t remove the collaborator.',
          );
        }
    }
  }

  Future<void> _invite() async {
    final invite = await _run(
      () => _repository.createInvite(widget.uid, widget.listId),
      'Couldn’t create an invite code.',
    );
    if (!mounted || invite == null) return;
    final revoke = await showDialog<bool>(
      context: context,
      builder: (dialog) => GigDialog(
        title: 'Invite a collaborator',
        icon: Icons.person_add_outlined,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Share this code with one person. They can use it once within 24 hours to join as an editor.',
            ),
            const SizedBox(height: 16),
            GigPanel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: SelectableText(
                invite.code,
                style: Theme.of(dialog).textTheme.titleMedium?.copyWith(
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Revoke code'),
          ),
          GigButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: invite.code));
              if (!dialog.mounted) return;
              ScaffoldMessenger.of(dialog).showSnackBar(
                const SnackBar(content: Text('Invite code copied.')),
              );
              Navigator.of(dialog).pop(false);
            },
            icon: Icons.copy_outlined,
            label: 'Copy code',
          ),
        ],
      ),
    );
    if (mounted && revoke == true) {
      await _run(
        () => _repository.revokeInvite(invite.code),
        'Couldn’t revoke this code.',
      );
    }
  }

  Future<bool> _confirm(String title, String message, String action) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => GigDialog(
            title: title,
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              GigButton(
                onPressed: () => Navigator.of(context).pop(true),
                label: action,
                style: GigButtonStyle.danger,
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<T?> _run<T>(Future<T> Function() action, String issue) async {
    if (!mounted || _busy) return null;
    setState(() => _busy = true);
    try {
      return await action();
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(issue)));
      }
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SharedTaskList?>(
      stream: _list,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: const GigPageBar(title: Text('Shared list')),
            body: const GigLoading('Checking shared list access'),
          );
        }
        final list = snapshot.data;
        if (snapshot.hasError || list == null) {
          return Scaffold(
            appBar: const GigPageBar(title: Text('Shared list')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const GigFeedback(
                      'This shared list is unavailable. Check your connection or contact the list owner.',
                      error: true,
                    ),
                    TextButton(
                      onPressed: () => setState(
                        () => _list = _repository.watchList(
                          widget.uid,
                          widget.listId,
                        ),
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return TaskListPage(
          title: list.name,
          repository: _tasks,
          actions: [
            IconButton(
              tooltip: 'List members',
              onPressed: _busy ? null : () => _manage(list),
              icon: const Icon(Icons.groups_outlined),
            ),
          ],
        );
      },
    );
  }
}

class _MembersSheet extends StatelessWidget {
  const _MembersSheet({required this.list, required this.uid});

  final SharedTaskList list;
  final String uid;

  void _choose(BuildContext context, String action, {String? memberUid}) =>
      Navigator.of(context).pop((action: action, memberUid: memberUid));

  @override
  Widget build(BuildContext context) {
    final isOwner = list.ownerUid == uid;
    final members = list.members.entries.toList()
      ..sort((first, second) {
        final firstRank = first.key == list.ownerUid ? 0 : 1;
        final secondRank = second.key == list.ownerUid ? 0 : 1;
        final byRole = firstRank.compareTo(secondRank);
        return byRole != 0 ? byRole : first.value.compareTo(second.value);
      });

    return SizedBox(
      width: 560,
      height: MediaQuery.sizeOf(context).height * 0.65,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: GigSectionTitle('List members'),
          ),
          if (isOwner) ...[
            GigPanel(
              child: Column(
                children: [
                  GigTile(
                    icon: Icons.person_add_outlined,
                    title: 'Create invite code',
                    onTap: () => _choose(context, 'invite'),
                  ),
                  GigTile(
                    icon: Icons.edit_outlined,
                    title: 'Rename list',
                    onTap: () => _choose(context, 'rename'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          GigPanel(
            child: Column(
              children: [
                for (final member in members)
                  GigTile(
                    icon: Icons.person_outline_rounded,
                    title: member.key == uid
                        ? '${member.value} (you)'
                        : member.value,
                    subtitle: member.key == list.ownerUid ? 'Owner' : 'Editor',
                    trailing: isOwner && member.key != uid
                        ? IconButton(
                            tooltip: 'Remove ${member.value}',
                            onPressed: () => _choose(
                              context,
                              'remove',
                              memberUid: member.key,
                            ),
                            icon: const Icon(Icons.person_remove_outlined),
                          )
                        : null,
                  ),
              ],
            ),
          ),
          if (!isOwner) ...[
            const SizedBox(height: 12),
            GigButton(
              label: 'Leave list',
              icon: Icons.logout_outlined,
              style: GigButtonStyle.secondary,
              onPressed: () => _choose(context, 'leave'),
            ),
          ],
        ],
      ),
    );
  }
}
