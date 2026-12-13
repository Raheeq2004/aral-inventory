import 'package:intl/intl.dart';

// =====================================================================
// Fix 3.8: every date / time format of the app in ONE place.
//
// Each DateFormat is made ONCE here (making one is slow-ish), not again
// inside every build(). To change how dates look everywhere, edit here.
// The examples use 9 December 2026, 20:51.
// =====================================================================

final DateFormat _dayMonth = DateFormat('d MMM');
final DateFormat _date = DateFormat('d MMM yyyy');
final DateFormat _dateTime = DateFormat('d MMM y, HH:mm');
final DateFormat _time = DateFormat('HH:mm');
final DateFormat _clock12 = DateFormat('h:mm a');
final DateFormat _fileDate = DateFormat('dd-MM-yyyy');
final DateFormat _isoDate = DateFormat('yyyy-MM-dd');
final DateFormat _month = DateFormat('MMM');
final DateFormat _weekday = DateFormat('EEE');

/// "9 Dec"
String fmtDayMonth(DateTime d) => _dayMonth.format(d);

/// "9 Dec 2026"
String fmtDate(DateTime d) => _date.format(d);

/// "9 Dec" this year, "9 Dec 2025" another year.
String fmtDayMaybeYear(DateTime d) =>
    d.year == DateTime.now().year ? _dayMonth.format(d) : _date.format(d);

/// "9 Dec 2026, 20:51"
String fmtDateTime(DateTime d) => _dateTime.format(d);

/// "20:51"
String fmtTime(DateTime d) => _time.format(d);

/// "8:51 PM"
String fmtClock12(DateTime d) => _clock12.format(d);

/// "09-12-2026" (file names)
String fmtFileDate(DateTime d) => _fileDate.format(d);

/// "2026-12-09" (Excel date column: sorts correctly as text)
String fmtIsoDate(DateTime d) => _isoDate.format(d);

/// 12 → "Dec"
String monthShort(int month) => _month.format(DateTime(2000, month));

/// DateTime.monday (1) → "Mon" … DateTime.sunday (7) → "Sun"
/// (1 Jan 2001 was a Monday.)
String weekdayShort(int weekday) => _weekday.format(DateTime(2001, 1, weekday));
