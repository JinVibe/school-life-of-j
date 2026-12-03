import '../../../core/date_utils.dart';
import '../../meetings/domain/meeting.dart';

/// 화면에 보이는 회의 한 회차.
/// 실제 meetings 행이 있으면 [meeting] 이 채워지고, 아직 열어 보지 않은
/// 반복 회차는 [meeting] 이 null 이다(열 때 materialize).
class MeetingOccurrence {
  const MeetingOccurrence({
    required this.title,
    required this.startsAt,
    required this.durationMin,
    this.location,
    this.projectId,
    this.series,
    this.meeting,
  });

  factory MeetingOccurrence.fromMeeting(Meeting m, {MeetingSeries? series}) =>
      MeetingOccurrence(
        title: m.title,
        startsAt: m.startsAt,
        durationMin: m.durationMin,
        location: m.location,
        projectId: m.projectId,
        series: series,
        meeting: m,
      );

  factory MeetingOccurrence.virtual(MeetingSeries s, DateTime startsAt) =>
      MeetingOccurrence(
        title: s.title,
        startsAt: startsAt,
        durationMin: s.durationMin,
        location: s.location,
        projectId: s.projectId,
        series: s,
      );

  final String title;

  /// 로컬 시각.
  final DateTime startsAt;
  final int durationMin;
  final String? location;
  final String? projectId;
  final MeetingSeries? series;
  final Meeting? meeting;

  DateTime get endsAt => startsAt.add(Duration(minutes: durationMin));
  bool get cancelled => meeting?.cancelled ?? false;

  /// 위젯 key 용 고유값.
  String get key =>
      meeting?.id ??
      'series:${series!.id}@${startsAt.toUtc().millisecondsSinceEpoch}';
}

/// 달력상 n일 뒤 (서머타임 영향 없음).
DateTime _addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// 반복 규칙의 회차 시작 시각(로컬)을 [fromDay] 날짜부터 차례로.
///
/// `starts_on` 이후 첫 `weekday` 부터 `interval_weeks` 주 간격,
/// `ends_on` 날짜까지 포함. 비활성 규칙은 회차가 없다.
Iterable<DateTime> seriesStartsFrom(MeetingSeries s, DateTime fromDay) sync* {
  if (!s.active) return;
  final startDay = dateOnly(s.startsOn);
  final first = _addDays(startDay, (s.weekday - startDay.weekday) % 7);
  final step = 7 * s.intervalWeeks;
  final from = dateOnly(fromDay);
  final endDay = s.endsOn == null ? null : dateOnly(s.endsOn!);

  final gap = daysBetween(first, from);
  var k = gap <= 0 ? 0 : (gap + step - 1) ~/ step;
  while (true) {
    final day = _addDays(first, k * step);
    if (endDay != null && day.isAfter(endDay)) return;
    yield DateTime(
      day.year,
      day.month,
      day.day,
      s.startMinutes ~/ 60,
      s.startMinutes % 60,
    );
    k++;
  }
}

/// [fromDay] ~ [toDay] (날짜 포함) 의 반복 회차 시작 시각.
List<DateTime> seriesStartsBetween(
  MeetingSeries s,
  DateTime fromDay,
  DateTime toDay,
) {
  final end = dateOnly(toDay);
  return seriesStartsFrom(
    s,
    fromDay,
  ).takeWhile((t) => !dateOnly(t).isAfter(end)).toList();
}

String _slot(String seriesId, DateTime startsAt) =>
    '$seriesId@${startsAt.toUtc().millisecondsSinceEpoch}';

/// 반복 회차 자리 → 이미 있는 meetings 행.
Map<String, Meeting> _materialized(List<Meeting> meetings) => {
  for (final m in meetings)
    if (m.seriesId != null) _slot(m.seriesId!, m.startsAt): m,
};

/// 그 날짜가 속한 주의 월요일.
DateTime _weekStart(DateTime t) {
  final d = dateOnly(t);
  return _addDays(d, 1 - d.weekday);
}

String _week(String seriesId, DateTime t) =>
    '$seriesId@${toDbDate(_weekStart(t))}';

/// 반복 회의는 한 주에 최대 한 번이다. 어떤 주에 이미 그 규칙의 meetings 행이
/// 있으면(반복 설정의 요일·시각을 바꾸기 전에 열어 둔 회차 등) 그 주의 계산된
/// 회차는 만들지 않고 행을 쓴다. 같은 날 10시·16시가 둘 다 뜨는 것을 막는다.
Map<String, Meeting> _materializedWeeks(List<Meeting> meetings) {
  final result = <String, Meeting>{};
  for (final m in meetings) {
    if (m.seriesId != null) {
      result.putIfAbsent(_week(m.seriesId!, m.startsAt), () => m);
    }
  }
  return result;
}

int _byTime(MeetingOccurrence a, MeetingOccurrence b) {
  final c = a.startsAt.compareTo(b.startsAt);
  return c != 0 ? c : a.title.compareTo(b.title);
}

MeetingOccurrence _withSeries(
  Meeting m,
  Map<String, MeetingSeries> seriesById,
) => MeetingOccurrence.fromMeeting(
  m,
  series: m.seriesId == null ? null : seriesById[m.seriesId],
);

/// [fromDay] ~ [toDay] (날짜 포함) 의 회의를 시간순으로.
///
/// - 실제 meetings 행은 그대로 쓰고, 같은 반복 회차 자리는 행이 우선
/// - 취소된 회차는 [includeCancelled] 가 아니면 뺀다
List<MeetingOccurrence> occurrencesBetween({
  required DateTime fromDay,
  required DateTime toDay,
  required List<Meeting> meetings,
  required List<MeetingSeries> series,
  bool includeCancelled = false,
}) {
  final from = dateOnly(fromDay);
  final to = dateOnly(toDay);
  bool inRange(DateTime t) {
    final d = dateOnly(t);
    return !d.isBefore(from) && !d.isAfter(to);
  }

  final seriesById = {for (final s in series) s.id: s};
  final taken = _materialized(meetings);
  final takenWeeks = _materializedWeeks(meetings);
  final result = <MeetingOccurrence>[
    for (final m in meetings)
      if (inRange(m.startsAt)) _withSeries(m, seriesById),
  ];
  for (final s in series) {
    for (final t in seriesStartsBetween(s, from, to)) {
      if (!taken.containsKey(_slot(s.id, t)) &&
          !takenWeeks.containsKey(_week(s.id, t))) {
        result.add(MeetingOccurrence.virtual(s, t));
      }
    }
  }
  return result.where((o) => includeCancelled || !o.cancelled).toList()
    ..sort(_byTime);
}

/// 반복 규칙 하나에서 아직 끝나지 않은 다음 회차 (취소된 회차는 건너뜀).
MeetingOccurrence? nextOccurrenceOf(
  MeetingSeries s, {
  required DateTime now,
  required List<Meeting> meetings,
}) {
  final taken = _materialized(meetings);
  final takenWeeks = _materializedWeeks(meetings);
  // 끝나지 않는 규칙이 전부 취소돼 있어도 멈추도록 상한을 둔다.
  for (final t in seriesStartsFrom(s, now).take(520)) {
    final m = taken[_slot(s.id, t)] ?? takenWeeks[_week(s.id, t)];
    final occ = m == null
        ? MeetingOccurrence.virtual(s, t)
        : MeetingOccurrence.fromMeeting(m, series: s);
    if (occ.cancelled || !occ.endsAt.isAfter(now)) continue;
    return occ;
  }
  return null;
}

/// 다가오는 회의: 반복 규칙마다 다음 회차 1개 + 아직 끝나지 않은 실제 회의 행.
/// 취소된 회의는 뺀다. 시간순.
List<MeetingOccurrence> upcomingMeetings({
  required DateTime now,
  required List<Meeting> meetings,
  required List<MeetingSeries> series,
}) {
  final seriesById = {for (final s in series) s.id: s};
  final byKey = <String, MeetingOccurrence>{};
  for (final m in meetings) {
    if (m.cancelled || !m.endsAt.isAfter(now)) continue;
    final occ = _withSeries(m, seriesById);
    byKey[occ.key] = occ;
  }
  for (final s in series) {
    final next = nextOccurrenceOf(s, now: now, meetings: meetings);
    if (next != null) byKey[next.key] = next;
  }
  return byKey.values.toList()..sort(_byTime);
}

/// 지난 회의 기록: 끝난 실제 회의 행(취소 제외), 최신순.
List<Meeting> pastMeetings({
  required DateTime now,
  required List<Meeting> meetings,
}) =>
    meetings.where((m) => !m.cancelled && !m.endsAt.isAfter(now)).toList()
      ..sort((a, b) => b.startsAt.compareTo(a.startsAt));

/// 반복 설정을 바꿨을 때 옮겨야 할 회차들.
///
/// 오늘 이후에 미리 열어 둔(meetings 행이 있는) 회차를 같은 주 안의 새 요일·시각,
/// 새 회의 길이로 옮긴다. 지난 회차는 기록이라 그대로 둔다.
/// 새 규칙에서 그 주에 회차가 없으면(간격·종료일 변경 등) 옮기지 않는다.
List<Meeting> rescheduleForRule({
  required MeetingSeries series,
  required List<Meeting> meetings,
  required DateTime now,
}) {
  final today = dateOnly(now);
  final plans = <(Meeting, DateTime)>[];
  for (final m in meetings) {
    if (m.seriesId != series.id || m.cancelled) continue;
    if (dateOnly(m.startsAt).isBefore(today)) continue;
    final monday = _weekStart(m.startsAt);
    final slots = seriesStartsBetween(series, monday, _addDays(monday, 6));
    if (slots.isNotEmpty) plans.add((m, slots.first));
  }
  // 이미 새 자리에 있는 행이 그 자리를 먼저 차지한다 (같은 자리로 두 행이 가지 않게).
  final targets = {
    for (final (m, next) in plans)
      if (m.startsAt == next) next,
  };
  final moved = <Meeting>[];
  for (final (m, next) in plans) {
    if (m.startsAt == next) {
      if (m.durationMin != series.durationMin) {
        moved.add(m.copyWith(durationMin: series.durationMin));
      }
      continue;
    }
    if (!targets.add(next)) continue;
    moved.add(m.copyWith(startsAt: next, durationMin: series.durationMin));
  }
  return moved;
}
