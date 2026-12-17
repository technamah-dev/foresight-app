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
    when(() => navigation.backToRoot()).thenReturn(Routes.markets);
    viewModel = NotFoundViewModel(navigation: navigation);
  });

  test('does not navigate on its own', () {
    viewModel.onInit();

    verifyZeroInteractions(navigation);
  });

  test('goHome replaces the whole stack with Home', () {
    viewModel.goHome();

    verifyInOrder(<void Function()>[
      () => navigation.backToRoot(),
      () => navigation.offAllNamed(Routes.home),
    ]);
    verifyNoMoreInteractions(navigation);
  });

  test('goHome goes back to Home when Home is the bottom page', () {
    when(() => navigation.backToRoot()).thenReturn(Routes.home);

    viewModel.goHome();

    verify(() => navigation.backToRoot()).called(1);
    verifyNever(
      () => navigation.offAllNamed(any(), arguments: any(named: 'arguments')),
    );
  });

  test('goHome navigates once per call', () {
    viewModel
      ..goHome()
      ..goHome();

    verify(() => navigation.backToRoot()).called(2);
    verify(() => navigation.offAllNamed(Routes.home)).called(2);
    verifyNever(() => navigation.toNamed(any()));
    verifyNever(() => navigation.back());
  });
}
