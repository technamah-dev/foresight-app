import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foresight/app/theme/app_spacing.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';
import 'package:foresight/app/widgets/attribution_note.dart';
import 'package:foresight/app/widgets/category_chips.dart';
import 'package:foresight/app/widgets/market_card.dart';
import 'package:foresight/app/widgets/stale_data_banner.dart';
import 'package:foresight/app/widgets/state_views.dart';
import 'package:foresight/core/utils/view_state.dart';
import 'package:foresight/data/models/market.dart';
import 'package:foresight/data/models/market_query.dart';
import 'package:foresight/modules/markets/markets_view_model.dart';
import 'package:get/get.dart';

class MarketsView extends GetView<MarketsViewModel> {
  const MarketsView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('markets.title'.tr),
      actions: <Widget>[
        Obx(
          () => controller.sortEnabled.value
              ? _SortMenu(
                  selected: controller.sort.value,
                  onSelected: controller.selectSort,
                )
              : const SizedBox.shrink(),
        ),
      ],
    ),
    bottomNavigationBar: AppNavigationBar(
      current: AppTab.markets,
      onSelected: controller.selectTab,
    ),
    body: SafeArea(
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenHorizontal,
              AppSpacing.s12,
              AppSpacing.screenHorizontal,
              AppSpacing.s12,
            ),
            child: _SearchField(controller: controller),
          ),
          Obx(
            () => CategoryChips(
              selected: controller.category.value,
              onSelected: controller.selectCategory,
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Expanded(
            child: Obx(
              () => switch (controller.state.value) {
                ViewData(data: final markets) => _MarketList(
                  markets: markets,
                  stale: controller.stale.value,
                  controller: controller,
                ),
                ViewEmpty() =>
                  controller.isFiltered
                      ? EmptyView(
                          titleKey: 'markets.no_results_title',
                          messageKey: 'markets.no_results',
                          icon: Icons.search_off,
                          actionLabelKey: 'markets.clear_filters',
                          onAction: controller.clearFilters,
                        )
                      : EmptyView(
                          messageKey: 'markets.empty',
                          icon: Icons.storefront_outlined,
                          actionLabelKey: 'common.retry',
                          onAction: () => unawaited(controller.reload()),
                        ),
                ViewFailure(:final failure) => ErrorView(
                  failure: failure,
                  onRetry: () => unawaited(controller.reload()),
                ),
                _ => const LoadingView(),
              },
            ),
          ),
        ],
      ),
    ),
  );
}

/// The search box. It follows the view model's text, so clearing the
/// filters from "no results" empties it too.
class _SearchField extends StatefulWidget {
  const _SearchField({required this.controller});

  final MarketsViewModel controller;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final TextEditingController _text;
  late final Worker _follow;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.controller.searchText.value);
    _follow = ever<String>(widget.controller.searchText, (value) {
      if (_text.text != value) _text.text = value;
    });
  }

  @override
  void dispose() {
    _follow.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _text,
    builder: (context, _) => TextField(
      controller: _text,
      onChanged: widget.controller.search,
      onSubmitted: (_) => widget.controller.searchNow(),
      textInputAction: TextInputAction.search,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      inputFormatters: <TextInputFormatter>[
        LengthLimitingTextInputFormatter(MarketQuery.maxSearchLength),
      ],
      decoration: InputDecoration(
        hintText: 'markets.search'.tr,
        hintStyle: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _text.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'markets.clear_search'.tr,
                icon: const Icon(Icons.close),
                onPressed: widget.controller.clearSearch,
              ),
      ),
    ),
  );
}

class _MarketList extends StatelessWidget {
  const _MarketList({
    required this.markets,
    required this.stale,
    required this.controller,
  });

  final List<MarketSummary> markets;
  final bool stale;
  final MarketsViewModel controller;

  @override
  Widget build(BuildContext context) {
    // The credit leads the list: the list pages without end, so a credit at
    // its foot might never be seen (Sprint 23 spec F1-2).
    final lead = stale ? 2 : 1;
    return RefreshIndicator(
      onRefresh: controller.refreshList,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          0,
          AppSpacing.screenHorizontal,
          AppSpacing.screenVertical,
        ),
        itemCount: lead + markets.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s8),
              child: Obx(
                () => AttributionNote(text: controller.attribution.value),
              ),
            );
          }
          if (index < lead) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.itemGap),
              child: StaleDataBanner(
                onRetry: () => unawaited(controller.refreshList()),
              ),
            );
          }
          final position = index - lead;
          if (position == markets.length) {
            return _PagingRow(controller: controller);
          }
          final market = markets[position];
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.itemGap),
            child: MarketCard(
              market: market,
              onTap: () => controller.openMarket(market),
            ),
          );
        },
      ),
    );
  }
}

/// The end of the list: the next page loading by itself, Retry after a
/// failure, or "Load more" after many empty pages.
class _PagingRow extends StatelessWidget {
  const _PagingRow({required this.controller});

  final MarketsViewModel controller;

  @override
  Widget build(BuildContext context) => Obx(() {
    final Widget? paging;
    if (controller.loadMoreFailed.value) {
      paging = Column(
        children: <Widget>[
          Text(
            'markets.load_more_failed'.tr,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          TextButton(
            onPressed: () => unawaited(controller.loadMore()),
            child: Text('common.retry'.tr),
          ),
        ],
      );
    } else if (controller.waitingForLoadMore.value) {
      paging = OutlinedButton(
        onPressed: () => unawaited(controller.loadMore()),
        child: Text('markets.load_more'.tr),
      );
    } else if (controller.loadingMore.value || controller.hasMore.value) {
      if (controller.canLoadMore) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => unawaited(controller.loadMore()),
        );
      }
      paging = const Padding(
        padding: EdgeInsets.all(AppSpacing.s8),
        child: LoadingView(),
      );
    } else {
      paging = null;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[?paging],
    );
  });
}

/// The server's sort orders, offered only when it can sort.
class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.selected, required this.onSelected});

  final MarketSort? selected;
  final ValueChanged<MarketSort?> onSelected;

  static String labelKey(MarketSort? sort) => switch (sort) {
    null => 'markets.sort.default',
    MarketSort.volume => 'markets.sort.volume',
    MarketSort.closingSoon => 'markets.sort.closing_soon',
  };

  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
    tooltip: 'markets.sort'.tr,
    icon: const Icon(Icons.sort),
    // A menu item's value cannot be null (null means "dismissed"), so the
    // items carry an index: 0 is the server's own order.
    onSelected: (index) =>
        onSelected(index == 0 ? null : MarketSort.values[index - 1]),
    itemBuilder: (context) => <PopupMenuEntry<int>>[
      for (final (index, sort) in <MarketSort?>[
        null,
        ...MarketSort.values,
      ].indexed)
        CheckedPopupMenuItem<int>(
          value: index,
          checked: sort == selected,
          child: Text(labelKey(sort).tr),
        ),
    ],
  );
}
