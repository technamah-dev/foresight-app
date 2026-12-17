import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market_notice.dart';
import 'package:foresight/modules/alerts/alert_label.dart';
import 'package:foresight/modules/alerts/alerts_view_model.dart';
import 'package:foresight/modules/library/library_page.dart';
import 'package:get/get.dart';

/// Saved markets and notification history share the guarded Alerts route.
class LibraryView extends StatelessWidget {
  const LibraryView({required this.controller, required this.page, super.key});
  final AlertsViewModel controller;
  final LibraryPage page;
  @override
  Widget build(BuildContext context) {
    final saved = page == LibraryPage.saved;
    final title = saved ? 'library.saved' : 'library.inbox';
    return Scaffold(
      appBar: AppBar(
        title: Text(title.tr),
        actions: [
          if (!saved)
            IconButton(
              tooltip: 'library.manage'.tr,
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => unawaited(controller.show(LibraryPage.rules)),
            ),
        ],
      ),
      body: SafeArea(
        child: Obx(
          () => saved
              ? _list<String>(
                  controller.saved.value,
                  'library.empty_saved',
                  Icons.bookmarks_outlined,
                  _row,
                )
              : switch (controller.inbox.value) {
                  ViewData(:final data) => _inbox(data),
                  ViewFailure(:final failure) => ErrorView(
                    failure: failure,
                    onRetry: () => unawaited(controller.show(page)),
                  ),
                  _ => const LoadingView(),
                },
        ),
      ),
    );
  }

  Widget _inbox(List<MarketNotice> items) {
    final filtered = controller.unreadOnly.value;
    final unread = items.where((n) => !n.read).toList();
    final visible = filtered ? unread : items;
    final busy =
        controller.updatingInbox.value || controller.pending.isNotEmpty;
    final paused = controller.pushPaused.value;
    return RefreshIndicator(
      onRefresh: () => controller.show(page),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.s16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: SwitchListTile.adaptive(
              title: Text('library.pause'.tr),
              subtitle: Text('library.pause_hint'.tr),
              value: paused,
              onChanged: busy
                  ? null
                  : (next) => unawaited(controller.updateInbox(paused: next)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  label: Text('library.unread_only'.tr),
                  selected: filtered,
                  onSelected: (next) => controller.unreadOnly.value = next,
                ),
                if (unread.isNotEmpty)
                  TextButton.icon(
                    onPressed: busy
                        ? null
                        : () => unawaited(controller.updateInbox()),
                    icon: const Icon(Icons.done_all_rounded),
                    label: Text('library.mark_all'.tr),
                  ),
              ],
            ),
          ),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const IconTile(Icons.mark_email_read_outlined),
                  const SizedBox(height: 12),
                  Text(
                    (filtered ? 'library.caught_up' : 'library.empty_inbox').tr,
                    textAlign: TextAlign.center,
                  ),
                  if (filtered)
                    TextButton(
                      onPressed: () => controller.unreadOnly.value = false,
                      child: Text('library.show_all'.tr),
                    )
                  else
                    TextButton(
                      onPressed: controller.browseMarkets,
                      child: Text('alerts.browse'.tr),
                    ),
                ],
              ),
            ),
          for (final n in visible)
            Padding(
              key: ValueKey(n.event.id),
              padding: const EdgeInsets.only(bottom: AppSpacing.s10),
              child: _row(n.event.ticker, notice: n),
            ),
        ],
      ),
    );
  }

  Widget _list<T>(
    ViewState<List<T>> state,
    String empty,
    IconData icon,
    Widget Function(T) row,
  ) => switch (state) {
    ViewData(:final data) => RefreshIndicator(
      onRefresh: () => controller.show(page),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.s16),
        itemCount: data.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.s10),
        itemBuilder: (_, i) => row(data[i]),
      ),
    ),
    ViewFailure(:final failure) => ErrorView(
      failure: failure,
      onRetry: () => unawaited(controller.show(page)),
    ),
    ViewEmpty() => EmptyView(
      messageKey: empty,
      icon: icon,
      actionLabelKey: 'alerts.browse',
      onAction: controller.browseMarkets,
    ),
    _ => const LoadingView(),
  };

  Widget _row(String ticker, {MarketNotice? notice}) => Builder(
    builder: (context) => Obx(() {
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final unread = notice != null && !notice.read;
      final event = notice?.event;
      final accent = unread ? colors.primary : colors.secondary;
      final busy =
          controller.pending.contains(ticker) || controller.updatingInbox.value;
      return Material(
        color: unread
            ? colors.primaryContainer.withValues(alpha: .35)
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(
            color: unread
                ? colors.primary.withValues(alpha: .45)
                : colors.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy
              ? null
              : () => unawaited(controller.visit(ticker, notice: notice)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 6, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconTile(
                  event == null
                      ? Icons.bookmark_rounded
                      : unread
                      ? Icons.mark_email_unread_outlined
                      : Icons.drafts_outlined,
                  color: accent,
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (event != null) ...[
                        Text(
                          [
                            if (unread) 'library.new'.tr,
                            alertLabel(event.type, threshold: event.threshold),
                          ].join(' · '),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        controller.titles.of(ticker),
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        event == null
                            ? ticker
                            : Formatters.dateTime(event.createdAt),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (event == null)
                  IconButton(
                    tooltip: 'library.remove'.tr,
                    onPressed: busy
                        ? null
                        : () => unawaited(controller.removeSaved(ticker)),
                    icon: const Icon(Icons.bookmark_remove_outlined),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.chevron_right_rounded),
                  ),
              ],
            ),
          ),
        ),
      );
    }),
  );
}
