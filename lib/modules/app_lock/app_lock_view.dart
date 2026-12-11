import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/modules/app_lock/app_lock_view_model.dart';
import 'package:get/get.dart';

/// Covers the whole app while it is locked. It sits above the Navigator (in
/// `GetMaterialApp.builder`), so it depends on no route. The app underneath
/// stays mounted, keeps its state and is hidden from touch and from screen
/// readers.
class AppLockView extends GetView<AppLockViewModel> {
  const AppLockView({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Obx(() {
          final locked = controller.isLocked.value;
          return IgnorePointer(
            ignoring: locked,
            child: ExcludeSemantics(excluding: locked, child: child),
          );
        }),
        Obx(
          () => controller.isLocked.value
              ? const Positioned.fill(child: _LockScreen())
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _LockScreen extends GetView<AppLockViewModel> {
  const _LockScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surface,
      child: SafeArea(
        child: Center(
          // Scrolls instead of overflowing at 200% text scale.
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenHorizontal,
              vertical: AppSpacing.screenVertical,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 48,
                  color: colors.primary,
                  semanticLabel: 'app_lock.icon_label'.tr,
                ),
                const SizedBox(height: AppSpacing.s16),
                Semantics(
                  header: true,
                  child: Text(
                    'app_lock.title'.tr,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: colors.onSurface,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  'app_lock.message'.tr,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                Obx(() {
                  final key = controller.errorKey.value;
                  if (key == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s16),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        key.tr,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.error,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }),
                const SizedBox(height: AppSpacing.s24),
                Obx(
                  () => FilledButton(
                    onPressed: controller.isBusy.value
                        ? null
                        : controller.unlock,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        AppSizes.buttonHeight,
                      ),
                    ),
                    child: Text('app_lock.unlock'.tr),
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
