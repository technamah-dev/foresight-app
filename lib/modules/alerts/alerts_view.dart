import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/section_list.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/alert.dart';
import 'package:foresight/modules/alerts/alert_label.dart';
import 'package:foresight/modules/alerts/alerts_view_model.dart';
import 'package:foresight/modules/library/library_page.dart';
import 'package:foresight/modules/library/library_view.dart';
import 'package:get/get.dart';

/// The user's alerts.
class AlertsView extends GetView<AlertsViewModel> {
  const AlertsView({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final page = controller.page.value;
    if (page != LibraryPage.rules) {
      return LibraryView(controller: controller, page: page);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text('alerts.title'.tr),
        actions: [
          if (controller.hasLibrary)
            IconButton(
              tooltip: 'library.inbox'.tr,
              icon: const Icon(Icons.inbox_outlined),
              onPressed: () => unawaited(controller.show(LibraryPage.inbox)),
            ),
        ],
      ),
      body: SafeArea(
        child: Obx(
          () => switch (controller.state.value) {
            ViewData(data: final alerts) => _Alerts(
              alerts: alerts,
              controller: controller,
            ),
            ViewEmpty() => EmptyView(
              messageKey: 'alerts.empty',
              icon: Icons.notifications_none_outlined,
              actionLabelKey: 'alerts.browse',
              onAction: controller.browseMarkets,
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
  });
}

class _Alerts extends StatelessWidget {
  const _Alerts({required this.alerts, required this.controller});

  final List<Alert> alerts;
  final AlertsViewModel controller;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: controller.load,
    child: SectionList(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 8),
      header: <Widget>[
        Obx(
          () => controller.stale.value
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: StaleDataBanner(
                    messageKey: 'common.stale',
                    onRetry: () => unawaited(controller.load()),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        Obx(
          () => controller.notificationsOn.value
              ? const SizedBox.shrink()
              : NotificationsOffNote(
                  onTurnOn: () => unawaited(controller.turnOnNotifications()),
                ),
        ),
      ],
      itemCount: alerts.length,
      itemBuilder: (context, index) {
        final alert = alerts[index];
        return Obx(
          () => ListTile(
            tileColor: Theme.of(context).colorScheme.surface,
            leading: const IconTile(Icons.notifications_active_outlined),
            title: Text(controller.titles.of(alert.ticker)),
            subtitle: Text(alertLabel(alert.type, threshold: alert.threshold)),
            onTap: () => controller.openMarket(alert),
            trailing: IconButton(
              tooltip: 'alerts.delete'.tr,
              icon: Icon(
                Icons.delete_outline,
                color: Theme.of(context).colorScheme.error,
              ),
              onPressed: controller.deleting.contains(alert.id)
                  ? null
                  : () => unawaited(controller.delete(alert)),
            ),
          ),
        );
      },
    ),
  );
}

/// Says notifications are off, with Turn on. Shared with Market alerts.
class NotificationsOffNote extends StatelessWidget {
  const NotificationsOffNote({required this.onTurnOn, super.key});

  final VoidCallback onTurnOn;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const IconTile(Icons.notifications_off_outlined),
    title: Text('alerts.notifications_off'.tr),
    trailing: TextButton(onPressed: onTurnOn, child: Text('alerts.turn_on'.tr)),
  );
}
