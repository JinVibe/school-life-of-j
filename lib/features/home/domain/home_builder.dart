import '../../../core/date_utils.dart';
import '../../deadlines/domain/deadline.dart';
import '../../meetings/domain/meeting.dart';
import '../../requirements/domain/requirement.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_logic.dart';
import 'meeting_schedule.dart';

/// 이번 주 섹션에 포함하는 최대 일수 (내일 ~ 7일 뒤).
const thisWeekDays = 7;

/// 다가오는 마감 섹션에 보여줄 개수.
const upcomingDeadlineCount = 2;

class DeadlineDday {
  const DeadlineDday(this.deadline, this.days);

  final Deadline deadline;

  /// D-day 일수 (0 = 오늘).
  final int days;
}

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
    required this.todayMeetings,
    required this.todayTasks,
    required this.thisWeek,
    required this.upcomingDeadlines,
    required this.requirements,
  });

  /// 기준이 된 로컬 날짜.
  final DateTime today;
  final List<OverdueTask> overdue;

  /// 오늘 회의(취소 제외), 시간순. 이미 끝난 회의도 포함한다.
  final List<MeetingOccurrence> todayMeetings;
  final List<Task> todayTasks;
  final List<DayGroup> thisWeek;

  /// 아직 지나지 않은 미완료 외부 마감 중 가장 가까운 것들.
  final List<DeadlineDday> upcomingDeadlines;

  /// 졸업요건 진행 상황 (정렬 순서대로). 비어 있으면 섹션을 숨긴다.
  final List<RequirementProgress> requirements;

  /// "학점 18/24 · 논문 0/1 · 자격시험 미완료"
  String get requirementSummary =>
      requirements.map((r) => r.summary).join(' · ');

  bool get isEmpty =>
      overdue.isEmpty &&
      todayMeetings.isEmpty &&
      todayTasks.isEmpty &&
      thisWeek.isEmpty &&
      upcomingDeadlines.isEmpty &&
      requirements.isEmpty;
}

/// 홈 화면 집계. 순수 함수이며 "지금"은 인자로 받는다.
///
/// - 지난 일: 마감 < 오늘, 미완료
/// - 오늘: 오늘 회의(반복 회차 포함, 취소 제외, 시간순) + 마감 == 오늘인 미완료 할 일
/// - 이번 주: 내일 ~ 7일 뒤 마감, 미완료, 날짜별 묶음
/// - 마감 없는 할 일, 완료된 할 일은 제외
///
/// - 다가오는 마감: 미완료이고 아직 지나지 않은 외부 마감 중 가까운 2개, D-day 는
///   마감 시각을 기기 로컬 날짜로 바꿔서 센다 (AoE 23:59 → 다음 날 KST 20:59)
/// - 졸업요건: count 는 직접 입력값 + 연결 프로젝트 중 accepted/published 수
HomeData buildHome({
  required DateTime now,
  required List<Task> tasks,
  required List<Meeting> meetings,
  required List<MeetingSeries> series,
  required List<Deadline> deadlines,
  required List<Requirement> requirements,
  required Map<String, int> linkedAcceptedCounts,
}) {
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

  final nextDeadlines =
      deadlines.where((d) => !d.done && d.dueAt.isAfter(now)).toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

  return HomeData(
    today: today,
    overdue: overdue,
    todayMeetings: occurrencesBetween(
      fromDay: today,
      toDay: today,
      meetings: meetings,
      series: series,
    ),
    todayTasks: todayTasks,
    thisWeek: [
      for (final d in days) DayGroup(d, week[d]!..sort(compareOpenTasks)),
    ],
    upcomingDeadlines: [
      for (final d in nextDeadlines.take(upcomingDeadlineCount))
        DeadlineDday(d, dDays(now, d.dueAt)),
    ],
    requirements: [
      for (final r in [...requirements]..sort(compareRequirements))
        RequirementProgress(r, linked: linkedAcceptedCounts[r.id] ?? 0),
    ],
  );
}
