import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/modules/age_risk/age_risk_view_model.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class AgeRiskView extends GetView<AgeRiskViewModel> {
  const AgeRiskView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('age_risk.title'.tr)),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData(:final data) => _Form(content: data, controller: controller),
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

class _Form extends StatelessWidget {
  const _Form({required this.content, required this.controller});

  final AgeRiskContent content;
  final AgeRiskViewModel controller;

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: controller.initialPickerDate,
      firstDate: controller.firstPickerDate,
      lastDate: controller.today,
      initialEntryMode: DatePickerEntryMode.input,
      helpText: 'age_risk.choose_date'.tr,
    );
    if (picked != null) controller.setDateOfBirth(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
        vertical: AppSpacing.screenVertical,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(
              'age_risk.heading'.tr,
              style: theme.textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          _LegalText(
            titleKey: 'age_risk.how_contracts_work',
            text: content.disclosures.howContractsWork,
          ),
          const SizedBox(height: AppSpacing.s12),
          _LegalText(
            titleKey: 'age_risk.risk_disclosure',
            text: content.disclosures.riskDisclosure,
          ),
          const SizedBox(height: AppSpacing.s16),
          const PracticeDisclaimer(),
          const SizedBox(height: AppSpacing.s24),
          Obx(() {
            final birth = controller.dateOfBirth.value;
            final underAge = controller.underAge;
            final errorKey = controller.submitErrorKey.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Semantics(
                  button: true,
                  child: InkWell(
                    onTap: () => unawaited(_pickDate(context)),
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppRadius.input),
                    ),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'age_risk.date_of_birth'.tr,
                        suffixIcon: const Icon(Icons.calendar_today_outlined),
                        errorText: underAge
                            ? 'age_risk.under_age'.trParams(<String, String>{
                                'age': '${content.minimumAge}',
                              })
                            : null,
                      ),
                      isEmpty: birth == null,
                      child: Text(
                        birth == null
                            ? ''
                            : DateFormat.yMMMd(Get.locale?.toLanguageTag())
                                  .format(birth),
                      ),
                    ),
                  ),
                ),
                if (underAge) ...<Widget>[
                  const SizedBox(height: AppSpacing.s8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: controller.deleteAccount,
                      child: Text('common.delete_account'.tr),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.s12),
                CheckboxListTile(
                  value: controller.understood.value,
                  onChanged: (value) =>
                      controller.understood.value = value ?? false,
                  title: Text('age_risk.understand'.tr),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
                if (errorKey != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    errorKey.tr,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.s16),
                PrimaryButton(
                  label: 'common.continue'.tr,
                  loading: controller.submitting.value,
                  onPressed: controller.canContinue
                      ? () => unawaited(controller.submit())
                      : null,
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

/// A server-provided legal text under a heading. Shown as plain text, never
/// interpreted as markup.
class _LegalText extends StatelessWidget {
  const _LegalText({required this.titleKey, required this.text});

  final String titleKey;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(titleKey.tr, style: theme.textTheme.titleMedium),
            ),
            const SizedBox(height: AppSpacing.s8),
            Text(text, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
