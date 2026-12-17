import 'package:flutter/widgets.dart';

/// Tells a page when another page is pushed over it and when it shows again
/// (Sprint 19 spec U0). Only pages count: a dialog or bottom sheet leaves the
/// page below visible. `ForesightApp` registers [pages] with its navigator.
abstract final class RouteVisibility {
  static final RouteObserver<PageRoute<dynamic>> pages =
      RouteObserver<PageRoute<dynamic>>();
}
