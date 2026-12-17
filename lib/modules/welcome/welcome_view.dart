import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/modules/welcome/welcome_view_model.dart';
import 'package:get/get.dart';

class WelcomeView extends GetView<WelcomeViewModel> {
  const WelcomeView({super.key});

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
                    Spotlight(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 44,
                      ),
                      child: Column(
                        children: [
                          const _Orbit(),
                          const SizedBox(height: AppSpacing.s20),
                          // One line, shrunk to fit: at large text sizes the
                          // name would otherwise break mid-word.
                          Semantics(
                            header: true,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'app.name'.tr,
                                style: theme.textTheme.displayMedium?.copyWith(
                                  color: colors.onPrimary,
                                  letterSpacing: -1.5,
                                ),
                                maxLines: 1,
                                softWrap: false,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s12),
                          Text(
                            'welcome.tagline'.tr,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: colors.onPrimary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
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
                      child: Text(
                        'welcome.have_account'.tr,
                        textAlign: TextAlign.center,
                      ),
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

/// A constellation of topics around the brand mark.
class _Orbit extends StatelessWidget {
  const _Orbit();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox(
        height: 184,
        width: 248,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (final size in [122.0, 174.0])
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: c.onPrimary.withValues(alpha: .30)),
                  color: c.onPrimary.withValues(alpha: .05),
                ),
              ),
            for (final (alignment, icon) in const [
              (Alignment(-.79, -.46), Icons.account_balance_rounded),
              (Alignment(.61, -.78), Icons.currency_bitcoin_rounded),
              (Alignment(.8, .56), Icons.wb_sunny_rounded),
              (Alignment(-.51, .89), Icons.movie_creation_outlined),
            ])
              Align(
                alignment: alignment,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: IconTile(icon, size: 42),
                ),
              ),
            const ForesightMark(size: 86),
          ],
        ),
      ),
    );
  }
}
