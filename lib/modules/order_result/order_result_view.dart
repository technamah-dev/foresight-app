import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/attribution_note.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/detail_card.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/side_toggle.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/data/models/practice.dart';
import 'package:foresight/modules/order_result/order_result_view_model.dart';
import 'package:get/get.dart';

/// What the server filled. Without a fill it shows a spinner while the view
/// model moves on to the portfolio.
class OrderResultView extends GetView<OrderResultViewModel> {
  const OrderResultView({super.key});

  @override
  Widget build(BuildContext context) {
    final fill = controller.fill;
    return Scaffold(
      appBar: AppBar(title: Text('order_result.title'.tr)),
      body: SafeArea(
        child: fill == null
            ? const LoadingView()
            : _Result(fill: fill, controller: controller),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.fill, required this.controller});

  final OrderFill fill;
  final OrderResultViewModel controller;

  static const double _iconSize = 48;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final side = SideToggle.label(fill.side);
    final shares = Formatters.count(fill.contracts);
    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
        vertical: AppSpacing.screenVertical,
      ),
      children: <Widget>[
        const ExcludeSemantics(
          child: Center(
            child: IconTile(Icons.task_alt_rounded, size: _iconSize * 1.5),
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        Semantics(
          header: true,
          child: Text(
            (fill.contracts == 1
                    ? 'order_result.bought_one'
                    : 'order_result.bought_many')
                .trParams(<String, String>{'count': shares, 'side': side}),
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Obx(
          () => Text(
            controller.title.value ?? fill.ticker,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        DetailCard(
          rows: <DetailRow>[
            DetailRow('trade_summary.side'.tr, side),
            DetailRow('trade_summary.shares'.tr, shares),
            DetailRow(
              'trade_summary.average_price'.tr,
              Formatters.price(fill.averagePrice),
            ),
            DetailRow('trade_summary.cost'.tr, PointsText.amount(fill.cost)),
            DetailRow(
              'trade_summary.max_payout'.tr,
              PointsText.amount(fill.maxPayout),
            ),
            DetailRow('trade_summary.fee'.tr, PointsText.amount(fill.fee)),
            DetailRow(
              'order_result.filled_at'.tr,
              Formatters.dateTime(fill.filledAt),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        PrimaryButton(
          label: 'order_result.view_position'.tr,
          onPressed: controller.viewPosition,
        ),
        const SizedBox(height: AppSpacing.s8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: controller.done,
            child: Text('common.done'.tr),
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        const AttributionNote(),
        const SizedBox(height: AppSpacing.s8),
        const PracticeDisclaimer(),
      ],
    );
  }
}
