import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/app_typography.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/app/widgets/attribution_note.dart';
import 'package:foresight/app/widgets/cover_listener.dart';
import 'package:foresight/app/widgets/market_card.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/price_pill.dart';
import 'package:foresight/app/widgets/probability_chart.dart';
import 'package:foresight/app/widgets/section_list.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/candle.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/modules/market_detail/market_detail_view_model.dart';
import 'package:get/get.dart';

class MarketDetailView extends GetView<MarketDetailViewModel> {
  const MarketDetailView({super.key});

  @override
  Widget build(BuildContext context) => CoverListener(
    onCovered: controller.pauseUpdates,
    onUncovered: controller.resumeUpdates,
    child: Scaffold(
      appBar: AppBar(
        title: Text('market_detail.title'.tr),
        actions: <Widget>[
          if (controller.supportsSaving)
            Obx(
              () => IconButton(
                tooltip:
                    (controller.saved.value == true
                            ? 'library.remove'
                            : 'library.save')
                        .tr,
                onPressed: controller.saving.value
                    ? null
                    : () => unawaited(controller.toggleSaved()),
                icon: Icon(
                  controller.saved.value == true
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: controller.saved.value == true
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
              ),
            ),
          if (controller.hasMarket)
            IconButton(
              tooltip: 'market_detail.alerts'.tr,
              icon: const Icon(Icons.notifications_none_outlined),
              onPressed: controller.openAlerts,
            ),
        ],
      ),
      bottomNavigationBar: Obx(
        () => switch (controller.state.value) {
          ViewData(data: final detail) => _BuyBar(
            open: detail.market.isOpen,
            onBuy: controller.buy,
            realMoney: controller.showsRealMoney,
            onRealMoney: controller.tradeWithRealMoney,
          ),
          _ => const SizedBox.shrink(),
        },
      ),
      body: SafeArea(
        child: Obx(
          () => switch (controller.state.value) {
            ViewData(data: final detail) => _Detail(
              detail: detail,
              stale: controller.stale.value,
              attribution: controller.attribution.value,
              isPro: controller.pro.value,
              controller: controller,
            ),
            ViewFailure(failure: NotFoundFailure()) => EmptyView(
              titleKey: 'market_detail.not_found_title',
              messageKey: 'market_detail.not_found',
              icon: Icons.search_off,
              actionLabelKey: 'market_detail.browse',
              onAction: controller.openMarkets,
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

class _Detail extends StatelessWidget {
  const _Detail({
    required this.detail,
    required this.stale,
    required this.attribution,
    required this.isPro,
    required this.controller,
  });

  final MarketDetail detail;
  final bool stale;
  final String? attribution;
  final bool isPro;
  final MarketDetailViewModel controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final market = detail.market;
    final chance = market.chance;
    final change = market.chanceChange;
    final status = MarketCard.statusKey(market.status);
    final eventTitle = market.eventTitle;
    final close = market.closeTime;
    final volume = market.volume24h ?? market.volume;
    final rules = <String>[?detail.rulesPrimary, ?detail.rulesSecondary];
    return RefreshIndicator(
      onRefresh: controller.refreshAll,
      child: SectionList(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: AppSpacing.screenVertical,
        ),
        header: <Widget>[
          if (stale) ...<Widget>[
            StaleDataBanner(onRetry: () => unawaited(controller.refreshAll())),
            const SizedBox(height: AppSpacing.sectionGap),
          ],
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: AppSpacing.s4,
            spacing: AppSpacing.s8,
            children: <Widget>[
              MarketCategoryLabel(market),
              if (eventTitle != null)
                Text(
                  eventTitle,
                  style: AppTypography.caption.copyWith(color: muted),
                ),
              if (status != null)
                Text(
                  status.tr,
                  style: AppTypography.badge.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s6),
          Semantics(
            header: true,
            child: Text(
              market.title,
              style: theme.textTheme.headlineSmall?.copyWith(
                letterSpacing: -.65,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s10),
          Wrap(
            spacing: AppSpacing.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (chance != null)
                Text(
                  'market.chance'.trParams(<String, String>{
                    'percent': Formatters.chance(chance),
                  }),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.secondary,
                    letterSpacing: -.65,
                  ),
                ),
              if (change != null) ChangeLabel(change: change),
            ],
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.s12),
              child: _Chart(),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: <Widget>[
              PricePill(side: MarketSide.yes, price: market.yesAsk),
              PricePill(side: MarketSide.no, price: market.noAsk),
            ],
          ),
          const SizedBox(height: AppSpacing.s10),
          if (volume != null)
            Text(
              'market.traded'.trParams(<String, String>{
                'volume': Formatters.quantity(volume),
              }),
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          if (close != null)
            Text(
              'market_detail.closes'.trParams(<String, String>{
                'time': Formatters.dateTime(close),
              }),
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          const SizedBox(height: AppSpacing.sectionGap),
          _BriefTeaser(
            isPro: isPro,
            onOpen: () => unawaited(controller.openBrief()),
          ),
          if (rules.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sectionGap),
            const _SectionTitle('market_detail.rules'),
            for (final rule in rules) ...<Widget>[
              const SizedBox(height: AppSpacing.s8),
              Text(rule, style: theme.textTheme.bodyMedium),
            ],
          ],
          if (detail.settlementSources.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sectionGap),
            const _SectionTitle('market_detail.sources'),
          ],
        ],
        itemCount: detail.settlementSources.length,
        itemBuilder: (context, index) {
          final source = detail.settlementSources[index];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: AppSpacing.s8),
              Text(source.name, style: theme.textTheme.bodyMedium),
              if (source.url case final url?)
                Text(
                  url.host,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
            ],
          );
        },
        footer: <Widget>[
          const SizedBox(height: AppSpacing.sectionGap),
          AttributionNote(text: attribution),
          const SizedBox(height: AppSpacing.s8),
          const PracticeDisclaimer(),
        ],
      ),
    );
  }
}

/// Price ticks change the surrounding detail. Only the selected range and
/// its candles should rebuild the chart and derive a new list of points.
class _Chart extends GetView<MarketDetailViewModel> {
  const _Chart();

  @override
  Widget build(BuildContext context) => Obx(() {
    final range = controller.range.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Earlier points are past prices, labelled as the licence asks
        // (§7b(iii), Sprint 23 spec F1-3).
        // Its own node: the Card merges its children, and the chart's
        // description must stay as it is.
        Semantics(
          container: true,
          header: true,
          child: Text(
            'market_detail.price_history'.tr,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        ChartRangeTabs(selected: range, onSelected: controller.selectRange),
        const SizedBox(height: AppSpacing.s12),
        _plot(context, range),
      ],
    );
  });

  Widget _plot(BuildContext context, CandleRange range) =>
      switch (controller.chart.value) {
        ViewData(data: final series) => ProbabilityChart(
          points: series.points,
          range: range,
        ),
        ViewFailure() => ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: ProbabilityChart.defaultHeight,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'market_detail.chart_failed'.tr,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                TextButton(
                  onPressed: () => unawaited(controller.retryChart()),
                  child: Text('common.retry'.tr),
                ),
              ],
            ),
          ),
        ),
        _ => const SizedBox(
          height: ProbabilityChart.defaultHeight,
          child: LoadingView(),
        ),
      };
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.labelKey);

  final String labelKey;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(labelKey.tr, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// The AI brief: Pro users open it, others see what Pro adds.
class _BriefTeaser extends StatelessWidget {
  const _BriefTeaser({required this.isPro, required this.onOpen});

  final bool isPro;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = SemanticColors.of(context);
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.proContainerSubtle,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: colors.proContainer),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: colors.pro, size: 20),
                const SizedBox(width: AppSpacing.s8),
                Flexible(
                  child: Text(
                    'market_detail.brief_title'.tr,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.pro,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              'market_detail.brief_body'.tr,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.s8),
            TextButton(
              onPressed: onOpen,
              style: TextButton.styleFrom(foregroundColor: colors.pro),
              child: Text(
                (isPro
                        ? 'market_detail.brief_open'
                        : 'market_detail.brief_unlock')
                    .tr,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Buy Yes and Buy No, side by side; disabled, with a note, when the
/// market is not open. While real money is open (Phase 2), "Trade with real
/// money" under them.
class _BuyBar extends StatelessWidget {
  const _BuyBar({
    required this.open,
    required this.onBuy,
    required this.realMoney,
    required this.onRealMoney,
  });

  final bool open;
  final ValueChanged<MarketSide> onBuy;
  final bool realMoney;
  final VoidCallback onRealMoney;

  @override
  Widget build(BuildContext context) {
    final colors = SemanticColors.of(context);
    final theme = Theme.of(context);
    Widget button(MarketSide side, String labelKey, Color color) => Expanded(
      child: FilledButton(
        onPressed: open ? () => onBuy(side) : null,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          // White in light mode, near-black on the lighter dark-mode fills.
          foregroundColor: theme.colorScheme.onSecondary,
        ),
        child: Text(labelKey.tr, textAlign: TextAlign.center),
      ),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          AppSpacing.s8,
          AppSpacing.screenHorizontal,
          AppSpacing.s8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (!open) ...<Widget>[
              Text(
                'market_detail.closed_notice'.tr,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.s8),
            ],
            Row(
              children: <Widget>[
                button(MarketSide.yes, 'market_detail.buy_yes', colors.yes),
                const SizedBox(width: AppSpacing.s10),
                button(MarketSide.no, 'market_detail.buy_no', colors.no),
              ],
            ),
            if (realMoney)
              TextButton(
                onPressed: open ? onRealMoney : null,
                child: Text('market_detail.real_money'.tr),
              ),
          ],
        ),
      ),
    );
  }
}
