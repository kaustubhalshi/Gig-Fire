import 'package:flutter/material.dart';

class GigFireWordmark extends StatelessWidget {
  const GigFireWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(
              Icons.local_fire_department_rounded,
              color: colors.onPrimary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            'GigFire',
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
