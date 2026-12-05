import 'package:intl/intl.dart';

final RegExp _localDatePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
final DateFormat _displayDateFormat = DateFormat('d MMM y');
final DateFormat _shortDateFormat = DateFormat('d MMM');

/// Formats a [DateTime] as a normalized local calendar string (`YYYY-MM-DD`, AD-4).
String formatLocalDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Returns today's local calendar date formatted as `YYYY-MM-DD`.
String todayLocalDate() => formatLocalDate(DateTime.now());

/// Parses a normalized local calendar date string (`YYYY-MM-DD`) into a local
/// calendar [DateTime] (midnight).
///
/// Throws a [FormatException] if [dateString] does not match `YYYY-MM-DD` or
/// represents a non-existent calendar date (e.g., `2026-02-30`).
DateTime parseLocalDate(String dateString) {
  final match = _localDatePattern.firstMatch(dateString);
  if (match == null) {
    throw FormatException(
      'Invalid local calendar date (expected YYYY-MM-DD): $dateString',
    );
  }

  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);

  if (month < 1 || month > 12 || day < 1 || day > 31) {
    throw FormatException('Invalid calendar date components: $dateString');
  }

  final utcCheck = DateTime.utc(year, month, day);
  if (utcCheck.year != year || utcCheck.month != month || utcCheck.day != day) {
    throw FormatException('Non-existent calendar date: $dateString');
  }

  return DateTime(year, month, day);
}

/// Computes whole calendar days from [fromDate] to [toDate] (`YYYY-MM-DD`)
/// using UTC midnights so DST transitions never introduce off-by-one skew (`AD-4`).
int daysBetweenCalendarDates(String fromDate, String toDate) {
  final from = parseLocalDate(fromDate);
  final to = parseLocalDate(toDate);
  final fromUtc = DateTime.utc(from.year, from.month, from.day);
  final toUtc = DateTime.utc(to.year, to.month, to.day);
  return toUtc.difference(fromUtc).inDays;
}

/// Formats a normalized `YYYY-MM-DD` date string for display (e.g. `2 Dec 2026`).
String formatDisplayDate(String dateString) {
  final parsed = parseLocalDate(dateString);
  return _displayDateFormat.format(
    DateTime.utc(parsed.year, parsed.month, parsed.day),
  );
}

/// Formats a normalized `YYYY-MM-DD` date string as compact day-month copy
/// (e.g. `14 Nov`).
String formatShortDate(String dateString) {
  final parsed = parseLocalDate(dateString);
  return _shortDateFormat.format(
    DateTime.utc(parsed.year, parsed.month, parsed.day),
  );
}

/// Returns the quiet staleness pill copy for a category as of [asOfDate].
///
/// - `null` [entryDate] -> `"No entries yet"`
/// - Same day (`delta == 0`) -> `"Updated today"`
/// - Past entry (`delta > 0`) -> `"Updated Xd ago"`
String formatStalenessBadge(String? entryDate, String asOfDate) {
  parseLocalDate(asOfDate);
  if (entryDate == null) {
    return 'No entries yet';
  }
  final delta = daysBetweenCalendarDates(entryDate, asOfDate);
  if (delta == 0) {
    return 'Updated today';
  }
  if (delta > 0) {
    return 'Updated ${delta}d ago';
  }
  return 'Updated ${formatDisplayDate(entryDate)}';
}

/// Subtracts [months] calendar months from a `YYYY-MM-DD` date string,
/// clamping the day to the last day of the target month (e.g. `2026-03-31`
/// minus 1 month -> `2026-02-28`) instead of rolling into the next month.
String subtractCalendarMonths(String dateString, int months) {
  if (months < 0) {
    throw ArgumentError.value(months, 'months', 'Months must be non-negative.');
  }
  final parsed = parseLocalDate(dateString);
  if (months == 0) {
    return formatLocalDate(parsed);
  }

  final totalMonths = parsed.year * 12 + (parsed.month - 1) - months;
  final targetYear = (totalMonths / 12).floor();
  final targetMonth = totalMonths - targetYear * 12 + 1;
  final daysInTargetMonth = DateTime.utc(targetYear, targetMonth + 1, 0).day;
  final clampedDay = parsed.day.clamp(1, daysInTargetMonth);

  return formatLocalDate(DateTime(targetYear, targetMonth, clampedDay));
}

/// Formats UTC epoch milliseconds as local 24-hour `HH:mm` time for same-day
/// audit log rows.
String formatTimeOfDayFromEpoch(int epochMs) {
  final local =
      DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true).toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}
