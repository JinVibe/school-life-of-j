import 'package:intl/intl.dart';

/// 시각을 버린 로컬 날짜(00:00).
DateTime dateOnly(DateTime d) {
  final local = d.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// from → to 까지 달력상 며칠인지 (to 가 과거면 음수). 서머타임 영향 없음.
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// Postgres `date` 문자열('2026-12-03') → 로컬 날짜.
DateTime parseDbDate(String value) {
  final d = DateTime.parse(value);
  return DateTime(d.year, d.month, d.day);
}

/// 로컬 날짜 → Postgres `date` 문자열.
String toDbDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// "12.3 (수)"
String formatShortDate(DateTime d) => DateFormat('M.d (E)', 'ko_KR').format(d);

/// "14:05"
String formatTime(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "12월 3일 수요일"
String formatLongDate(DateTime d) =>
    DateFormat('M월 d일 EEEE', 'ko_KR').format(d);

/// 빠른 추가의 금요일 선택지. 주 시작은 월요일.
/// 토/일이면 이번 주 금요일은 지났으므로 다음 주 금요일.
({DateTime date, bool nextWeek}) upcomingFriday(DateTime today) {
  final t = dateOnly(today);
  final diff = DateTime.friday - t.weekday;
  if (diff >= 0) return (date: t.add(Duration(days: diff)), nextWeek: false);
  return (date: t.add(Duration(days: diff + 7)), nextWeek: true);
}
