import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/attribution_note.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/cover_listener.dart';
import 'package:foresight/app/widgets/failure_note.dart';
import 'package:foresight/app/widgets/points_text.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/price_pill.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/side_toggle.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/app/widgets/trade_summary.dart';
import 'package:foresight/core/errors/app_failure.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/points.dart';
import 'package:foresight/modules/trade_sheet/trade_sheet_view_model.dart';
import 'package:get/get.dart';

/// The practice trade sheet. The route keeps screen protection on.
class TradeSheetView extends GetView<TradeSheetViewModel> {
  const TradeSheetView({super.key});

  @override
  Widget build(BuildContext context) => CoverListener(
    onCovered: controller.pauseUpdates,
    onUncovered: controller.resumeUpdates,
    child: Scaffold(
      appBar: AppBar(title: Text('trade_sheet.title'.tr)),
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
                label: switch (controller.side.value) {
                  MarketSide.yes => 'trade_sheet.buy_yes'.tr,
                  MarketSide.no => 'trade_sheet.buy_no'.tr,
                },
                loading: controller.submitting.value,
                onPressed: controller.canConfirm
                    ? () => unawaited(controller.confirm())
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
            ViewData(data: final detail) => _Sheet(
              detail: detail,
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

class _Sheet extends StatelessWidget {
  const _Sheet({required this.detail, required this.controller});

  final MarketDetail detail;
  final TradeSheetViewModel controller;

  // The values are read inside Obx, so every change rebuilds the sheet.
  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final balance = controller.balance.value;
    final estimate = controller.estimate;
    final block = controller.block;
    final error = controller.orderError.value;
    final submitting = controller.submitting.value;
    final side = controller.side.value;
    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
        vertical: AppSpacing.screenVertical,
      ),
      children: <Widget>[
        if (controller.askStale.value) ...<Widget>[
          StaleDataBanner(onRetry: () => unawaited(controller.refreshAsk())),
          const SizedBox(height: AppSpacing.sectionGap),
        ],
        ScreenHeading(detail.market.title, icon: Icons.swap_vert_rounded),
        const SizedBox(height: AppSpacing.sectionGap),
        Text(
          'trade_sheet.side'.tr,
          style: theme.textTheme.titleSmall?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.s8),
        SideToggle(
          side: side,
          onChanged: submitting ? null : controller.selectSide,
        ),
        const SizedBox(height: AppSpacing.s12),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              'trade_sheet.price'.tr,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            PricePill(side: side, price: controller.ask),
          ],
        ),
        if (balance != null) ...<Widget>[
          const SizedBox(height: AppSpacing.s8),
          Text(
            'trade_sheet.balance'.trParams(<String, String>{
              'points': PointsText.amount(balance),
            }),
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ],
        const SizedBox(height: AppSpacing.sectionGap),
        _AmountField(controller: controller, enabled: !submitting),
        const SizedBox(height: AppSpacing.s8),
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: <Widget>[
            for (final points in TradeSheetViewModel.quickAmounts)
              ActionChip(
                label: Text(PointsText.amount(Points.whole(points))),
                backgroundColor: controller.amountText.value == '$points'
                    ? theme.colorScheme.secondaryContainer
                    : theme.colorScheme.surface,
                side: BorderSide(
                  color: controller.amountText.value == '$points'
                      ? theme.colorScheme.secondary
                      : theme.colorScheme.outlineVariant,
                ),
                onPressed: submitting
                    ? null
                    : () => controller.pickQuickAmount(points),
              ),
          ],
        ),
        if (block != null) ...<Widget>[
          const SizedBox(height: AppSpacing.s8),
          Semantics(
            liveRegion: true,
            child: Text(
              block.messageKey.tr,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
        if (estimate != null && estimate.contracts > 0) ...<Widget>[
          const SizedBox(height: AppSpacing.sectionGap),
          TradeSummary.estimate(estimate),
        ],
        if (error != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sectionGap),
          FailureNote(failure: error),
        ],
        const SizedBox(height: AppSpacing.sectionGap),
        const AttributionNote(),
        const SizedBox(height: AppSpacing.s8),
        const PracticeDisclaimer(),
      ],
    );
  }
}

/// The amount in whole points. Kept in step with the view model, which
/// owns the value: quick amounts and clean-ups show here too.
class _AmountField extends StatefulWidget {
  const _AmountField({required this.controller, required this.enabled});

  final TradeSheetViewModel controller;
  final bool enabled;

  @override
  State<_AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<_AmountField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.amountText.value,
  );
  late final Worker _worker;

  @override
  void initState() {
    super.initState();
    _worker = ever<String>(widget.controller.amountText, _show);
  }

  void _show(String value) {
    if (_text.text == value) return;
    _text.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void _changed(String raw) {
    widget.controller.setAmountText(raw);
    // A clean-up that leaves the value as it was triggers no worker.
    _show(widget.controller.amountText.value);
  }

  @override
  void dispose() {
    _worker.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    style: Theme.of(context).textTheme.headlineSmall,
    enabled: widget.enabled,
    onChanged: _changed,
    keyboardType: TextInputType.number,
    inputFormatters: <TextInputFormatter>[
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(TradeSheetViewModel.maxAmountDigits),
    ],
    autocorrect: false,
    enableSuggestions: false,
    enableIMEPersonalizedLearning: false,
    decoration: InputDecoration(
      labelText: 'trade_sheet.amount'.tr,
      labelStyle: Theme.of(context).textTheme.bodyMedium,
      suffixStyle: Theme.of(context).textTheme.bodyMedium,
      suffixText: 'trade_sheet.amount_unit'.tr,
    ),
  );
}
