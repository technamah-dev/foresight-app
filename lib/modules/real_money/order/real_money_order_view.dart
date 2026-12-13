import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/detail_card.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/side_toggle.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/modules/real_money/order/real_money_order_view_model.dart';
import 'package:get/get.dart';

/// A real-money order: a Phase 2 shell, screen protected by its route.
class RealMoneyOrderView extends GetView<RealMoneyOrderViewModel> {
  const RealMoneyOrderView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('real_money.order.title'.tr)),
    bottomNavigationBar: Obx(
      () => switch (controller.market.value) {
        ViewData() => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenHorizontal,
              AppSpacing.s8,
              AppSpacing.screenHorizontal,
              AppSpacing.s12,
            ),
            child: PrimaryButton(
              label: 'real_money.order.place'.tr,
              loading: controller.submitting.value,
              onPressed: controller.canPlace
                  ? () => unawaited(controller.placeOrder())
                  : null,
            ),
          ),
        ),
        _ => const SizedBox.shrink(),
      },
    ),
    body: SafeArea(
      child: Obx(
        () => switch (controller.market.value) {
          ViewData(data: final detail) => _Order(
            detail: detail,
            controller: controller,
          ),
          ViewFailure(failure: NotFoundFailure()) => const EmptyView(
            titleKey: 'market_detail.not_found_title',
            messageKey: 'market_detail.not_found',
            icon: Icons.search_off,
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

class _Order extends StatelessWidget {
  const _Order({required this.detail, required this.controller});

  final MarketDetail detail;
  final RealMoneyOrderViewModel controller;

  // The values are read inside Obx, so every change rebuilds the order.
  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final submitting = controller.submitting.value;
    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
        vertical: AppSpacing.screenVertical,
      ),
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(detail.market.title, style: theme.textTheme.titleLarge),
        ),
        if (controller.marketClosed) ...<Widget>[
          const SizedBox(height: AppSpacing.s8),
          Text(
            'trade_sheet.market_closed'.tr,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sectionGap),
        Text(
          'trade_sheet.side'.tr,
          style: theme.textTheme.titleSmall?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.s8),
        SideToggle(
          side: controller.side.value,
          onChanged: submitting ? null : controller.selectSide,
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        Text(
          'real_money.order.contracts'.tr,
          style: theme.textTheme.titleSmall?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.s8),
        Row(
          children: <Widget>[
            IconButton.outlined(
              tooltip: 'real_money.order.remove_contract'.tr,
              onPressed: controller.canRemove
                  ? controller.removeContract
                  : null,
              icon: const Icon(Icons.remove),
            ),
            Expanded(
              child: Text(
                Formatters.count(controller.contracts.value),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
            ),
            IconButton.outlined(
              tooltip: 'real_money.order.add_contract'.tr,
              onPressed: controller.canAdd ? controller.addContract : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        DetailCard(
          rows: <DetailRow>[
            DetailRow(
              'real_money.order.price'.tr,
              'real_money.order.price_todo'.tr,
            ),
            DetailRow(
              'real_money.order.fee'.tr,
              'real_money.order.fee_todo'.tr,
            ),
            DetailRow(
              'real_money.order.total'.tr,
              'real_money.order.total_todo'.tr,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        Text(
          'real_money.disclaimer'.tr,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}
