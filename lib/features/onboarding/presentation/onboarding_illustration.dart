import 'package:flutter/material.dart';

enum OnboardingTopic { tasks, deadlines, collaboration }

class OnboardingIllustration extends StatelessWidget {
  const OnboardingIllustration({required this.topic, super.key});

  final OnboardingTopic topic;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const forest = Color(0xFF18372C);
    const mint = Color(0xFFC7DFD3);
    final (background, accent, preview) = switch (topic) {
      OnboardingTopic.tasks => (forest, mint, const _TaskPreview()),
      OnboardingTopic.deadlines => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
        const _DeadlinePreview(),
      ),
      OnboardingTopic.collaboration => (
        forest,
        mint,
        const _SharedListPreview(),
      ),
    };

    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 260),
          child: AspectRatio(
            aspectRatio: 1.52,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [
                      background,
                      Color.alphaBlend(const Color(0x1E000000), background),
                    ],
                  ),
                ),
                child: Stack(
                  children: [
                    PositionedDirectional(
                      end: -30,
                      top: -83,
                      child: _AccentCircle(
                        size: 218,
                        color: accent.withValues(alpha: 0.11),
                      ),
                    ),
                    PositionedDirectional(
                      start: -20,
                      bottom: -55,
                      child: _AccentCircle(
                        size: 128,
                        color: accent.withValues(alpha: 0.09),
                      ),
                    ),
                    Positioned.fill(
                      child: FittedBox(
                        child: SizedBox(
                          width: 320,
                          height: 210,
                          child: preview,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskPreview extends StatelessWidget {
  const _TaskPreview();

  @override
  Widget build(BuildContext context) {
    return const Stack(
      children: [
        PositionedDirectional(
          start: 36,
          end: 47,
          top: 26,
          child: _PreviewCard(
            icon: Icons.checklist_rounded,
            title: 'My tasks',
            children: [
              _TaskRow(title: 'Client brief', complete: true),
              Divider(height: 12),
              _TaskRow(title: 'Send invoice'),
              SizedBox(height: 14),
            ],
          ),
        ),
        PositionedDirectional(
          end: 22,
          bottom: 22,
          child: _PreviewChip(icon: Icons.add_rounded, label: 'New task'),
        ),
      ],
    );
  }
}

class _DeadlinePreview extends StatelessWidget {
  const _DeadlinePreview();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Stack(
      children: [
        PositionedDirectional(
          start: 37,
          end: 37,
          top: 29,
          child: _PreviewCard(
            icon: Icons.calendar_today_rounded,
            title: 'This week',
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final day in [12, 13, 14, 15, 16])
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: day == 14
                          ? colors.primary
                          : colors.surfaceContainerLow,
                      foregroundColor: day == 14
                          ? colors.onPrimary
                          : colors.onSurface,
                      child: Text('$day', style: const TextStyle(fontSize: 12)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(height: 8),
              Text('Send invoice', style: theme.textTheme.labelLarge),
            ],
          ),
        ),
        const PositionedDirectional(
          end: 18,
          bottom: 20,
          child: _PreviewChip(icon: Icons.schedule_rounded, label: 'Due today'),
        ),
      ],
    );
  }
}

class _SharedListPreview extends StatelessWidget {
  const _SharedListPreview();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Stack(
      children: [
        PositionedDirectional(
          start: 36,
          end: 45,
          top: 29,
          child: _PreviewCard(
            icon: Icons.groups_rounded,
            title: 'Shared list',
            children: [
              const _TaskRow(title: 'Client handoff', complete: true),
              const Divider(height: 12),
              Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: colors.secondaryContainer,
                    foregroundColor: colors.onSecondaryContainer,
                    child: const Text('AM', style: TextStyle(fontSize: 10)),
                  ),
                  const SizedBox(width: 4),
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    child: const Text('JD', style: TextStyle(fontSize: 10)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const PositionedDirectional(
          end: 19,
          bottom: 17,
          child: _PreviewChip(
            icon: Icons.group_outlined,
            label: '2 collaborators',
          ),
        ),
      ],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: 0.09),
            offset: const Offset(0, 10),
            blurRadius: 22,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  child: Icon(icon, size: 17),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.title, this.complete = false});

  final String title;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      children: [
        Icon(
          complete
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 16,
          color: complete ? colors.secondary : colors.outline,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.labelLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _PreviewChip extends StatelessWidget {
  const _PreviewChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.primary,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: colors.onPrimary),
            const SizedBox(width: 5),
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.onPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccentCircle extends StatelessWidget {
  const _AccentCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: SizedBox.square(dimension: size),
    );
  }
}
