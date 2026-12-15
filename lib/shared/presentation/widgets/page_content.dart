import 'package:flutter/material.dart';

class PageContent extends StatelessWidget {
  const PageContent({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    );
  }
}
