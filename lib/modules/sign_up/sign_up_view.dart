import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/otp_challenge.dart';
import 'package:foresight/modules/sign_up/sign_up_view_model.dart';
import 'package:get/get.dart';

class SignUpView extends GetView<SignUpViewModel> {
  const SignUpView({super.key});

  static const double _countryCodeWidth = 96;

  /// From this text scale the channel icons are dropped and the phone fields
  /// stack, so that labels are not cut off.
  static const double _largeTextScale = 1.3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final largeText =
        MediaQuery.textScalerOf(context).scale(1) >= _largeTextScale;
    return Scaffold(
      appBar: AppBar(title: Text('sign_up.title'.tr)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenHorizontal,
            vertical: AppSpacing.screenVertical,
          ),
          child: Obx(() {
            final channel = controller.channel.value;
            final errorKey = controller.inputErrorKey.value;
            final state = controller.state.value;
            return AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  ScreenHeading(
                    'sign_up.heading'.tr,
                    icon: Icons.person_add_alt_1_rounded,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'sign_up.subtitle'.tr,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s24),
                  SegmentedButton<OtpChannel>(
                    segments: <ButtonSegment<OtpChannel>>[
                      ButtonSegment<OtpChannel>(
                        value: OtpChannel.phone,
                        label: Text('sign_up.phone'.tr),
                        icon: largeText
                            ? null
                            : const Icon(Icons.phone_outlined),
                      ),
                      ButtonSegment<OtpChannel>(
                        value: OtpChannel.email,
                        label: Text('sign_up.email'.tr),
                        icon: largeText ? null : const Icon(Icons.mail_outline),
                      ),
                    ],
                    selected: <OtpChannel>{channel},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) =>
                        controller.selectChannel(selection.single),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  if (channel == OtpChannel.phone)
                    _PhoneFields(
                      controller: controller,
                      errorText: errorKey?.tr,
                      countryCodeWidth: _countryCodeWidth,
                      stacked: largeText,
                    )
                  else
                    TextFormField(
                      key: const ValueKey<String>('email'),
                      initialValue: controller.email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      autofillHints: const <String>[AutofillHints.email],
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      decoration: InputDecoration(
                        labelText: 'sign_up.email_address'.tr,
                        errorText: errorKey?.tr,
                      ),
                      onChanged: controller.emailChanged,
                      onFieldSubmitted: (_) => unawaited(controller.sendCode()),
                    ),
                  if (state case ViewFailure(:final failure)) ...<Widget>[
                    const SizedBox(height: AppSpacing.s12),
                    Text(
                      failure.messageKey.tr,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s24),
                  PrimaryButton(
                    label: 'sign_up.send_code'.tr,
                    loading: state is ViewLoading<void>,
                    onPressed: () => unawaited(controller.sendCode()),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  // TODO(owner): link the Terms of Service (S2-2).
                  Text(
                    'sign_up.terms'.tr,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  TextButton(
                    onPressed: controller.openPrivacyPolicy,
                    child: Text('privacy.policy'.tr),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _PhoneFields extends StatelessWidget {
  const _PhoneFields({
    required this.controller,
    required this.errorText,
    required this.countryCodeWidth,
    required this.stacked,
  });

  final SignUpViewModel controller;
  final String? errorText;
  final double countryCodeWidth;

  /// The country code above the number, full width, for large text.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final countryCode = TextFormField(
      key: const ValueKey<String>('country_code'),
      initialValue: controller.countryCode,
      keyboardType: TextInputType.phone,
      autofillHints: const <String>[AutofillHints.telephoneNumberCountryCode],
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.allow(RegExp(r'[+\d]')),
        LengthLimitingTextInputFormatter(4),
      ],
      decoration: InputDecoration(labelText: 'sign_up.country_code'.tr),
      onChanged: controller.countryCodeChanged,
    );
    final number = TextFormField(
      key: const ValueKey<String>('phone_number'),
      initialValue: controller.phoneNumber,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      autofillHints: const <String>[AutofillHints.telephoneNumberNational],
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.allow(RegExp(r'[\d ()-]')),
        LengthLimitingTextInputFormatter(20),
      ],
      decoration: InputDecoration(
        labelText: 'sign_up.phone_number'.tr,
        errorText: errorText,
      ),
      onChanged: controller.phoneNumberChanged,
      onFieldSubmitted: (_) => unawaited(controller.sendCode()),
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          countryCode,
          const SizedBox(height: AppSpacing.s16),
          number,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(width: countryCodeWidth, child: countryCode),
        const SizedBox(width: AppSpacing.s8),
        Expanded(child: number),
      ],
    );
  }
}
