import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/core/services/navigation_service.dart';
import 'package:foresight/modules/not_found/not_found_view_model.dart';
import 'package:mocktail/mocktail.dart';

class _MockNavigationService extends Mock implements NavigationService;

void main() {
  late _MockNavigationService navigation;
  late NotFoundViewModel viewModel;

  setUp(() {
    navigation = _MockNavigationService();
    when(
      () => navigation.offAllNamed(any(), arguments: any(named: 'arguments')),
    ).thenAnswer((_) async => null);
    viewModel = NotFoundViewModel(navigation: navigation);
  });

  test('does not navigate on its own', () {
    viewModel.onInit();

    verifyZeroInteractions(navigation);
  });

  test('goHome replaces the whole stack with Home', () {
    viewModel.goHome();

    verify(() => navigation.offAllNamed(Routes.home)).called(1);
    verifyNoMoreInteractions(navigation);
  });

  test('goHome navigates once per call', () {
    viewModel
      ..goHome()
      ..goHome();

    verify(() => navigation.offAllNamed(Routes.home)).called(2);
    verifyNever(() => navigation.toNamed(any()));
    verifyNever(() => navigation.back());
  });
}
