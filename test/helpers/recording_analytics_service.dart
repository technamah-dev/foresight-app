import 'package:foresight/core/services/analytics_service.dart';

/// An [AnalyticsService] that keeps every event.
class RecordingAnalyticsService implements AnalyticsService {
  final List<AnalyticsEvent> events = <AnalyticsEvent>[];

  List<String> get names => <String>[for (final event in events) event.name];

  @override
  void track(AnalyticsEvent event) => events.add(event);
}
