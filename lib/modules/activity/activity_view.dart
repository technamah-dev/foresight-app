import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_typography.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/failure_note.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/section_list.dart';
import 'package:foresight/app/widgets/side_toggle.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/modules/activity/activity_view_model.dart';
import 'package:get/get.dart';

/// The practice activity, by day.
class ActivityView extends GetView<ActivityViewModel> {
  const ActivityView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('activity.title'.tr)),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData(:final data) => _History(
            items: data,
            controller: controller,
          ),
          ViewEmpty() => const EmptyView(
            messageKey: 'activity.empty',
            icon: Icons.history,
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

class _History extends StatelessWidget {
  const _History({required this.items, required this.controller});

  final List<ActivityItem> items;
  final ActivityViewModel controller;

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final error = controller.moreError.value;
    return RefreshIndicator(
      onRefresh: controller.reload,
      child: SectionList(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: AppSpacing.screenVertical,
        ),
        header: <Widget>[
          if (controller.stale.value) ...<Widget>[
            StaleDataBanner(
              messageKey: 'common.stale',
              onRetry: () => unawaited(controller.reload()),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
          ],
          const _StatementsRow(),
          const SizedBox(height: AppSpacing.sectionGap),
        ],
        itemCount: items.length,
        itemBuilder: (context, index) {
          final tile = _ActivityTile(
            item: items[index],
            controller: controller,
          );
          final date = ActivityViewModel.headingAt(items, index);
          if (date == null) return tile;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (index > 0) const SizedBox(height: AppSpacing.s12),
              Semantics(
                header: true,
                child: Text(
                  Formatters.date(date),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              tile,
            ],
          );
        },
        footer: <Widget>[
          const SizedBox(height: AppSpacing.s12),
          if (error != null) ...<Widget>[
            FailureNote(failure: error),
            const SizedBox(height: AppSpacing.s8),
          ],
          if (controller.hasMore.value) ...<Widget>[
            OutlinedButton(
              onPressed: controller.loadingMore.value
                  ? null
                  : () => unawaited(controller.loadMore()),
              child: Text(
                (controller.loadingMore.value
                        ? 'common.loading'
                        : 'activity.load_more')
                    .tr,
              ),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
          ],
          const PracticeDisclaimer(),
        ],
      ),
    );
  }
}

/// Statements come later, with real-money trading.
class _StatementsRow extends StatelessWidget {
  const _StatementsRow();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const IconTile(Icons.receipt_long_outlined),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'activity.statements'.tr,
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  'activity.statements_note'.tr,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One item: what happened, in which market, and the change to the
/// balance. Reads out as one.
class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.item, required this.controller});

  final ActivityItem item;
  final ActivityViewModel controller;

  String _what() {
    final side = item.side;
    final sideLabel = side == null ? '' : SideToggle.label(side);
    return switch (item.type) {
      ActivityType.buy => 'activity.buy'.trParams(<String, String>{
        'side': sideLabel,
      }),
      ActivityType.sell => 'activity.sell'.trParams(<String, String>{
        'side': sideLabel,
      }),
      ActivityType.payout => 'activity.payout'.tr,
      ActivityType.grant => 'activity.grant'.tr,
    };
  }

  /// "100 shares at 42"; for a payout, "Yes · 50 shares".
  String? _detail() {
    final contracts = item.contracts;
    final price = item.price;
    final side = item.side;
    if (contracts == null || price == null || side == null) return null;
    final params = <String, String>{
      'count': Formatters.count(contracts),
      'price': Formatters.price(price),
      'side': SideToggle.label(side),
    };
    return switch ((item.type, contracts == 1)) {
      (ActivityType.payout, true) => 'portfolio.holding_one'.trParams(params),
      (ActivityType.payout, false) => 'portfolio.holding_many'.trParams(params),
      (_, true) => 'activity.trade_one'.trParams(params),
      (_, false) => 'activity.trade_many'.trParams(params),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final ticker = item.ticker;
    final detail = _detail();
    return MergeSemantics(
      child: Card(
        margin: const EdgeInsets.only(top: AppSpacing.s8),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (MediaQuery.textScalerOf(context).scale(14) < 20) ...[
                IconTile(
                  switch (item.type) {
                    ActivityType.buy => Icons.north_east_rounded,
                    ActivityType.sell => Icons.south_west_rounded,
                    ActivityType.grant => Icons.redeem_rounded,
                    ActivityType.payout => Icons.task_alt_rounded,
                  },
                  size: 30,
                  color: item.amount.isNegative
                      ? colors.onSurfaceVariant
                      : colors.secondary,
                ),
                const SizedBox(width: AppSpacing.s8),
              ],
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _what(),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: AppTypography.semiBold,
                      ),
                    ),
                    if (ticker != null)
                      Obx(
                        () => Text(controller.titles.of(ticker), style: muted),
                      ),
                    if (detail != null) Text(detail, style: muted),
                    Text(Formatters.time(item.occurredAt), style: muted),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              // Long amounts wrap at 200% text instead of overflowing.
              Expanded(
                flex: 2,
                child: Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: PointsText.change(
                    item.amount,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: item.amount.isNegative
                          ? colors.onSurface
                          : colors.secondary,
                      fontWeight: AppTypography.semiBold,
                    ),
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
