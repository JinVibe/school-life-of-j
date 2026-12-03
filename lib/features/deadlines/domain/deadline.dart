import '../../../core/date_utils.dart';

/// 마감 시각을 입력할 때 고르는 표준시. 서머타임이 있는 곳은
/// PST/PDT 처럼 따로 두어 오프셋이 항상 고정되게 한다.
class DeadlineZone {
  const DeadlineZone(this.label, this.offsetMinutes);

  final String label;

  /// UTC 기준 분 단위 오프셋 (KST = +540, AoE = -720).
  final int offsetMinutes;
}

const deadlineZones = [
  DeadlineZone('KST', 9 * 60),
  DeadlineZone('AoE', -12 * 60),
  DeadlineZone('UTC', 0),
  DeadlineZone('PST', -8 * 60),
  DeadlineZone('PDT', -7 * 60),
  DeadlineZone('EST', -5 * 60),
  DeadlineZone('EDT', -4 * 60),
  DeadlineZone('CET', 1 * 60),
  DeadlineZone('CEST', 2 * 60),
];

/// 라벨로 표준시 찾기. 모르는 라벨이면 null.
DeadlineZone? zoneByLabel(String label) {
  for (final z in deadlineZones) {
    if (z.label == label) return z;
  }
  return null;
}

/// 그 표준시의 날짜 + 시각(자정부터 분) → 정확한 시각(UTC).
DateTime zonedToUtc(DateTime date, int minutes, DeadlineZone zone) =>
    DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).add(Duration(minutes: minutes - zone.offsetMinutes));

/// 정확한 시각 → 그 표준시의 날짜 + 시각(자정부터 분).
({DateTime date, int minutes}) utcToZoned(DateTime instant, DeadlineZone zone) {
  final t = instant.toUtc().add(Duration(minutes: zone.offsetMinutes));
  return (
    date: DateTime(t.year, t.month, t.day),
    minutes: t.hour * 60 + t.minute,
  );
}

/// deadlines 한 행: 학회 투고처럼 바꿀 수 없는 일정.
class Deadline {
  const Deadline({
    required this.id,
    required this.title,
    required this.dueAt,
    this.projectId,
    this.tzLabel = 'KST',
    this.url,
    this.done = false,
  });

  final String id;
  final String? projectId;
  final String title;

  /// 정확한 시각. 표시할 때는 toLocal().
  final DateTime dueAt;

  /// 원래 표기 (KST, AoE ...) 표시용.
  final String tzLabel;
  final String? url;
  final bool done;

  factory Deadline.fromJson(Map<String, dynamic> json) => Deadline(
    id: json['id'] as String,
    projectId: json['project_id'] as String?,
    title: json['title'] as String,
    dueAt: DateTime.parse(json['due_at'] as String).toUtc(),
    tzLabel: json['tz_label'] as String? ?? 'KST',
    url: json['url'] as String?,
    done: json['done'] as bool? ?? false,
  );

  /// insert/update 용. id, user_id, 타임스탬프는 DB에 맡긴다.
  Map<String, dynamic> toJson() => {
    'project_id': projectId,
    'title': title,
    'due_at': dueAt.toUtc().toIso8601String(),
    'tz_label': tzLabel,
    'url': url,
    'done': done,
  };
}

/// 오늘(로컬 날짜) 기준 D-day 일수. 마감 시각을 기기 로컬 날짜로 바꿔서 센다.
/// 양수면 남은 일수, 0이면 오늘, 음수면 지난 일수.
int dDays(DateTime now, DateTime dueAt) =>
    daysBetween(dateOnly(now), dateOnly(dueAt.toLocal()));

/// "D-12", "D-day", "D+3"
String dDayLabel(int days) {
  if (days == 0) return 'D-day';
  return days > 0 ? 'D-$days' : 'D+${-days}';
}

/// 미완료 마감 먼저(가까운 순), 완료된 건 뒤.
int compareDeadlines(Deadline a, Deadline b) {
  if (a.done != b.done) return a.done ? 1 : -1;
  return a.dueAt.compareTo(b.dueAt);
}
