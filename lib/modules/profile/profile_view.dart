import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/account.dart';
import 'package:foresight/modules/profile/profile_view_model.dart';
import 'package:get/get.dart';

/// Profile and settings, a tab. Screen protected: it shows contact details.
class ProfileView extends GetView<ProfileViewModel> {
  const ProfileView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('profile.title'.tr)),
    bottomNavigationBar: AppNavigationBar(
      current: AppTab.profile,
      onSelected: controller.selectTab,
    ),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData(data: final account) => _Profile(
            account: account,
            controller: controller,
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

class _Profile extends StatelessWidget {
  const _Profile({required this.account, required this.controller});

  final Account account;
  final ProfileViewModel controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contact = account.email ?? account.phone;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        Spotlight(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: ListTile(
            leading:
                MediaQuery.sizeOf(context).width >= 380 &&
                    MediaQuery.textScalerOf(context).scale(14) < 20
                ? IconTile(
                    Icons.person_rounded,
                    size: 48,
                    color: Spotlight.colors.onPrimary,
                  )
                : null,
            subtitleTextStyle: theme.textTheme.bodySmall?.copyWith(
              color: Spotlight.colors.secondaryContainer,
            ),
            title: Text(
              account.displayName ?? 'profile.no_name'.tr,
              style: theme.textTheme.titleLarge?.copyWith(
                color: Spotlight.colors.onPrimary,
              ),
            ),
            subtitle: Text(
              <String>[
                ?contact,
                'profile.region'.trParams(<String, String>{
                  'region': account.region,
                }),
              ].join('\n'),
            ),
            isThreeLine: contact != null,
            trailing: Obx(
              () => IconButton(
                tooltip: 'profile.edit_name'.tr,
                icon: Icon(
                  Icons.edit_outlined,
                  color: Spotlight.colors.onPrimary,
                ),
                onPressed: controller.busy.value
                    ? null
                    : () => unawaited(controller.editName()),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              if (account.isPro)
                ListTile(
                  leading: IconTile(
                    Icons.workspace_premium_rounded,
                    color: theme.colorScheme.tertiary,
                  ),
                  title: Text('profile.pro_on'.tr),
                )
              else
                ListTile(
                  leading: IconTile(
                    Icons.workspace_premium_rounded,
                    color: theme.colorScheme.tertiary,
                  ),
                  title: Text('profile.get_pro'.tr),
                  subtitle: Text('profile.get_pro_note'.tr),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  onTap: () => unawaited(controller.openPro()),
                ),
              _Link(
                icon: Icons.notifications_outlined,
                titleKey: 'profile.alerts',
                onTap: controller.openAlerts,
              ),
              _Link(
                icon: Icons.group_add_outlined,
                titleKey: 'profile.invite',
                onTap: controller.openInvite,
              ),
              _Link(
                icon: Icons.timer_outlined,
                titleKey: 'profile.reminders',
                onTap: controller.openLimits,
              ),
              if (controller.showsRealMoney)
                _Link(
                  icon: Icons.account_balance_outlined,
                  titleKey: 'profile.real_money',
                  onTap: controller.openRealMoney,
                ),
              Obx(
                () => controller.appLockAvailable.value
                    ? SwitchListTile(
                        activeTrackColor: theme.colorScheme.secondary,
                        secondary: const IconTile(Icons.lock_outline),
                        title: Text('profile.app_lock'.tr),
                        subtitle: Text('profile.app_lock_note'.tr),
                        value: controller.appLockOn.value,
                        onChanged: (enabled) =>
                            unawaited(controller.setAppLock(enabled: enabled)),
                      )
                    : const SizedBox.shrink(),
              ),
              Obx(
                () => ListTile(
                  leading: const IconTile(Icons.dark_mode_outlined),
                  title: Text('profile.theme'.tr),
                  subtitle: Text(
                    ProfileViewModel.themeLabelKey(controller.theme.value).tr,
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  onTap: () => unawaited(controller.chooseTheme()),
                ),
              ),
              _Link(
                icon: Icons.privacy_tip_outlined,
                titleKey: 'privacy.policy',
                onTap: controller.openPrivacyPolicy,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              Obx(
                () => Column(
                  children: <Widget>[
                    ListTile(
                      leading: const IconTile(Icons.manage_accounts_outlined),
                      title: Text('profile.sessions'.tr),
                      subtitle: Text('profile.sessions_hint'.tr),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      enabled: !controller.busy.value,
                      onTap: () => unawaited(controller.reviewSessions()),
                    ),
                    ListTile(
                      leading: const IconTile(Icons.logout),
                      title: Text('common.sign_out'.tr),
                      enabled: !controller.busy.value,
                      onTap: () => unawaited(controller.signOut()),
                    ),
                    ListTile(
                      leading: const IconTile(Icons.devices_other_outlined),
                      title: Text('profile.sign_out_all'.tr),
                      enabled: !controller.busy.value,
                      onTap: () =>
                          unawaited(controller.signOut(everywhere: true)),
                    ),
                  ],
                ),
              ),
              _Link(
                icon: Icons.delete_outline,
                titleKey: 'common.delete_account',
                onTap: controller.openAccountDeletion,
                color: theme.colorScheme.error,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({
    required this.icon,
    required this.titleKey,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String titleKey;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: IconTile(icon, color: color),
    title: Text(titleKey.tr, style: TextStyle(color: color)),
    trailing: Icon(
      Icons.chevron_right_rounded,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    onTap: onTap,
  );
}
