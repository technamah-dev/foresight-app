import 'package:flutter/material.dart';
import 'package:get/get.dart';

// TODO(sprint-6): delete once the last real screen has replaced it.
/// Stand-in for a screen that a later sprint builds, so every route in the
/// page table already resolves and its guards can be exercised.
class SprintPlaceholderView extends StatelessWidget {
  const SprintPlaceholderView({
    required this.titleKey,
    required this.sprint,
    super.key,
  });

  final String titleKey;
  final int sprint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(titleKey.tr)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Text(
              'placeholder.coming_in_sprint'.trParams({'sprint': '$sprint'}),
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
