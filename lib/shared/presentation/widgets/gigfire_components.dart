import 'package:flutter/material.dart';

class GigPageBar extends StatelessWidget implements PreferredSizeWidget {
  const GigPageBar({
    required this.title,
    this.actions,
    this.showBack = true,
    super.key,
  });

  final Widget title;
  final List<Widget>? actions;
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: preferredSize.height,
      automaticallyImplyLeading: showBack,
      titleSpacing: 20,
      title: title,
      titleTextStyle: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      actions: actions,
      actionsPadding: const EdgeInsetsDirectional.only(end: 12),
      scrolledUnderElevation: 0,
    );
  }
}

class GigPanel extends StatelessWidget {
  const GigPanel({
    required this.child,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

class GigSectionTitle extends StatelessWidget {
  const GigSectionTitle(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      label,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
    ),
  );
}

class GigIconBadge extends StatelessWidget {
  const GigIconBadge(this.icon, {this.emphasis = false, super.key});

  final IconData icon;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: emphasis ? colors.primaryContainer : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SizedBox.square(
        dimension: 38,
        child: Icon(
          icon,
          size: 20,
          color: emphasis ? colors.onPrimaryContainer : colors.onSurfaceVariant,
        ),
      ),
    );
  }
}

enum GigButtonStyle { primary, secondary, danger }

class GigButton extends StatelessWidget {
  const GigButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.style = GigButtonStyle.primary,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final GigButtonStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
    );
    const size = Size(0, 48);
    final foreground = switch (style) {
      GigButtonStyle.primary => colors.onPrimary,
      GigButtonStyle.secondary => colors.onSurface,
      GigButtonStyle.danger => colors.onError,
    };
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (busy) ...[
          SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          ),
          const SizedBox(width: 9),
        ] else if (icon case final symbol?) ...[
          Icon(symbol, size: 19),
          const SizedBox(width: 8),
        ],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    final onTap = busy ? null : onPressed;
    final textStyle = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
    );

    if (style == GigButtonStyle.secondary) {
      return OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          shape: shape,
          minimumSize: size,
          foregroundColor: foreground,
          side: BorderSide(color: colors.outlineVariant),
          textStyle: textStyle,
        ),
        child: child,
      );
    }
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: size,
        backgroundColor: style == GigButtonStyle.danger
            ? colors.error
            : colors.primary,
        foregroundColor: foreground,
        textStyle: textStyle,
      ),
      child: child,
    );
  }
}

InputDecoration gigFieldDecoration(
  BuildContext context, {
  required String label,
  IconData? icon,
  Widget? suffix,
  String? helperText,
  String? counterText,
  bool multiline = false,
}) {
  final colors = Theme.of(context).colorScheme;
  final radius = BorderRadius.circular(15);
  return InputDecoration(
    labelText: label,
    helperText: helperText,
    counterText: counterText,
    alignLabelWithHint: multiline,
    prefixIcon: icon == null ? null : Icon(icon, size: 20),
    suffixIcon: suffix,
    filled: true,
    fillColor: colors.surfaceContainerLow,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(borderRadius: radius),
    enabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: colors.outlineVariant),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: colors.tertiary, width: 1.5),
    ),
  );
}

class GigTile extends StatelessWidget {
  const GigTile({
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.enabled = true,
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final marker = leading ?? (icon == null ? null : GigIconBadge(icon!));
    final tap = enabled ? onTap : null;
    return InkWell(
      onTap: tap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            if (marker case final item?) ...[item, const SizedBox(width: 11)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: enabled ? colors.onSurface : theme.disabledColor,
                    ),
                  ),
                  if (subtitle case final line?)
                    Text(
                      line,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing case final accessory?) ...[
              const SizedBox(width: 8),
              accessory,
            ],
          ],
        ),
      ),
    );
  }
}

class GigFeedback extends StatelessWidget {
  const GigFeedback(this.message, {this.error = false, super.key});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (background, foreground, icon) = error
        ? (
            colors.errorContainer,
            colors.onErrorContainer,
            Icons.info_outline_rounded,
          )
        : (
            colors.secondaryContainer,
            colors.onSecondaryContainer,
            Icons.check_circle_outline_rounded,
          );
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 19, color: foreground),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: foreground,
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

class GigLoading extends StatelessWidget {
  const GigLoading(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox.square(
      dimension: 26,
      child: CircularProgressIndicator(
        strokeWidth: 2.5,
        color: Theme.of(context).colorScheme.tertiary,
        semanticsLabel: label,
      ),
    ),
  );
}

class GigDialog extends StatelessWidget {
  const GigDialog({
    required this.title,
    required this.content,
    required this.actions,
    this.icon,
    super.key,
  });

  final String title;
  final Widget content;
  final List<Widget> actions;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    title: GigSectionTitle(title),
    icon: icon == null ? null : GigIconBadge(icon!, emphasis: true),
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    content: content,
    actions: actions,
    scrollable: true,
  );
}
