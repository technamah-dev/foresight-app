import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/formatters.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/primary_button.dart';
import 'package:foresight/app/widgets/section_list.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/referrals.dart';
import 'package:foresight/modules/referral/referral_view_model.dart';
import 'package:get/get.dart';

/// Invite friends: the user's code, a friend's code, the friends
/// leaderboard. Server text (names, the reward note) shows as plain text.
class ReferralView extends GetView<ReferralViewModel> {
  const ReferralView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('referral.title'.tr),
      actions: [
        Obx(
          () => IconButton(
            tooltip: 'referral.refresh'.tr,
            icon: const Icon(Icons.refresh_rounded),
            onPressed:
                controller.busy ||
                    controller.state.value is ViewLoading<InviteData>
                ? null
                : () => unawaited(controller.reload()),
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: Obx(
        () => switch (controller.state.value) {
          ViewData(:final data) => _Invite(data: data, controller: controller),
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

class _Invite extends StatelessWidget {
  const _Invite({required this.data, required this.controller});

  final InviteData data;
  final ReferralViewModel controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = data.summary;
    final note = summary.rewardNote;
    final board = data.board;
    return RefreshIndicator(
      onRefresh: controller.reload,
      child: SectionList(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        header: <Widget>[
          Obx(
            () => controller.stale.value
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: StaleDataBanner(
                      messageKey: 'common.stale',
                      onRetry: () => unawaited(controller.reload()),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Spotlight(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'referral.your_code'.tr,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.secondaryContainer,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  summary.code,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.onPrimary,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Obx(
                  () => Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.onPrimary,
                        ),
                        onPressed: controller.replacing.value
                            ? null
                            : () => unawaited(controller.copyCode()),
                        icon: const Icon(Icons.copy),
                        label: Text('referral.copy'.tr),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.onPrimary,
                        ),
                        onPressed: controller.busy
                            ? null
                            : () => unawaited(controller.replaceCode()),
                        icon: const Icon(Icons.autorenew_rounded),
                        label: Text('referral.replace'.tr),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            ReferralViewModel.joinedKey(summary.joinedCount).trParams(
              <String, String>{'count': Formatters.count(summary.joinedCount)},
            ),
          ),
          if (note != null) ...<Widget>[const SizedBox(height: 8), Text(note)],
          const Divider(height: 32),
          Text('referral.friend_code'.tr, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text('referral.link_hint'.tr, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          TextField(
            controller: controller.friendCode,
            maxLength: ReferralCode.maxLength,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => unawaited(controller.redeem()),
            decoration: InputDecoration(
              labelText: 'referral.friend_code_label'.tr,
            ),
          ),
          Obx(
            () => PrimaryButton(
              label: 'referral.redeem'.tr,
              loading: controller.redeeming.value,
              onPressed:
                  controller.replacing.value || controller.savingSharing.value
                  ? null
                  : () => unawaited(controller.redeem()),
            ),
          ),
          const Divider(height: 32),
          Text('referral.leaderboard'.tr, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Obx(
            () => Card(
              margin: EdgeInsets.zero,
              child: SwitchListTile.adaptive(
                title: Text('referral.share'.tr),
                subtitle: Text('referral.share_hint'.tr),
                value: board.sharing,
                onChanged: controller.busy
                    ? null
                    : (value) =>
                          unawaited(controller.changeSharing(sharing: value)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!board.sharing)
            Text('referral.private'.tr)
          else if (board.isAlone)
            Text('referral.alone'.tr),
        ],
        itemCount: !board.sharing || board.isAlone ? 0 : board.entries.length,
        itemBuilder: (context, index) => _EntryRow(entry: board.entries[index]),
      ),
    );
  }
}

/// One friend: rank, name, forecast score and resolved forecasts, read out
/// as one sentence.
class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry});

  final LeaderboardEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rank = entry.rank;
    final brier = entry.brier;
    final name = entry.isYou
        ? 'referral.you'.tr
        : entry.displayName ?? 'referral.friend'.tr;
    final resolved =
        (entry.resolvedCount == 1
                ? 'referral.resolved_one'
                : 'referral.resolved_many')
            .trParams(<String, String>{
              'count': Formatters.count(entry.resolvedCount),
            });
    final label = <String>[
      if (rank == null)
        'referral.unranked'.tr
      else
        'referral.rank'.trParams(<String, String>{'rank': '$rank'}),
      name,
      if (brier == null)
        'portfolio.score_none'.tr
      else
        'referral.score'.trParams(<String, String>{'score': brier.display}),
      resolved,
    ].join('. ');
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Text(
          rank == null ? '—' : '$rank',
          style: theme.textTheme.titleMedium,
        ),
        title: Text(
          name,
          style: entry.isYou
              ? const TextStyle(fontWeight: FontWeight.bold)
              : null,
        ),
        subtitle: Text(resolved),
        trailing: Text(
          brier?.display ?? '—',
          style: theme.textTheme.titleMedium,
        ),
      ),
    );
  }
}
