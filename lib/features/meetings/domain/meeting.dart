import '../../../core/date_utils.dart';

/// 요일 라벨. 1=월 ... 7=일 (DateTime.weekday 와 동일).
const weekdayLabels = ['월', '화', '수', '목', '금', '토', '일'];

String weekdayLabel(int weekday) => weekdayLabels[weekday - 1];

/// Postgres `time` 문자열('14:00:00') → 자정부터 분.
int parseDbTime(String value) {
  final parts = value.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

/// 자정부터 분 → Postgres `time` 문자열.
String toDbTime(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}:00';

/// "14:00"
String formatMinutes(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// "1시간 30분"
String formatDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m분';
  if (m == 0) return '$h시간';
  return '$h시간 $m분';
}

/// meeting_series 한 행: 반복 회의 규칙.
class MeetingSeries {
  const MeetingSeries({
    required this.id,
    required this.title,
    required this.weekday,
    required this.startMinutes,
    required this.startsOn,
    this.projectId,
    this.durationMin = 60,
    this.intervalWeeks = 1,
    this.endsOn,
    this.location,
    this.active = true,
  });

  final String id;
  final String? projectId;
  final String title;

  /// 1=월 ... 7=일
  final int weekday;

  /// 시작 시각(로컬), 자정부터 분.
  final int startMinutes;
  final int durationMin;
  final int intervalWeeks;
  final DateTime startsOn;

  /// 이 날짜까지 포함.
  final DateTime? endsOn;
  final String? location;
  final bool active;

  /// "매주 화 14:00", "2주마다 화 14:00"
  String get ruleLabel {
    final every = intervalWeeks == 1 ? '매주' : '$intervalWeeks주마다';
    return '$every ${weekdayLabel(weekday)} ${formatMinutes(startMinutes)}';
  }

  factory MeetingSeries.fromJson(Map<String, dynamic> json) => MeetingSeries(
    id: json['id'] as String,
    projectId: json['project_id'] as String?,
    title: json['title'] as String,
    weekday: (json['weekday'] as num).toInt(),
    startMinutes: parseDbTime(json['start_time'] as String),
    durationMin: (json['duration_min'] as num?)?.toInt() ?? 60,
    intervalWeeks: (json['interval_weeks'] as num?)?.toInt() ?? 1,
    startsOn: parseDbDate(json['starts_on'] as String),
    endsOn: json['ends_on'] == null
        ? null
        : parseDbDate(json['ends_on'] as String),
    location: json['location'] as String?,
    active: json['active'] as bool? ?? true,
  );

  /// insert/update 용. id, user_id, 타임스탬프는 DB에 맡긴다.
  Map<String, dynamic> toJson() => {
    'project_id': projectId,
    'title': title,
    'weekday': weekday,
    'start_time': toDbTime(startMinutes),
    'duration_min': durationMin,
    'interval_weeks': intervalWeeks,
    'starts_on': toDbDate(startsOn),
    'ends_on': endsOn == null ? null : toDbDate(endsOn!),
    'location': location,
    'active': active,
  };
}

/// meetings 한 행: 단발성 회의, 또는 기록을 남긴(materialize 된) 반복 회차.
class Meeting {
  const Meeting({
    required this.id,
    required this.title,
    required this.startsAt,
    this.projectId,
    this.seriesId,
    this.durationMin = 60,
    this.location,
    this.notes,
    this.cancelled = false,
    this.createdAt,
  });

  final String id;
  final String? projectId;
  final String? seriesId;
  final String title;

  /// 로컬 시각.
  final DateTime startsAt;
  final int durationMin;
  final String? location;

  /// 회의록 (평문).
  final String? notes;
  final bool cancelled;
  final DateTime? createdAt;

  DateTime get endsAt => startsAt.add(Duration(minutes: durationMin));

  factory Meeting.fromJson(Map<String, dynamic> json) => Meeting(
    id: json['id'] as String,
    projectId: json['project_id'] as String?,
    seriesId: json['series_id'] as String?,
    title: json['title'] as String,
    startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
    durationMin: (json['duration_min'] as num?)?.toInt() ?? 60,
    location: json['location'] as String?,
    notes: json['notes'] as String?,
    cancelled: json['cancelled'] as bool? ?? false,
    createdAt: json['created_at'] == null
        ? null
        : DateTime.parse(json['created_at'] as String),
  );

  /// insert/update 용. id, user_id, 타임스탬프는 DB에 맡긴다.
  Map<String, dynamic> toJson() => {
    'project_id': projectId,
    'series_id': seriesId,
    'title': title,
    'starts_at': startsAt.toUtc().toIso8601String(),
    'duration_min': durationMin,
    'location': location,
    'notes': notes,
    'cancelled': cancelled,
  };

  Meeting copyWith({
    String? title,
    DateTime? startsAt,
    int? durationMin,
    String? Function()? location,
    String? Function()? notes,
    bool? cancelled,
  }) => Meeting(
    id: id,
    projectId: projectId,
    seriesId: seriesId,
    title: title ?? this.title,
    startsAt: startsAt ?? this.startsAt,
    durationMin: durationMin ?? this.durationMin,
    location: location == null ? this.location : location(),
    notes: notes == null ? this.notes : notes(),
    cancelled: cancelled ?? this.cancelled,
    createdAt: createdAt,
  );
}

/// 회의록 미리보기: 처음으로 내용이 있는 줄.
String? notesPreview(String? notes) {
  if (notes == null) return null;
  for (final line in notes.split('\n')) {
    final t = line.trim();
    if (t.isNotEmpty) return t;
  }
  return null;
}
