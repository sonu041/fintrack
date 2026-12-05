import 'package:fintrack/core/utils/date_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseLocalDate', () {
    test('parses valid YYYY-MM-DD calendar strings including leap day', () {
      expect(parseLocalDate('2026-12-02'), DateTime(2026, 12, 2));
      expect(parseLocalDate('2024-02-29'), DateTime(2024, 2, 29));
      expect(formatLocalDate(parseLocalDate('2026-01-05')), '2026-01-05');
    });

    test('rejects malformed strings and non-existent calendar dates', () {
      expect(() => parseLocalDate('2026-2-5'), throwsFormatException);
      expect(() => parseLocalDate('02-12-2026'), throwsFormatException);
      expect(() => parseLocalDate('2026-13-01'), throwsFormatException);
      expect(() => parseLocalDate('2026-02-30'), throwsFormatException);
      expect(() => parseLocalDate('2025-02-29'), throwsFormatException);
      expect(() => parseLocalDate(''), throwsFormatException);
    });
  });

  group('daysBetweenCalendarDates', () {
    test('calculates exact calendar day deltas across month, year, and DST boundaries', () {
      expect(daysBetweenCalendarDates('2026-12-02', '2026-12-02'), 0);
      expect(daysBetweenCalendarDates('2026-11-28', '2026-12-02'), 4);
      expect(daysBetweenCalendarDates('2026-11-10', '2026-12-02'), 22);
      // Crosses US spring-forward and fall-back DST dates cleanly via UTC midnight.
      expect(daysBetweenCalendarDates('2026-03-07', '2026-03-09'), 2);
      expect(daysBetweenCalendarDates('2026-10-31', '2026-11-02'), 2);
      // Crosses leap year February.
      expect(daysBetweenCalendarDates('2024-02-28', '2024-03-01'), 2);
      // Negative delta when fromDate is after toDate.
      expect(daysBetweenCalendarDates('2026-12-05', '2026-12-02'), -3);
    });
  });

  group('formatDisplayDate', () {
    test('formats YYYY-MM-DD as d MMM y', () {
      expect(formatDisplayDate('2026-12-02'), '2 Dec 2026');
      expect(formatDisplayDate('2026-01-05'), '5 Jan 2026');
      expect(formatDisplayDate('2026-11-18'), '18 Nov 2026');
    });
  });

  group('formatShortDate', () {
    test('formats YYYY-MM-DD as d MMM', () {
      expect(formatShortDate('2026-11-14'), '14 Nov');
      expect(formatShortDate('2026-12-02'), '2 Dec');
      expect(formatShortDate('2026-01-05'), '5 Jan');
    });
  });

  group('formatStalenessBadge', () {
    test('returns expected copy for null, same-day, and older entries', () {
      expect(formatStalenessBadge(null, '2026-12-02'), 'No entries yet');
      expect(
        formatStalenessBadge('2026-12-02', '2026-12-02'),
        'Updated today',
      );
      expect(
        formatStalenessBadge('2026-11-28', '2026-12-02'),
        'Updated 4d ago',
      );
      expect(
        formatStalenessBadge('2026-11-10', '2026-12-02'),
        'Updated 22d ago',
      );
      expect(
        formatStalenessBadge('2026-12-05', '2026-12-02'),
        'Updated 5 Dec 2026',
      );
    });
  });

  group('subtractCalendarMonths', () {
    test('subtracts months with end-of-month clamping instead of rollover', () {
      expect(subtractCalendarMonths('2026-03-31', 1), '2026-02-28');
      expect(subtractCalendarMonths('2024-03-31', 1), '2024-02-29');
      expect(subtractCalendarMonths('2026-01-31', 1), '2025-12-31');
      expect(subtractCalendarMonths('2026-12-02', 3), '2026-09-02');
      expect(subtractCalendarMonths('2026-12-02', 6), '2026-06-02');
      expect(subtractCalendarMonths('2026-12-02', 12), '2025-12-02');
      expect(subtractCalendarMonths('2024-02-29', 12), '2023-02-28');
      expect(subtractCalendarMonths('2026-12-02', 0), '2026-12-02');
      expect(
        () => subtractCalendarMonths('2026-12-02', -1),
        throwsArgumentError,
      );
    });
  });

  group('formatTimeOfDayFromEpoch', () {
    test('formats local time as zero-padded HH:mm', () {
      final sampleLocal = DateTime(2026, 12, 2, 9, 5);
      final epochMs = sampleLocal.toUtc().millisecondsSinceEpoch;
      expect(formatTimeOfDayFromEpoch(epochMs), '09:05');

      final eveningLocal = DateTime(2026, 12, 2, 18, 42);
      expect(
        formatTimeOfDayFromEpoch(eveningLocal.toUtc().millisecondsSinceEpoch),
        '18:42',
      );
    });
  });
}
