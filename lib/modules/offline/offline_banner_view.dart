import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/modules/offline/offline_banner_view_model.dart';
import 'package:get/get.dart';

/// Puts the offline banner above every route (Sprint 18 spec T1). It sits in
/// `GetMaterialApp.builder` under the app lock. The route below always keeps
/// the same place in the tree, so showing the banner never resets a screen.
/// While it shows, the banner takes the status bar inset from the routes.
class OfflineBannerView extends GetView<OfflineBannerViewModel> {
  const OfflineBannerView({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Obx(() {
    final offline = controller.offline.value;
    final media = MediaQuery.of(context);
    return Column(
      children: <Widget>[
        if (offline)
          _OfflineBanner(
            checking: controller.checking.value,
            onRetry: () => unawaited(controller.check()),
          )
        else
          const SizedBox.shrink(),
        Expanded(
          child: MediaQuery(
            data: offline ? media.removePadding(removeTop: true) : media,
            child: child,
          ),
        ),
      ],
    );
  });
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.checking, required this.onRetry});

  final bool checking;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = SemanticColors.of(context);
    final theme = Theme.of(context);
    return Material(
      color: colors.warningContainer,
      child: SafeArea(
        bottom: false,
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenHorizontal,
              vertical: AppSpacing.s4,
            ),
            child: Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: Icon(Icons.wifi_off_rounded, color: colors.warning),
                ),
                const SizedBox(width: AppSpacing.s8),
                // Try again sits beside the message while both fit, and
                // moves under it at large text sizes.
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.s8,
                        ),
                        child: Text(
                          'offline.banner'.tr,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.warning,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: checking ? null : onRetry,
                        style: TextButton.styleFrom(
                          foregroundColor: colors.warning,
                        ),
                        child: Text('common.retry'.tr),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
