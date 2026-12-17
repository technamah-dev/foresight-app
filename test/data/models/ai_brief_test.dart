import 'package:flutter_test/flutter_test.dart';
import 'package:foresight/data/models/ai_brief.dart';

Map<String, Object?> _json() => <String, Object?>{
  'ticker': 'SAMPLE-CPI-27JAN',
  'summary': 'Why it moved.',
  'keyDates': <Object?>[
    <String, Object?>{'date': '2027-01-15', 'label': 'Release'},
  ],
  'sources': <Object?>[
    <String, Object?>{'title': 'Source', 'url': 'https://example.com/a?b=1'},
  ],
  'disclaimer': 'Not advice.',
  'generatedAt': '2026-12-12T08:00:00Z',
};

void main() {
  group('AiBrief', () {
    test('reads the summary, dates, sources and disclaimer', () {
      final brief = AiBrief.fromJson(_json());

      expect(brief.ticker, 'SAMPLE-CPI-27JAN');
      expect(brief.summary, 'Why it moved.');
      expect(brief.keyDates.single.date, DateTime.utc(2027, 1, 15));
      expect(brief.keyDates.single.label, 'Release');
      expect(brief.sources.single.title, 'Source');
      expect(brief.sources.single.host, 'example.com');
      expect(brief.disclaimer, 'Not advice.');
      expect(brief.generatedAt, DateTime.utc(2026, 12, 12, 8));
    });

    test('empty dates and sources are fine', () {
      final brief = AiBrief.fromJson(
        _json()
          ..['keyDates'] = <Object?>[]
          ..['sources'] = <Object?>[],
      );

      expect(brief.keyDates, isEmpty);
      expect(brief.sources, isEmpty);
    });

    test('never without its disclaimer or summary', () {
      for (final change in <void Function(Map<String, Object?>)>[
        (json) => json.remove('disclaimer'),
        (json) => json['disclaimer'] = '  ',
        (json) => json['disclaimer'] = 1,
        (json) => json.remove('summary'),
        (json) => json['summary'] = '',
        (json) => json['ticker'] = 'not a ticker',
        (json) => json['keyDates'] = 'soon',
        (json) => json['sources'] = null,
        (json) => json.remove('generatedAt'),
      ]) {
        final json = _json();
        change(json);
        expect(() => AiBrief.fromJson(json), throwsFormatException);
      }
    });
  });

  group('KeyDate', () {
    test('is a real calendar day', () {
      for (final bad in <Object?>[
        '2027-1-15',
        '2027-02-30',
        '2027-13-01',
        '2027-00-10',
        '2027-01-00',
        '2027-01-15T00:00:00Z',
        'soon',
        20270115,
      ]) {
        expect(
          () => KeyDate.fromJson(<String, Object?>{'date': bad, 'label': 'x'}),
          throwsFormatException,
          reason: '$bad',
        );
      }
      expect(
        KeyDate.fromJson(<String, Object?>{
          'date': '2028-02-29',
          'label': 'Leap day',
        }).date,
        DateTime.utc(2028, 2, 29),
      );
    });

    test('needs a label', () {
      expect(
        () => KeyDate.fromJson(<String, Object?>{
          'date': '2027-01-15',
          'label': ' ',
        }),
        throwsFormatException,
      );
    });
  });

  group('BriefSource', () {
    test('only https links with a plain host', () {
      for (final bad in <String>[
        'http://example.com/a',
        'ftp://example.com/a',
        'javascript:alert(1)',
        'https://user:pass@example.com/a',
        'https://',
        '/relative/path',
        'https://[::1',
      ]) {
        expect(
          () => BriefSource.fromJson(<String, Object?>{
            'title': 'Source',
            'url': bad,
          }),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('needs a title', () {
      expect(
        () => BriefSource.fromJson(<String, Object?>{
          'title': '',
          'url': 'https://example.com',
        }),
        throwsFormatException,
      );
    });
  });
}
