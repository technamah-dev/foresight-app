import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/app/widgets/attribution_note.dart';
import 'package:foresight/app/widgets/brand.dart';
import 'package:foresight/app/widgets/category_chips.dart';
import 'package:foresight/app/widgets/cover_listener.dart';
import 'package:foresight/app/widgets/market_card.dart';
import 'package:foresight/app/widgets/practice_disclaimer.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/domain/discover.dart';
import 'package:foresight/modules/home/home_view_model.dart';
import 'package:foresight/modules/library/library_page.dart';
import 'package:get/get.dart';

class HomeView extends GetView<HomeViewModel> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) => CoverListener(
    onCovered: controller.pauseUpdates,
    onUncovered: controller.resumeUpdates,
    child: Scaffold(
      appBar: AppBar(
        title: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              const ForesightMark(size: 34),
              const SizedBox(width: AppSpacing.s10),
              Flexible(child: Text('home.title'.tr)),
              if (MediaQuery.textScalerOf(context).scale(16) <= 22 &&
                  constraints.maxWidth >= 245)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.s10),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text(
                        'home.practice'.tr,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: Theme.of(context).colorScheme.secondary,
                            ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'library.saved'.tr,
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () => controller.openLibrary(LibraryPage.saved),
          ),
          IconButton(
            tooltip: 'library.inbox'.tr,
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () => controller.openLibrary(LibraryPage.inbox),
          ),
        ],
      ),
      bottomNavigationBar: AppNavigationBar(
        current: AppTab.home,
        onSelected: controller.selectTab,
      ),
      body: SafeArea(
        child: Obx(
          () => switch (controller.state.value) {
            ViewData(data: final discover) => _Discover(
              discover: discover,
              stale: controller.stale.value,
              attribution: controller.attribution.value,
              showProBanner: controller.showProBanner,
              controller: controller,
            ),
            ViewEmpty() => EmptyView(
              messageKey: 'home.empty',
              icon: Icons.storefront_outlined,
              actionLabelKey: 'common.retry',
              onAction: () => unawaited(controller.load(refresh: true)),
            ),
            ViewFailure(:final failure) => ErrorView(
              failure: failure,
              onRetry: () => unawaited(controller.load()),
            ),
            _ => const LoadingView(),
          },
        ),
      ),
    ),
  );
}

class _Discover extends StatelessWidget {
  const _Discover({
    required this.discover,
    required this.stale,
    required this.attribution,
    required this.showProBanner,
    required this.controller,
  });

  final Discover discover;
  final bool stale;
  final String? attribution;
  final bool showProBanner;
  final HomeViewModel controller;

  static const EdgeInsets _side = EdgeInsets.symmetric(
    horizontal: AppSpacing.screenHorizontal,
  );

  @override
  Widget build(BuildContext context) {
    final featured = discover.featured;
    return RefreshIndicator(
      onRefresh: () => controller.load(refresh: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s16),
        children: <Widget>[
          if (stale) ...<Widget>[
            Padding(
              padding: _side,
              child: StaleDataBanner(
                onRetry: () => unawaited(controller.load(refresh: true)),
              ),
            ),
            const SizedBox(height: AppSpacing.sectionGap),
          ],
          CategoryChips.links(onSelected: controller.openCategory),
          const SizedBox(height: AppSpacing.sectionGap),
          Padding(
            padding: _side,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (featured != null) ...<Widget>[
                  const _SectionTitle('home.featured'),
                  const SizedBox(height: AppSpacing.itemGap),
                  MarketCard(
                    market: featured,
                    featured: true,
                    onTap: () => controller.openMarket(featured),
                  ),
                ],
                if (discover.trending.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sectionGap),
                  const _SectionTitle('home.trending'),
                  for (final market in discover.trending) ...<Widget>[
                    const SizedBox(height: AppSpacing.itemGap),
                    MarketCard(
                      market: market,
                      onTap: () => controller.openMarket(market),
                    ),
                  ],
                ],
                if (showProBanner) ...<Widget>[
                  const SizedBox(height: AppSpacing.sectionGap),
                  _ProBanner(onOpen: controller.openPro),
                ],
                const SizedBox(height: AppSpacing.sectionGap),
                AttributionNote(text: attribution),
                const SizedBox(height: AppSpacing.s8),
                const PracticeDisclaimer(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.labelKey);

  final String labelKey;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Row(
      children: [
        Icon(
          labelKey == 'home.featured'
              ? Icons.bolt_rounded
              : Icons.trending_up_rounded,
          color: Theme.of(context).colorScheme.secondary,
          size: 22,
        ),
        const SizedBox(width: AppSpacing.s6),
        Flexible(
          child: Text(
            labelKey.tr,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ],
    ),
  );
}

/// Pro, for users who do not have it.
class _ProBanner extends StatelessWidget {
  const _ProBanner({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = SemanticColors.of(context);
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.proContainerSubtle,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: colors.proContainer),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: [
                Icon(
                  Icons.workspace_premium_rounded,
                  color: colors.pro,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.s8),
                Flexible(
                  child: Text(
                    'home.pro_title'.tr,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.pro,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s4),
            Text('home.pro_body'.tr, style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.s8),
            TextButton(
              onPressed: onOpen,
              style: TextButton.styleFrom(foregroundColor: colors.pro),
              child: Text('home.pro_action'.tr),
            ),
          ],
        ),
      ),
    );
  }
}
