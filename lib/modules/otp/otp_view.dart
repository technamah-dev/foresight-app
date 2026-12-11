import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/otp_code_field.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/modules/otp/otp_view_model.dart';
import 'package:get/get.dart';

class OtpView extends GetView<OtpViewModel> {
  const OtpView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('otp.title'.tr)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenHorizontal,
            vertical: AppSpacing.screenVertical,
          ),
          child: controller.hasChallenge
              ? Obx(() {
                  final verifying = controller.state.value is ViewLoading;
                  final seconds = controller.resendSeconds.value;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Semantics(
                        header: true,
                        child: Text(
                          'otp.heading'.tr,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      Text(
                        'otp.sent_to'.trParams(<String, String>{
                          'destination': controller.maskedDestination,
                        }),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s24),
                      OtpCodeField(
                        controller: controller.codeController,
                        label: 'otp.code_label'.tr,
                        enabled: !verifying,
                        errorText: controller.errorKey.value?.tr,
                        onCompleted: (code) =>
                            unawaited(controller.verify(code)),
                      ),
                      if (verifying) ...<Widget>[
                        const SizedBox(height: AppSpacing.s16),
                        const Center(child: CircularProgressIndicator()),
                      ],
                      const SizedBox(height: AppSpacing.s16),
                      if (seconds > 0)
                        Text(
                          'otp.resend_in'.trParams(<String, String>{
                            'seconds': '$seconds',
                          }),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        )
                      else
                        TextButton(
                          onPressed: controller.resending.value || verifying
                              ? null
                              : () => unawaited(controller.resend()),
                          child: Text('otp.resend'.tr),
                        ),
                    ],
                  );
                })
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'otp.missing'.tr,
                      style: theme.textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.s24),
                    PrimaryButton(
                      label: 'otp.start_again'.tr,
                      onPressed: controller.startAgain,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
