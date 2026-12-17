import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/modules/launch/launch_view_model.dart';
import 'package:get/get.dart';

class LaunchView extends GetView<LaunchViewModel> {
  const LaunchView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewFailure(:final failure) => ErrorView(
            failure: failure,
            titleKey: 'launch.error_title',
            onRetry: () => unawaited(controller.start()),
            secondaryLabelKey: 'common.sign_out',
            onSecondary: () => unawaited(controller.signOut()),
          ),
          _ => const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ForesightMark(size: 76),
                SizedBox(height: 24),
                LoadingView(labelKey: 'launch.loading'),
              ],
            ),
          ),
        },
      ),
    ),
  );
}
