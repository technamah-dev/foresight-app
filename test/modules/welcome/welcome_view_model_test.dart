import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/modules/welcome/welcome_view_model.dart';

import '../../helpers/fake_navigation_service.dart';
import '../../helpers/recording_analytics_service.dart';

void main() {
  late FakeNavigationService navigation;
  late RecordingAnalyticsService analytics;
  late WelcomeViewModel viewModel;

  setUp(() {
    navigation = FakeNavigationService();
    analytics = RecordingAnalyticsService();
    viewModel = WelcomeViewModel(navigation: navigation, analytics: analytics);
  });

  test('Get started opens Sign up and starts onboarding', () {
    viewModel.getStarted();

    expect(navigation.calls.single.method, 'toNamed');
    expect(navigation.calls.single.route, Routes.signUp);
    expect(analytics.names, <String>['onboarding_started']);
  });

  test('I already have an account opens Sign up too', () {
    viewModel.signIn();

    expect(navigation.calls.single.method, 'toNamed');
    expect(navigation.calls.single.route, Routes.signUp);
    expect(analytics.events, isEmpty);
  });
}
