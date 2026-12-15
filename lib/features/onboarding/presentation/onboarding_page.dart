import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/gigfire_wordmark.dart';
import 'bloc/onboarding_bloc.dart';
import 'onboarding_illustration.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _slides = [
    (
      topic: OnboardingTopic.tasks,
      title: 'Capture your gig work',
      description:
          'Keep client requests, deliverables, and follow-ups together.',
    ),
    (
      topic: OnboardingTopic.deadlines,
      title: 'See what’s due next',
      description:
          'Set due dates and priorities so you know what to tackle first.',
    ),
    (
      topic: OnboardingTopic.collaboration,
      title: 'Keep your crew in sync',
      description:
          'Use shared task lists to coordinate work with collaborators.',
    ),
  ];

  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() =>
      context.read<OnboardingBloc>().add(const OnboardingFinished());

  void _next() {
    if (_page == _slides.length - 1) {
      _finish();
      return;
    }

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(_page + 1);
    } else {
      _controller.animateToPage(
        _page + 1,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = context.watch<OnboardingBloc>().state;
    final saving = status == OnboardingStatus.saving;
    final isLastPage = _page == _slides.length - 1;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const GigFireWordmark(),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: TextButton(
              onPressed: saving ? null : _finish,
              child: const Text('Skip'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    allowImplicitScrolling: true,
                    onPageChanged: (index) => setState(() => _page = index),
                    itemCount: _slides.length,
                    itemBuilder: (context, index) {
                      final slide = _slides[index];
                      return _OnboardingSlide(
                        topic: slide.topic,
                        title: slide.title,
                        description: slide.description,
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _PageIndicators(current: _page, count: _slides.length),
                      const SizedBox(height: 18),
                      if (status == OnboardingStatus.saveFailed) ...[
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            'Couldn’t save your progress. Try again.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      FilledButton.icon(
                        onPressed: saving ? null : _next,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 54),
                        ),
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: Text(
                          saving
                              ? 'Saving…'
                              : (isLastPage ? 'Get Started' : 'Next'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingSlide extends StatelessWidget {
  const _OnboardingSlide({
    required this.topic,
    required this.title,
    required this.description,
  });

  final OnboardingTopic topic;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, viewport) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: viewport.maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OnboardingIllustration(topic: topic),
                  const SizedBox(height: 28),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.55,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    description,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PageIndicators extends StatelessWidget {
  const _PageIndicators({required this.current, required this.count});

  final int current;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return Semantics(
      label: 'Page ${current + 1} of $count',
      liveRegion: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(count, (index) {
          final selected = index == current;
          return AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            width: selected ? 24 : 8,
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: selected ? colors.onSurface : colors.outlineVariant,
              borderRadius: BorderRadius.circular(8),
            ),
          );
        }),
      ),
    );
  }
}
