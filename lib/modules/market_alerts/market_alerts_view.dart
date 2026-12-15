import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/modules/alerts/alert_label.dart';
import 'package:foresight/modules/alerts/alerts_view.dart';
import 'package:foresight/modules/market_alerts/market_alerts_view_model.dart';
import 'package:get/get.dart';

/// One market's alerts, from the bell on Market detail.
class MarketAlertsView extends GetView<MarketAlertsViewModel> {
  const MarketAlertsView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('market_alerts.title'.tr)),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData() => _Alerts(controller: controller),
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

class _Alerts extends StatelessWidget {
  const _Alerts({required this.controller});

  final MarketAlertsViewModel controller;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Obx(
            () => Text(controller.title, style: textTheme.titleMedium),
          ),
        ),
        Obx(
          () => controller.showNotificationsNote
              ? NotificationsOffNote(
                  onTurnOn: () => unawaited(controller.turnOnNotifications()),
                )
              : const SizedBox.shrink(),
        ),
        for (final type in AlertType.standard)
          Obx(
            () => SwitchListTile(
              title: Text(alertLabel(type)),
              value: controller.isOn(type),
              onChanged: controller.saving.containsKey(type)
                  ? null
                  : (on) => unawaited(controller.setAlert(type, on: on)),
            ),
          ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text('market_alerts.custom'.tr, style: textTheme.titleSmall),
        ),
        Obx(
          () => controller.pro.value
              ? _CustomForm(controller: controller)
              : _ProNote(controller: controller),
        ),
        Obx(
          () => Column(
            children: <Widget>[
              for (final alert in controller.customAlerts)
                ListTile(
                  title: Text(
                    alertLabel(alert.type, threshold: alert.threshold),
                  ),
                  trailing: IconButton(
                    tooltip: 'alerts.delete'.tr,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: controller.deleting.contains(alert.id)
                        ? null
                        : () => unawaited(controller.delete(alert)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomForm extends StatelessWidget {
  const _CustomForm({required this.controller});

  final MarketAlertsViewModel controller;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Obx(
        () => RadioGroup<AlertType>(
          groupValue: controller.customType.value,
          onChanged: controller.selectType,
          child: Column(
            children: <Widget>[
              RadioListTile<AlertType>(
                value: AlertType.priceAbove,
                title: Text('market_alerts.at_or_above'.tr),
              ),
              RadioListTile<AlertType>(
                value: AlertType.priceBelow,
                title: Text('market_alerts.at_or_below'.tr),
              ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          controller: controller.price,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          decoration: InputDecoration(
            labelText: 'market_alerts.price'.tr,
            helperText: 'market_alerts.price_help'.tr,
          ),
          onSubmitted: (_) => unawaited(controller.addCustom()),
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Obx(
          () => PrimaryButton(
            label: 'market_alerts.add'.tr,
            loading: controller.adding.value,
            onPressed: () => unawaited(controller.addCustom()),
          ),
        ),
      ),
    ],
  );
}

class _ProNote extends StatelessWidget {
  const _ProNote({required this.controller});

  final MarketAlertsViewModel controller;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('market_alerts.pro_note'.tr),
        TextButton(
          onPressed: () => unawaited(controller.openPro()),
          child: Text('market_alerts.get_pro'.tr),
        ),
      ],
    ),
  );
}
