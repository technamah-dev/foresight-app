import 'package:flutter/material.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:get/get.dart';

/// The top-level tabs.
enum AppTab {
  home(Routes.home),
  markets(Routes.markets),
  portfolio(Routes.portfolio),
  profile(Routes.profile);

  AppTab(this.route);

  /// The tab's screen. Switching tabs replaces the stack with it.
  final String route;
}

/// The bottom bar shared by the four tabs. It reports a change of tab; the
/// screen decides how to switch.
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    required this.current,
    required this.onSelected,
    super.key,
  });

  final AppTab current;
  final ValueChanged<AppTab> onSelected;

  /// Tab labels stay readable up to this text scale; beyond it they would
  /// not fit four across a phone.
  static const double maxTextScale = 1.3;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: maxTextScale,
    child: NavigationBar(
      selectedIndex: current.index,
      onDestinationSelected: (index) {
        final tab = AppTab.values[index];
        if (tab != current) onSelected(tab);
      },
      destinations: <NavigationDestination>[
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home_rounded),
          label: 'nav.home'.tr,
        ),
        NavigationDestination(
          icon: const Icon(Icons.explore_outlined),
          selectedIcon: const Icon(Icons.explore_rounded),
          label: 'nav.markets'.tr,
        ),
        NavigationDestination(
          icon: const Icon(Icons.pie_chart_outline),
          selectedIcon: const Icon(Icons.pie_chart_rounded),
          label: 'nav.portfolio'.tr,
        ),
        NavigationDestination(
          icon: const Icon(Icons.person_outline),
          selectedIcon: const Icon(Icons.person_rounded),
          label: 'nav.profile'.tr,
        ),
      ],
    ),
  );
}
