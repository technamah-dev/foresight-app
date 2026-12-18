import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/widgets/attribution_note.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/section_list.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/ai_brief.dart';
import 'package:foresight/modules/ai_brief/ai_brief_view_model.dart';
import 'package:get/get.dart';

/// The AI brief. Everything in it is the server's plain text; source links
/// show their host and are never opened.
class AiBriefView extends GetView<AiBriefViewModel> {
  const AiBriefView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('ai_brief.title'.tr)),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData(data: final brief) => _Brief(
            brief: brief,
            title: controller.titles.of(brief.ticker),
          ),
          ViewEmpty() => const EmptyView(
            messageKey: 'ai_brief.none',
            icon: Icons.article_outlined,
          ),
          ViewFailure(:final failure) => ErrorView(
            failure: failure,
            onRetry: () => unawaited(controller.load()),
          ),
          _ => const LoadingView(),
        },
      ),
    ),
  );
}

class _Brief extends StatelessWidget {
  const _Brief({required this.brief, required this.title});

  final AiBrief brief;
  final String title;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SectionList(
      padding: const EdgeInsets.all(16),
      header: <Widget>[
        ScreenHeading(
          title,
          icon: Icons.auto_awesome_rounded,
          color: Theme.of(context).colorScheme.tertiary,
        ),
        const SizedBox(height: 4),
        Text(
          'ai_brief.written'.trParams(<String, String>{
            'time': Formatters.dateTime(brief.generatedAt),
          }),
          style: text.bodySmall,
        ),
        const SizedBox(height: 16),
        Text('ai_brief.why'.tr, style: text.titleMedium),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(brief.summary, style: text.bodyLarge),
          ),
        ),
        if (brief.keyDates.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          Text('ai_brief.key_dates'.tr, style: text.titleMedium),
        ],
      ],
      itemCount: brief.keyDates.length + brief.sources.length,
      itemBuilder: (context, index) {
        if (index < brief.keyDates.length) {
          final keyDate = brief.keyDates[index];
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(keyDate.label),
            subtitle: Text(Formatters.day(keyDate.date)),
          );
        }
        final sourceIndex = index - brief.keyDates.length;
        final source = brief.sources[sourceIndex];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (sourceIndex == 0) ...<Widget>[
              const SizedBox(height: 16),
              Text('ai_brief.sources'.tr, style: text.titleMedium),
            ],
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(source.title),
              subtitle: Text(source.host),
            ),
          ],
        );
      },
      footer: <Widget>[
        const SizedBox(height: 16),
        Text(brief.disclaimer, style: text.bodySmall),
        const SizedBox(height: 8),
        const AttributionNote(),
      ],
    );
  }
}
