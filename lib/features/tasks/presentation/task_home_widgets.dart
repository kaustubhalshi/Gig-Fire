import 'package:flutter/material.dart';

import '../../../shared/presentation/widgets/gigfire_wordmark.dart';

class TaskHomeBar extends StatelessWidget implements PreferredSizeWidget {
  const TaskHomeBar({required this.actions, this.title, super.key});

  final List<Widget> actions;
  final Widget? title;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AppBar(
      toolbarHeight: preferredSize.height,
      titleSpacing: 20,
      title: title ?? const GigFireWordmark(),
      scrolledUnderElevation: 0,
      actionsPadding: const EdgeInsetsDirectional.only(end: 16),
      actions: [
        for (final action in actions)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 5),
            child: IconButtonTheme(
              data: IconButtonThemeData(
                style: IconButton.styleFrom(
                  backgroundColor: colors.surfaceContainer,
                  foregroundColor: colors.onSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              child: action,
            ),
          ),
      ],
    );
  }
}

class TaskHomeOverview extends StatelessWidget {
  const TaskHomeOverview({
    required this.title,
    required this.today,
    required this.total,
    required this.completed,
    super.key,
  });

  final String title;
  final DateTime today;
  final int total;
  final int completed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final date = MaterialLocalizations.of(context).formatMediumDate(today);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: dark
              ? const [Color(0xFF213E33), Color(0xFF183027)]
              : const [Color(0xFF18372C), Color(0xFF10261F)],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            const PositionedDirectional(
              top: -47,
              end: -30,
              child: ExcludeSemantics(
                child: SizedBox(
                  width: 160,
                  height: 160,
                  child: CustomPaint(painter: _OverviewRings()),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    date,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: const Color(0xFFC7DFD3),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.9,
                      ),
                    ),
                  ),
                  if (total > 0) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 18,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          '${total - completed} open',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '$completed of $total complete',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: const Color(0xFFC7DFD3),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: ColoredBox(
                        color: const Color(0xFF345348),
                        child: SizedBox(
                          height: 4,
                          child: TweenAnimationBuilder<double>(
                            duration: duration,
                            tween: Tween(end: completed / total),
                            builder: (context, value, child) =>
                                FractionallySizedBox(
                                  alignment: AlignmentDirectional.centerStart,
                                  widthFactor: value,
                                  child: child,
                                ),
                            child: const ColoredBox(color: Color(0xFFFFA48C)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewRings extends CustomPainter {
  const _OverviewRings();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = const Color(0x35C5F1DE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final radius in [26.0, 44.0, 62.0, 79.0]) {
      canvas.drawCircle(center, radius, paint);
    }
    canvas.drawCircle(
      center.translate(-46, 39),
      3,
      Paint()..color = const Color(0xFFFFA48C),
    );
  }

  @override
  bool shouldRepaint(_OverviewRings oldDelegate) => false;
}

class TaskHomeSearch extends StatelessWidget {
  const TaskHomeSearch({
    required this.controller,
    required this.onChanged,
    this.onClear,
    super.key,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return TextField(
      key: const ValueKey('task-search'),
      controller: controller,
      style: theme.textTheme.bodyMedium,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onSubmitted: (_) => FocusScope.of(context).unfocus(),
      decoration: InputDecoration(
        hintText: 'Search tasks',
        filled: true,
        fillColor: colors.surfaceContainerLowest,
        prefixIcon: Icon(
          Icons.search_rounded,
          color: colors.onSurfaceVariant,
          size: 21,
        ),
        suffixIcon: onClear == null
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded),
                onPressed: onClear,
              ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.tertiary, width: 1.5),
        ),
      ),
    );
  }
}

class TaskHomeSectionHeading extends StatelessWidget {
  const TaskHomeSectionHeading({
    required this.label,
    required this.count,
    super.key,
  });

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      header: true,
      child: Row(
        children: [
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 9),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Text(
                '$count',
                semanticsLabel: '$count tasks',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TaskHomeSync extends StatelessWidget {
  const TaskHomeSync({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Task changes are waiting to sync.',
      child: Semantics(
        liveRegion: true,
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              key: const ValueKey('task-sync-progress'),
              strokeWidth: 2,
              color: colors.tertiary,
              backgroundColor: colors.outlineVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class TaskHomeCreateButton extends StatelessWidget {
  const TaskHomeCreateButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, color: colors.onPrimary),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'New task',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TaskHomeEmpty extends StatelessWidget {
  const TaskHomeEmpty({required this.onCreate, super.key});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onCreate,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
          child: Column(
            children: [
              Transform.rotate(
                angle: -0.14,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(11),
                    child: Icon(
                      Icons.edit_note_rounded,
                      color: colors.onPrimaryContainer,
                      size: 33,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Big gigs start here.',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontFamily: 'Caveat',
                  fontWeight: FontWeight.w700,
                  fontSize: 38,
                  height: 1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Create your first task',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
