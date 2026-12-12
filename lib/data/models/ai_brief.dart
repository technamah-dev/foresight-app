/// The AI brief for one market (Sprint 5 spec §3), written by the server for
/// Pro users. Everything is plain text: the app never renders markup, and it
/// shows links without opening them. A brief always carries the server's
/// "not advice" disclaimer, or it is rejected.
library;

import 'package:foresight/core/utils/validators.dart';
import 'package:foresight/data/models/json_reader.dart';

/// Required text that is not blank.
String _text(JsonReader reader, String key) {
  final value = reader.required<String>(key);
  if (value.trim().isEmpty) throw FormatException('$key is blank');
  return value;
}

final RegExp _calendarDate = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// A key date in the brief, such as a data release.
final class KeyDate {
  const KeyDate({required this.date, required this.label});

  factory KeyDate.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'keyDate');
    return KeyDate(
      date: _day(reader.required<String>('date')),
      label: _text(reader, 'label'),
    );
  }

  /// `YYYY-MM-DD`, a real day of the calendar.
  static DateTime _day(String raw) {
    final match = _calendarDate.firstMatch(raw);
    if (match != null) {
      final month = int.parse(match[2]!);
      final day = int.parse(match[3]!);
      final date = DateTime.utc(int.parse(match[1]!), month, day);
      if (date.month == month && date.day == day) return date;
    }
    throw const FormatException('date is not a calendar date');
  }

  /// A calendar day, held as midnight UTC so no time zone moves it.
  final DateTime date;
  final String label;
}

/// A source the brief cites. Shown by title and site, never opened.
final class BriefSource {
  const BriefSource({required this.title, required this.url});

  factory BriefSource.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'source');
    final url = Uri.tryParse(reader.required<String>('url'));
    if (url == null || !isSafe(url)) {
      throw const FormatException('url is not an https link');
    }
    return BriefSource(title: _text(reader, 'title'), url: url);
  }

  /// https with a host, and no user name or password to disguise the host.
  static bool isSafe(Uri url) =>
      url.isScheme('https') && url.host.isNotEmpty && url.userInfo.isEmpty;

  final String title;
  final Uri url;

  /// The site, as the brief shows it.
  String get host => url.host;
}

/// `GET /ai-brief/{ticker}`.
final class AiBrief {
  const AiBrief({
    required this.ticker,
    required this.summary,
    required this.keyDates,
    required this.sources,
    required this.disclaimer,
    required this.generatedAt,
  });

  factory AiBrief.fromJson(Object? json) {
    final reader = JsonReader.of(json, 'brief');
    final ticker = reader.required<String>('ticker');
    if (!Validators.isMarketTicker(ticker)) {
      throw const FormatException('ticker is not a market ticker');
    }
    return AiBrief(
      ticker: ticker,
      summary: _text(reader, 'summary'),
      keyDates: reader.list('keyDates', KeyDate.fromJson),
      sources: reader.list('sources', BriefSource.fromJson),
      disclaimer: _text(reader, 'disclaimer'),
      generatedAt: reader.requiredTimestamp('generatedAt'),
    );
  }

  final String ticker;

  /// Why the odds moved.
  final String summary;
  final List<KeyDate> keyDates;
  final List<BriefSource> sources;

  /// The server's versioned legal copy: the brief is not advice.
  final String disclaimer;

  /// UTC.
  final DateTime generatedAt;
}
