import '../../../core/date_utils.dart';

enum TaskStatus {
  todo,
  doing,
  done;

  static TaskStatus fromName(String? name) => TaskStatus.values.firstWhere(
    (s) => s.name == name,
    orElse: () => TaskStatus.todo,
  );
}

/// tasks 테이블 한 행. dueDate 는 로컬 날짜(시각 없음).
class Task {
  const Task({
    required this.id,
    required this.title,
    this.projectId,
    this.meetingId,
    this.detail,
    this.dueDate,
    this.dueTime,
    this.status = TaskStatus.todo,
    this.priority = 0,
    this.completedAt,
    this.sortOrder = 0,
    this.createdAt,
  });

  final String id;
  final String title;
  final String? projectId;
  final String? meetingId;
  final String? detail;
  final DateTime? dueDate;

  /// Postgres `time` 문자열 그대로 ('14:00:00'). 정렬용.
  final String? dueTime;
  final TaskStatus status;
  final int priority;
  final DateTime? completedAt;
  final int sortOrder;
  final DateTime? createdAt;

  bool get isDone => status == TaskStatus.done;

  factory Task.fromJson(Map<String, dynamic> json) => Task(
    id: json['id'] as String,
    title: json['title'] as String,
    projectId: json['project_id'] as String?,
    meetingId: json['meeting_id'] as String?,
    detail: json['detail'] as String?,
    dueDate: json['due_date'] == null
        ? null
        : parseDbDate(json['due_date'] as String),
    dueTime: json['due_time'] as String?,
    status: TaskStatus.fromName(json['status'] as String?),
    priority: (json['priority'] as num?)?.toInt() ?? 0,
    completedAt: json['completed_at'] == null
        ? null
        : DateTime.parse(json['completed_at'] as String),
    sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    createdAt: json['created_at'] == null
        ? null
        : DateTime.parse(json['created_at'] as String),
  );

  /// insert/update 용. id, user_id, 타임스탬프는 DB에 맡긴다.
  Map<String, dynamic> toJson() => {
    'title': title,
    'project_id': projectId,
    'meeting_id': meetingId,
    'detail': detail,
    'due_date': dueDate == null ? null : toDbDate(dueDate!),
    'due_time': dueTime,
    'status': status.name,
    'priority': priority,
    'completed_at': completedAt?.toUtc().toIso8601String(),
    'sort_order': sortOrder,
  };

  /// 완료/미완료 전환. completed_at 도 같이 맞춘다.
  Task withDone(bool done, {required DateTime now}) => Task(
    id: id,
    title: title,
    projectId: projectId,
    meetingId: meetingId,
    detail: detail,
    dueDate: dueDate,
    dueTime: dueTime,
    status: done ? TaskStatus.done : TaskStatus.todo,
    priority: priority,
    completedAt: done ? now.toUtc() : null,
    sortOrder: sortOrder,
    createdAt: createdAt,
  );

  /// 마감일만 바꾼 사본 (일괄 이월용).
  Task withDueDate(DateTime? due) => Task(
    id: id,
    title: title,
    projectId: projectId,
    meetingId: meetingId,
    detail: detail,
    dueDate: due,
    dueTime: dueTime,
    status: status,
    priority: priority,
    completedAt: completedAt,
    sortOrder: sortOrder,
    createdAt: createdAt,
  );

  /// 서버 반영 여부 판단용: 사용자가 바꿀 수 있는 필드가 같은지.
  bool sameContent(Task other) =>
      title == other.title &&
      projectId == other.projectId &&
      meetingId == other.meetingId &&
      detail == other.detail &&
      dueDate == other.dueDate &&
      dueTime == other.dueTime &&
      status == other.status &&
      priority == other.priority;
}
