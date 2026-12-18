import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/app/widgets/attribution_note.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/cover_listener.dart';
import 'package:foresight/app/widgets/detail_card.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/section_list.dart';
import 'package:foresight/app/widgets/side_toggle.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/modules/portfolio/portfolio_view_model.dart';
import 'package:get/get.dart';

/// The practice portfolio, a tab.
class PortfolioView extends GetView<PortfolioViewModel> {
  const PortfolioView({super.key});

  @override
  Widget build(BuildContext context) => CoverListener(
    onCovered: controller.pauseUpdates,
    onUncovered: controller.resumeUpdates,
    child: Scaffold(
      appBar: AppBar(title: Text('portfolio.title'.tr)),
      bottomNavigationBar: AppNavigationBar(
        current: AppTab.portfolio,
        onSelected: controller.selectTab,
      ),
      body: SafeArea(
        child: Obx(
          () => switch (controller.state.value) {
            ViewData(data: final portfolio) => _Portfolio(
              portfolio: portfolio,
              controller: controller,
            ),
            ViewFailure(:final failure) => ErrorView(
              failure: failure,
              onRetry: () => unawaited(controller.load()),
            ),
            _ => const LoadingView(),
          },
        ),
      ),
    ),
  );
}

class _Portfolio extends StatelessWidget {
  const _Portfolio({required this.portfolio, required this.controller});

  final Portfolio portfolio;
  final PortfolioViewModel controller;

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final tab = controller.tab.value;
    final positions = switch (tab) {
      PositionsTab.open => portfolio.openPositions.toList(),
      PositionsTab.settled => portfolio.settledPositions.toList(),
    };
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
            StaleDataBanner(onRetry: () => unawaited(controller.reload())),
            const SizedBox(height: AppSpacing.sectionGap),
          ],
          Spotlight(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        color: Spotlight.colors.secondaryContainer,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      Expanded(
                        child: Text(
                          'portfolio.balance'.tr,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: Spotlight.colors.secondaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  PointsText(
                    portfolio.balance,
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: Spotlight.colors.onPrimary,
                      letterSpacing: -1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          const AttributionNote(),
          const SizedBox(height: AppSpacing.s8),
          const PracticeDisclaimer(),
          const SizedBox(height: AppSpacing.sectionGap),
          _Summary(portfolio: portfolio),
          const SizedBox(height: AppSpacing.s8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const IconTile(Icons.history_rounded),
            title: Text('activity.title'.tr),
            trailing: const Icon(Icons.chevron_right),
            onTap: controller.openActivity,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const IconTile(Icons.group_add_outlined),
            title: Text('referral.title'.tr),
            trailing: const Icon(Icons.chevron_right),
            onTap: controller.openInvite,
          ),
          const SizedBox(height: AppSpacing.s8),
          SegmentedButton<PositionsTab>(
            segments: <ButtonSegment<PositionsTab>>[
              ButtonSegment<PositionsTab>(
                value: PositionsTab.open,
                label: Text('portfolio.open_tab'.tr),
              ),
              ButtonSegment<PositionsTab>(
                value: PositionsTab.settled,
                label: Text('portfolio.settled_tab'.tr),
              ),
            ],
            selected: <PositionsTab>{tab},
            showSelectedIcon: false,
            onSelectionChanged: (selection) =>
                controller.showTab(selection.single),
          ),
          const SizedBox(height: AppSpacing.s12),
          if (positions.isEmpty)
            _EmptyList(
              messageKey: switch (tab) {
                PositionsTab.open => 'portfolio.no_open',
                PositionsTab.settled => 'portfolio.no_settled',
              },
              onBrowse: controller.browseMarkets,
            ),
        ],
        itemCount: positions.length,
        itemBuilder: (context, index) {
          final position = positions[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s8),
            child: Obx(
              () => _PositionTile(
                position: position,
                title: controller.titles.of(position.ticker),
                onTap: () => unawaited(controller.openPosition(position)),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The open positions' value and the forecast score.
class _Summary extends StatelessWidget {
  const _Summary({required this.portfolio});

  final Portfolio portfolio;

  @override
  Widget build(BuildContext context) {
    final score = portfolio.forecastScore;
    final brier = score.brier;
    final count = score.resolvedCount;
    return DetailCard(
      rows: <DetailRow>[
        DetailRow(
          'portfolio.open_value'.tr,
          PointsText.amount(portfolio.openPositionsValue),
        ),
        if (brier == null)
          DetailRow(
            'portfolio.score'.tr,
            '—',
            valueLabel: 'portfolio.score_none'.tr,
          )
        else
          DetailRow('portfolio.score'.tr, brier.display),
      ],
      note: brier == null
          ? 'portfolio.score_pending'.tr
          : (count == 1
                    ? 'portfolio.score_note_one'
                    : 'portfolio.score_note_many')
                .trParams(<String, String>{'count': Formatters.count(count)}),
    );
  }
}

/// One position: its market, side and shares, then its value and P/L, or
/// for a settled one its result and realized P/L. Reads out as one button.
class _PositionTile extends StatelessWidget {
  const _PositionTile({
    required this.position,
    required this.title,
    required this.onTap,
  });

  final PracticePosition position;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final strong = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurface,
    );
    final side = SideToggle.label(position.side);
    final value = position.marketValue;
    final pnl = position.isOpen ? position.unrealizedPnl : position.realizedPnl;
    final result = position.result;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: colors.surface,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.card)),
          child: InkWell(
            onTap: onTap,
            borderRadius: const BorderRadius.all(
              Radius.circular(AppRadius.card),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    (position.contracts == 1
                            ? 'portfolio.holding_one'
                            : 'portfolio.holding_many')
                        .trParams(<String, String>{
                          'side': side,
                          'count': Formatters.count(position.contracts),
                        }),
                    style: muted,
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Wrap(
                    spacing: AppSpacing.s12,
                    runSpacing: AppSpacing.s4,
                    children: <Widget>[
                      if (result != null)
                        Text(
                          'payout.resolved'.trParams(<String, String>{
                            'result': SideToggle.label(result),
                          }),
                          style: strong,
                        ),
                      if (value != null) PointsText(value, style: strong),
                      if (pnl != null) PointsText.change(pnl, style: strong),
                    ],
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

/// An empty list: what goes here, and a way to Markets.
class _EmptyList extends StatelessWidget {
  const _EmptyList({required this.messageKey, required this.onBrowse});

  final String messageKey;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          messageKey.tr,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        OutlinedButton(
          onPressed: onBrowse,
          child: Text('market_detail.browse'.tr),
        ),
      ],
    );
  }
}
