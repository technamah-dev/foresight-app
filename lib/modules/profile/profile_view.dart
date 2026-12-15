import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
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
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: <Widget>[
        ListTile(
          title: Text(
            account.displayName ?? 'profile.no_name'.tr,
            style: theme.textTheme.titleLarge,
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
              icon: const Icon(Icons.edit_outlined),
              onPressed: controller.busy.value
                  ? null
                  : () => unawaited(controller.editName()),
            ),
          ),
        ),
        const Divider(),
        if (account.isPro)
          ListTile(
            leading: const Icon(Icons.workspace_premium_outlined),
            title: Text('profile.pro_on'.tr),
          )
        else
          ListTile(
            leading: const Icon(Icons.workspace_premium_outlined),
            title: Text('profile.get_pro'.tr),
            subtitle: Text('profile.get_pro_note'.tr),
            trailing: const Icon(Icons.chevron_right),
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
                  secondary: const Icon(Icons.lock_outline),
                  title: Text('profile.app_lock'.tr),
                  subtitle: Text('profile.app_lock_note'.tr),
                  value: controller.appLockOn.value,
                  onChanged: (enabled) =>
                      unawaited(controller.setAppLock(enabled: enabled)),
                )
              : const SizedBox.shrink(),
        ),
        _Link(
          icon: Icons.privacy_tip_outlined,
          titleKey: 'privacy.policy',
          onTap: controller.openPrivacyPolicy,
        ),
        const Divider(),
        Obx(
          () => Column(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text('common.sign_out'.tr),
                enabled: !controller.busy.value,
                onTap: () => unawaited(controller.signOut()),
              ),
              ListTile(
                leading: const Icon(Icons.devices_other_outlined),
                title: Text('profile.sign_out_all'.tr),
                enabled: !controller.busy.value,
                onTap: () => unawaited(controller.signOut(everywhere: true)),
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
    leading: Icon(icon, color: color),
    title: Text(titleKey.tr, style: TextStyle(color: color)),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
