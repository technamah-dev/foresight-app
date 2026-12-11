import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/modules/welcome/welcome_view_model.dart';
import 'package:get/get.dart';

class WelcomeView extends GetView<WelcomeViewModel> {
  const WelcomeView({super.key});

  static const double _logoSize = 64;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenHorizontal,
              vertical: AppSpacing.screenVertical,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight:
                    constraints.maxHeight - 2 * AppSpacing.screenVertical,
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Spacer(),
                    ExcludeSemantics(
                      child: Icon(
                        Icons.insights,
                        size: _logoSize,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Semantics(
                      header: true,
                      child: Text(
                        'app.name'.tr,
                        style: theme.textTheme.displaySmall,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      'welcome.tagline'.tr,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const Spacer(),
                    const SizedBox(height: AppSpacing.s24),
                    const PracticeDisclaimer(),
                    const SizedBox(height: AppSpacing.s16),
                    PrimaryButton(
                      label: 'welcome.get_started'.tr,
                      onPressed: controller.getStarted,
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    OutlinedButton(
                      onPressed: controller.signIn,
                      child: Text('welcome.have_account'.tr),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
