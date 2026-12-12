import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/detail_card.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/side_toggle.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/modules/payout/payout_view_model.dart';
import 'package:get/get.dart';

/// A settled position's payout.
class PayoutView extends GetView<PayoutViewModel> {
  const PayoutView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('payout.title'.tr)),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData(
            data: PracticePosition(
                  :final result?,
                  :final payout?,
                  :final realizedPnl?,
                ) &&
                final position,
          ) =>
            _Payout(
              position: position,
              result: result,
              payout: payout,
              realizedPnl: realizedPnl,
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
        },
      ),
    ),
  );
}

class _Payout extends StatelessWidget {
  const _Payout({
    required this.position,
    required this.result,
    required this.payout,
    required this.realizedPnl,
    required this.controller,
  });

  final PracticePosition position;
  final MarketSide result;
  final Points payout;
  final Points realizedPnl;
  final PayoutViewModel controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final side = SideToggle.label(position.side);
    final resultLabel = SideToggle.label(result);
    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
        vertical: AppSpacing.screenVertical,
      ),
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            'payout.resolved'.trParams(<String, String>{'result': resultLabel}),
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Obx(
          () => Text(
            controller.title.value ?? position.ticker,
            style: theme.textTheme.bodyLarge?.copyWith(color: muted),
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          (position.won ? 'payout.right' : 'payout.wrong').trParams(
            <String, String>{'side': side},
          ),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        DetailCard(
          rows: <DetailRow>[
            DetailRow('payout.result'.tr, resultLabel),
            DetailRow('trade_summary.side'.tr, side),
            DetailRow(
              'trade_summary.shares'.tr,
              Formatters.count(position.contracts),
            ),
            DetailRow('payout.payout'.tr, PointsText.amount(payout)),
            DetailRow(
              'trade_summary.cost'.tr,
              PointsText.amount(position.cost),
            ),
            DetailRow(
              'position.pnl'.tr,
              PointsText.changeText(realizedPnl),
              valueLabel: PointsText.label(realizedPnl, change: true),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        PrimaryButton(label: 'common.done'.tr, onPressed: controller.done),
        const SizedBox(height: AppSpacing.sectionGap),
        const PracticeDisclaimer(),
      ],
    );
  }
}
