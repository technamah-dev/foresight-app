import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/app/routes/app_routes.dart';
import 'package:foresight/app/widgets/app_navigation_bar.dart';

void main() {
  test("a market's detail route carries its ticker", () {
    expect(
      Routes.marketDetailOf('SAMPLE-IDX-27JAN13'),
      '/markets/SAMPLE-IDX-27JAN13',
    );
    expect(Routes.marketDetailOf('A.B_C-1'), '/markets/A.B_C-1');
  });

  test('the trade sheet and the AI brief carry the ticker too', () {
    expect(Routes.tradeSheetOf('A.B_C-1'), '/markets/A.B_C-1/trade');
    expect(Routes.aiBriefOf('A.B_C-1'), '/markets/A.B_C-1/brief');
    expect(Routes.marketAlertsOf('A.B_C-1'), '/markets/A.B_C-1/alerts');
    expect(Routes.tradeSheetOf('a/b'), '/markets/a%2Fb/trade');
  });

  test('a ticker that is not one cannot change the path', () {
    expect(Routes.marketDetailOf('../profile'), '/markets/..%2Fprofile');
    expect(Routes.marketDetailOf('A?b=1'), '/markets/A%3Fb%3D1');
  });

  test('each tab opens its own screen', () {
    expect(
      <String>[for (final tab in AppTab.values) tab.route],
      <String>[Routes.home, Routes.markets, Routes.portfolio, Routes.profile],
    );
  });
}
