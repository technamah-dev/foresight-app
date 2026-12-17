import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/services/purchases_service.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/modules/pro/pro_view_model.dart';
import 'package:get/get.dart';

/// The Pro paywall.
class ProView extends GetView<ProViewModel> {
  const ProView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('pro.title'.tr)),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData(data: final ProOffer offer) => _Page(
            child: _Offer(offer: offer, controller: controller),
          ),
          ViewData() => const _Page(
            child: ListTile(
              leading: Icon(Icons.verified_outlined),
              title: _Translated('pro.on'),
            ),
          ),
          ViewEmpty() => const _Page(
            child: ListTile(
              leading: Icon(Icons.hourglass_empty),
              title: _Translated('pro.unavailable'),
            ),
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

class _Translated extends StatelessWidget {
  const _Translated(this.messageKey);

  final String messageKey;

  @override
  Widget build(BuildContext context) => Text(messageKey.tr);
}

/// What Pro adds, then [child].
class _Page extends StatelessWidget {
  const _Page({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(vertical: 8),
    children: <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Spotlight(
          child: Row(
            children: [
              Icon(
                Icons.workspace_premium_rounded,
                color: Theme.of(context).colorScheme.onPrimary,
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'pro.adds'.tr,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const ListTile(
        leading: IconTile(Icons.auto_awesome_outlined),
        title: _Translated('pro.ai_briefs'),
      ),
      const ListTile(
        leading: IconTile(Icons.notifications_active_outlined),
        title: _Translated('pro.custom_alerts'),
      ),
      const Divider(),
      child,
    ],
  );
}

class _Offer extends StatelessWidget {
  const _Offer({required this.offer, required this.controller});

  final ProOffer offer;
  final ProViewModel controller;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Obx(
          () => RadioGroup<ProPackage>(
            groupValue: controller.selected.value,
            onChanged: controller.select,
            child: Column(
              children: <Widget>[
                for (final package in offer.packages)
                  RadioListTile<ProPackage>(
                    value: package,
                    enabled: !controller.busy.value,
                    title: Text(ProViewModel.planKey(package.plan).tr),
                    subtitle: Text(package.priceText),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Obx(
            () => PrimaryButton(
              label: 'pro.subscribe'.tr,
              loading: controller.busy.value,
              onPressed: () => unawaited(controller.subscribe()),
            ),
          ),
        ),
        Obx(
          () => TextButton(
            onPressed: controller.busy.value
                ? null
                : () => unawaited(controller.restore()),
            child: Text('pro.restore'.tr),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text('pro.terms'.tr, style: textTheme.titleSmall),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(offer.terms, style: textTheme.bodySmall),
        ),
      ],
    );
  }
}
