import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/attribution_note.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/cover_listener.dart';
import 'package:foresight/app/widgets/detail_card.dart';
import 'package:foresight/app/widgets/failure_note.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/side_toggle.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/modules/position/position_view_model.dart';
import 'package:get/get.dart';

/// A practice position: open (Sell early, Buy more), closed, just sold, or
/// none in this market.
class PositionView extends GetView<PositionViewModel> {
  const PositionView({super.key});

  @override
  Widget build(BuildContext context) => CoverListener(
    onCovered: controller.pauseUpdates,
    onUncovered: controller.resumeUpdates,
    child: Scaffold(
      appBar: AppBar(title: Text('position.title'.tr)),
      body: SafeArea(
        child: Obx(() {
          final sale = controller.sold.value;
          if (sale != null) return _Sold(sale: sale, controller: controller);
          return switch (controller.state.value) {
            ViewData(data: final position) => _Position(
              position: position,
              controller: controller,
            ),
            ViewEmpty() => EmptyView(
              titleKey: 'position.none_title',
              messageKey: 'position.none',
              icon: Icons.pie_chart_outline,
              actionLabelKey: 'position.view_market',
              onAction: controller.openMarket,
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
          };
        }),
      ),
    ),
  );
}

/// A profit or loss row: "▲ 1 point", read out as "Up 1 point".
DetailRow _pnlRow(Points pnl) => DetailRow(
  'position.pnl'.tr,
  PointsText.changeText(pnl),
  valueLabel: PointsText.label(pnl, change: true),
);

const EdgeInsets _padding = EdgeInsets.symmetric(
  horizontal: AppSpacing.screenHorizontal,
  vertical: AppSpacing.screenVertical,
);

class _Position extends StatelessWidget {
  const _Position({required this.position, required this.controller});

  final PracticePosition position;
  final PositionViewModel controller;

  // The values are read inside Obx, so every change rebuilds the page.
  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final selling = controller.selling.value;
    final error = controller.sellError.value;
    final open = position.isOpen;
    final currentPrice = position.currentPrice;
    final value = position.marketValue;
    final pnl = open ? position.unrealizedPnl : position.realizedPnl;
    return RefreshIndicator(
      onRefresh: controller.reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _padding,
        children: <Widget>[
          if (controller.stale.value) ...<Widget>[
            StaleDataBanner(onRetry: () => unawaited(controller.reload())),
            const SizedBox(height: AppSpacing.sectionGap),
          ],
          Spotlight(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s14,
            ),
            child: Semantics(
              header: true,
              child: Text(
                controller.title.value ?? position.ticker,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: Spotlight.colors.onPrimary,
                  letterSpacing: -.5,
                ),
              ),
            ),
          ),
          if (!open) ...<Widget>[
            const SizedBox(height: AppSpacing.s8),
            Text(
              'position.closed_note'.tr,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          DetailCard(
            rows: <DetailRow>[
              DetailRow(
                'trade_summary.side'.tr,
                SideToggle.label(position.side),
              ),
              DetailRow(
                'trade_summary.shares'.tr,
                Formatters.count(position.contracts),
              ),
              DetailRow(
                'trade_summary.average_price'.tr,
                Formatters.price(position.averagePrice),
              ),
              if (currentPrice != null)
                DetailRow(
                  'position.current_price'.tr,
                  Formatters.price(currentPrice),
                ),
              if (value != null)
                DetailRow('position.value'.tr, PointsText.amount(value)),
              if (pnl != null) _pnlRow(pnl),
              if (open)
                DetailRow(
                  'trade_summary.max_payout'.tr,
                  PointsText.amount(position.maxPayout),
                ),
              DetailRow(
                'position.opened_at'.tr,
                Formatters.date(position.openedAt),
              ),
            ],
          ),
          if (error != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sectionGap),
            FailureNote(failure: error),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          if (open) ...<Widget>[
            PrimaryButton(
              label: 'position.sell'.tr,
              loading: selling,
              onPressed: () => unawaited(controller.sellEarly()),
            ),
            const SizedBox(height: AppSpacing.s8),
            _WideOutlinedButton(
              label: 'position.buy_more'.tr,
              onPressed: selling ? null : () => unawaited(controller.buyMore()),
            ),
          ] else
            _WideOutlinedButton(
              label: 'position.view_market'.tr,
              onPressed: controller.openMarket,
            ),
          const SizedBox(height: AppSpacing.sectionGap),
          const AttributionNote(),
          const SizedBox(height: AppSpacing.s8),
          const PracticeDisclaimer(),
        ],
      ),
    );
  }
}

/// The sale the server confirmed, with its realized P/L.
class _Sold extends StatelessWidget {
  const _Sold({required this.sale, required this.controller});

  final ClosedPosition sale;
  final PositionViewModel controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: _padding,
      children: <Widget>[
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            'position.sold_title'.tr,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Obx(
          () => Text(
            controller.title.value ?? sale.ticker,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        DetailCard(
          rows: <DetailRow>[
            _pnlRow(sale.realizedPnl),
            DetailRow('position.proceeds'.tr, PointsText.amount(sale.proceeds)),
            DetailRow(
              'position.shares_sold'.tr,
              Formatters.count(sale.contracts),
            ),
            DetailRow(
              'position.exit_price'.tr,
              Formatters.price(sale.exitPrice),
            ),
            DetailRow('trade_summary.fee'.tr, PointsText.amount(sale.fee)),
            DetailRow(
              'position.sold_at'.tr,
              Formatters.dateTime(sale.closedAt),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        PrimaryButton(label: 'common.done'.tr, onPressed: controller.done),
        const SizedBox(height: AppSpacing.sectionGap),
        const AttributionNote(),
        const SizedBox(height: AppSpacing.s8),
        const PracticeDisclaimer(),
      ],
    );
  }
}

class _WideOutlinedButton extends StatelessWidget {
  const _WideOutlinedButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    ),
  );
}
