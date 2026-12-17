import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/brand.dart';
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
          final blocked =
              controller.isLocked.value ||
              controller.updateRequired.value ||
              controller.showWarning.value;
          return ExcludeFocus(
            excluding: blocked,
            child: IgnorePointer(
              ignoring: blocked,
              child: ExcludeSemantics(excluding: blocked, child: child),
            ),
          );
        }),
        Obx(() {
          if (controller.updateRequired.value) {
            return const Positioned.fill(
              child: _SecurityNotice('app.update_required'),
            );
          }
          if (controller.isLocked.value) {
            return const Positioned.fill(child: _LockScreen());
          }
          if (controller.showWarning.value) {
            return Positioned.fill(
              child: _SecurityNotice(
                'app.device_warning',
                onContinue: controller.dismissWarning,
              ),
            );
          }
          return const SizedBox.shrink();
        }),
      ],
    );
  }
}

class _SecurityNotice extends StatelessWidget {
  const _SecurityNotice(this.message, {this.onContinue});

  final String message;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) => Material(
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Center(child: IconTile(Icons.security, size: 72)),
              const SizedBox(height: AppSpacing.s16),
              Semantics(
                liveRegion: true,
                child: Text(
                  message.tr,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              if (onContinue != null) ...[
                const SizedBox(height: AppSpacing.s24),
                FilledButton(
                  onPressed: onContinue,
                  child: Text('common.continue'.tr),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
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
                Semantics(
                  label: 'app_lock.icon_label'.tr,
                  image: true,
                  child: Center(
                    child: IconTile(
                      Icons.lock_outline,
                      size: 72,
                      color: colors.primary,
                    ),
                  ),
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
                      minimumSize: const Size.fromHeight(AppSizes.buttonHeight),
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
