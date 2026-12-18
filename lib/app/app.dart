import 'package:flutter/material.dart';
import 'package:foresight/app/routes/app_pages.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/theme/app_theme.dart';
import 'package:foresight/app/translations/app_translations.dart';
import 'package:foresight/core/security/privacy_cover.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/core/services/route_visibility.dart';
import 'package:foresight/core/services/theme_service.dart';
import 'package:foresight/modules/app_lock/app_lock_view.dart';
import 'package:foresight/modules/offline/offline_banner_view.dart';
import 'package:get/get.dart';

class ForesightApp extends StatelessWidget {
  const ForesightApp({required this.initialBinding, this.theme, super.key});

  /// Tests pass a binding that registers fakes.
  final Bindings initialBinding;

  /// The theme picked in Profile (Sprint 24 spec T2). Without one the app
  /// follows the phone's dark-mode setting.
  final ThemeService? theme;

  static ThemeMode modeFor(ThemeChoice choice) => switch (choice) {
    ThemeChoice.system => ThemeMode.system,
    ThemeChoice.light => ThemeMode.light,
    ThemeChoice.dark => ThemeMode.dark,
  };

  @override
  Widget build(BuildContext context) {
    final theme = this.theme;
    if (theme == null) return _app(ThemeMode.system);
    // A new choice rebuilds the app with the new mode, so every screen and
    // the lock overlay change at once.
    return Obx(() => _app(modeFor(theme.choice.value)));
  }

  Widget _app(ThemeMode mode) {
    return GetMaterialApp(
      enableLog: false,
      onGenerateTitle: (_) => 'app.name'.tr,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // ThemeMode.system follows the phone's dark-mode setting (Sprint 22
      // spec D1); Profile can pick light or dark instead (Sprint 24).
      themeMode: mode,
      translations: AppTranslations(),
      locale: AppTranslations.locale,
      fallbackLocale: AppTranslations.fallbackLocale,
      initialBinding: initialBinding,
      // The guards send signed-out and not-yet-onboarded users onwards.
      initialRoute: Routes.launch,
      getPages: AppPages.buildPages(),
      unknownRoute: AppPages.notFound(),
      // Lets NavigationService.backTo see which pages are open, and tells a
      // page when another covers it.
      navigatorObservers: <NavigatorObserver>[
        RouteStack.app,
        RouteVisibility.pages,
      ],
      // Above the Navigator: the lock covers every route and the offline
      // banner, and the privacy cover hides even the lock screen in the iOS
      // app switcher.
      builder: (context, child) => PrivacyCover(
        child: AppLockView(
          child: OfflineBannerView(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}
