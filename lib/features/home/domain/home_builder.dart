import '../../../core/date_utils.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_logic.dart';

/// 이번 주 섹션에 포함하는 최대 일수 (내일 ~ 7일 뒤).
const thisWeekDays = 7;

class OverdueTask {
  const OverdueTask(this.task, this.daysOverdue);

  final Task task;
  final int daysOverdue;
}

class DayGroup {
  const DayGroup(this.date, this.tasks);

  final DateTime date;
  final List<Task> tasks;
}

class HomeData {
  const HomeData({
    required this.today,
    required this.overdue,
    required this.todayTasks,
    required this.thisWeek,
  });

  /// 기준이 된 로컬 날짜.
  final DateTime today;
  final List<OverdueTask> overdue;
  final List<Task> todayTasks;
  final List<DayGroup> thisWeek;

  bool get isEmpty => overdue.isEmpty && todayTasks.isEmpty && thisWeek.isEmpty;
}

/// 홈 화면 집계. 순수 함수이며 "지금"은 인자로 받는다.
///
/// - 지난 일: 마감 < 오늘, 미완료
/// - 오늘: 마감 == 오늘, 미완료
/// - 이번 주: 내일 ~ 7일 뒤 마감, 미완료, 날짜별 묶음
/// - 마감 없는 할 일, 완료된 할 일은 제외
///
/// 회의/외부 마감/졸업요건 인자는 Phase 3·4 에서 추가한다.
HomeData buildHome({required DateTime now, required List<Task> tasks}) {
  final today = dateOnly(now);
  final overdue = <OverdueTask>[];
  final todayTasks = <Task>[];
  final week = <DateTime, List<Task>>{};

  for (final t in tasks) {
    final due = t.dueDate;
    if (t.isDone || due == null) continue;
    final diff = daysBetween(today, due);
    if (diff < 0) {
      overdue.add(OverdueTask(t, -diff));
    } else if (diff == 0) {
      todayTasks.add(t);
    } else if (diff <= thisWeekDays) {
      week.putIfAbsent(dateOnly(due), () => []).add(t);
    }
  }

  overdue.sort((a, b) => compareOpenTasks(a.task, b.task));
  todayTasks.sort(compareOpenTasks);
  final days = week.keys.toList()..sort();

  return HomeData(
    today: today,
    overdue: overdue,
    todayTasks: todayTasks,
    thisWeek: [
      for (final d in days) DayGroup(d, week[d]!..sort(compareOpenTasks)),
    ],
  );
}
