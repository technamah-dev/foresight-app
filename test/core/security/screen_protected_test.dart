import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/core/security/screen_protected.dart';

import '../../helpers/fake_screen_protection_service.dart';

Widget _protected(FakeScreenProtectionService service, {String text = 'x'}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: ScreenProtected(service: service, child: Text(text)),
    );

void main() {
  testWidgets('acquires on mount and releases on dispose', (tester) async {
    final service = FakeScreenProtectionService();

    await tester.pumpWidget(_protected(service, text: 'secret'));

    expect(find.text('secret'), findsOneWidget);
    expect(service.acquireCalls, 1);
    expect(service.isProtected, isTrue);

    await tester.pumpWidget(const SizedBox());

    expect(service.releaseCalls, 1);
    expect(service.isProtected, isFalse);
  });

  testWidgets('a rebuild with the same service acquires nothing more', (
    tester,
  ) async {
    final service = FakeScreenProtectionService();

    await tester.pumpWidget(_protected(service, text: 'one'));
    await tester.pumpWidget(_protected(service, text: 'two'));

    expect(find.text('two'), findsOneWidget);
    expect(service.acquireCalls, 1);
    expect(service.releaseCalls, 0);
  });

  testWidgets('a new service releases the old one and acquires the new one', (
    tester,
  ) async {
    final first = FakeScreenProtectionService();
    final second = FakeScreenProtectionService();

    await tester.pumpWidget(_protected(first));
    await tester.pumpWidget(_protected(second));

    expect(first.isProtected, isFalse);
    expect(second.isProtected, isTrue);

    await tester.pumpWidget(const SizedBox());

    expect(first.releaseCalls, 1);
    expect(second.releaseCalls, 1);
    expect(second.isProtected, isFalse);
  });
}
