import 'package:flutter/material.dart';

class GigFireApp extends StatelessWidget {
  const GigFireApp({super.key});

  static const _brandColor = Color(0xFFD34D2E);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GigFire',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: _brandColor),
      darkTheme: ThemeData(
        colorSchemeSeed: _brandColor,
        brightness: Brightness.dark,
      ),
      home: const _TaskShell(),
    );
  }
}

class _TaskShell extends StatelessWidget {
  const _TaskShell();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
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
            const Flexible(child: Text('GigFire')),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'My tasks',
                      style: theme.textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Card.outlined(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 32,
                      ),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: colors.primaryContainer,
                            foregroundColor: colors.onPrimaryContainer,
                            child: const Icon(Icons.checklist_rounded),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No tasks yet',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
