import '../../../core/date_utils.dart';
import '../../deadlines/domain/deadline.dart';
import '../../home/domain/meeting_schedule.dart';
import '../../meetings/domain/meeting.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_logic.dart';

/// 캘린더 하루치 항목.
class DayEvents {
  DayEvents();

  final meetings = <MeetingOccurrence>[];
  final deadlines = <Deadline>[];

  /// 완료된 할 일도 포함 (목록에서 취소선으로 보여준다).
  final tasks = <Task>[];

  bool get hasOpenTasks => tasks.any((t) => !t.isDone);
  bool get hasOpenDeadlines => deadlines.any((d) => !d.done);
  bool get isEmpty => meetings.isEmpty && deadlines.isEmpty && tasks.isEmpty;
}

/// [fromDay] ~ [toDay] (날짜 포함) 의 날짜별 항목. 키는 로컬 날짜(00:00).
///
/// - 회의: 반복 회차 포함, 취소 제외, 시간순
/// - 외부 마감: 마감 시각의 로컬 날짜, 시각순
/// - 할 일: 마감일 기준 (마감 없는 건 제외), 미완료 먼저
Map<DateTime, DayEvents> eventsBetween({
  required DateTime fromDay,
  required DateTime toDay,
  required List<Task> tasks,
  required List<Meeting> meetings,
  required List<MeetingSeries> series,
  required List<Deadline> deadlines,
}) {
  final from = dateOnly(fromDay);
  final to = dateOnly(toDay);
  bool inRange(DateTime d) => !d.isBefore(from) && !d.isAfter(to);
  final result = <DateTime, DayEvents>{};
  DayEvents at(DateTime d) => result.putIfAbsent(d, DayEvents.new);

  for (final o in occurrencesBetween(
    fromDay: from,
    toDay: to,
    meetings: meetings,
    series: series,
  )) {
    at(dateOnly(o.startsAt)).meetings.add(o);
  }
  for (final d in [...deadlines]..sort((a, b) => a.dueAt.compareTo(b.dueAt))) {
    final day = dateOnly(d.dueAt.toLocal());
    if (inRange(day)) at(day).deadlines.add(d);
  }
  for (final t in tasks) {
    final due = t.dueDate;
    if (due == null) continue;
    final day = dateOnly(due);
    if (inRange(day)) at(day).tasks.add(t);
  }
  for (final e in result.values) {
    e.tasks.sort((a, b) {
      if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
      return a.isDone ? compareDoneTasks(a, b) : compareOpenTasks(a, b);
    });
  }
  return result;
}
