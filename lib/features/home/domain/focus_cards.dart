import '../../../core/date_utils.dart';
import '../../deadlines/domain/deadline.dart';
import '../../meetings/domain/meeting.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_logic.dart';
import 'meeting_schedule.dart';

/// 홈 맨 위에 상황에 따라 바뀌어 뜨는 카드.
sealed class FocusCard {
  const FocusCard();
}

/// 곧 시작하는(또는 진행 중인) 회의 준비.
class MeetingPrepCard extends FocusCard {
  const MeetingPrepCard({
    required this.meeting,
    required this.minutesUntil,
    this.previous,
    this.openFromPrevious = const [],
  });

  final MeetingOccurrence meeting;

  /// 시작까지 남은 분. 0 이하면 진행 중.
  final int minutesUntil;

  /// 같은 반복 회의(없으면 같은 프로젝트)의 지난 회의 기록.
  final Meeting? previous;

  /// 지난 회의에서 나온 할 일 중 아직 안 끝난 것.
  final List<Task> openFromPrevious;
}

/// 마감 역산 체크포인트 하나.
class Milestone {
  const Milestone(this.label, this.date, {this.created = false});

  final String label;
  final DateTime date;

  /// 이미 같은 이름의 할 일로 만들어 두었는지.
  final bool created;
}

/// 가까운 외부 마감에 집중.
class DeadlineFocusCard extends FocusCard {
  const DeadlineFocusCard({
    required this.deadline,
    required this.days,
    required this.milestones,
    required this.projectTasks,
  });

  final Deadline deadline;
  final int days;

  /// 오늘 이후의 체크포인트 (가까운 순).
  final List<Milestone> milestones;

  /// 그 프로젝트의 미완료 할 일 (앞에서 3개).
  final List<Task> projectTasks;

  List<Milestone> get missing => [
    for (final m in milestones)
      if (!m.created) m,
  ];
}

/// 아침: 오늘 계획 + 어제까지 못 끝낸 일.
class PlanTodayCard extends FocusCard {
  const PlanTodayCard({
    required this.meetingCount,
    required this.taskCount,
    required this.carryOver,
  });

  final int meetingCount;
  final int taskCount;

  /// 지난 일 (오늘로 옮길 후보).
  final List<Task> carryOver;
}

/// 저녁: 오늘 남은 일 정리.
class WrapUpCard extends FocusCard {
  const WrapUpCard({required this.remaining});

  final List<Task> remaining;
}

/// 회의 준비 카드를 띄우는 시간 (시작 전).
const meetingPrepWindow = Duration(minutes: 90);

/// 마감 집중 카드를 띄우는 남은 일수.
const deadlineFocusDays = 14;

/// 마감 역산 체크포인트: (이름, 마감 며칠 전).
const milestoneTemplate = [
  ('실험·결과 정리', 21),
  ('초안 완성', 14),
  ('공저자·교수님 검토', 7),
  ('최종 교정', 3),
];

/// 체크포인트로 만드는 할 일 제목: "NeurIPS 투고 · 초안 완성"
String milestoneTaskTitle(Deadline d, String label) => '${d.title} · $label';

/// 아침 카드 시간대 [5시, 12시), 저녁 카드 [18시, 24시).
bool _isMorning(DateTime now) => now.hour >= 5 && now.hour < 12;
bool _isEvening(DateTime now) => now.hour >= 18;

/// 홈 맨 위 카드들. 순수 함수이며 "지금"은 인자로 받는다. 최대 [limit]개.
///
/// 우선순위: 회의 준비 → (D-3 이내) 마감 집중 → 아침/저녁 → 마감 집중
List<FocusCard> buildFocusCards({
  required DateTime now,
  required List<Task> tasks,
  required List<Meeting> meetings,
  required List<MeetingSeries> series,
  required List<Deadline> deadlines,
  int limit = 2,
}) {
  final today = dateOnly(now);
  final cards = <FocusCard>[];

  final prep = _meetingPrep(now, today, tasks, meetings, series);
  if (prep != null) cards.add(prep);

  final focus = _deadlineFocus(now, today, tasks, deadlines);
  if (focus != null && focus.days <= 3) cards.add(focus);

  final open = tasks.where((t) => !t.isDone && t.dueDate != null);
  if (_isMorning(now)) {
    final carry = open.where((t) => daysBetween(today, t.dueDate!) < 0).toList()
      ..sort(compareOpenTasks);
    final todayTasks = open.where((t) => daysBetween(today, t.dueDate!) == 0);
    final todayMeetings = occurrencesBetween(
      fromDay: today,
      toDay: today,
      meetings: meetings,
      series: series,
    );
    if (carry.isNotEmpty || todayTasks.isNotEmpty || todayMeetings.isNotEmpty) {
      cards.add(
        PlanTodayCard(
          meetingCount: todayMeetings.length,
          taskCount: todayTasks.length,
          carryOver: carry,
        ),
      );
    }
  } else if (_isEvening(now)) {
    final remaining =
        open.where((t) => daysBetween(today, t.dueDate!) <= 0).toList()
          ..sort(compareOpenTasks);
    if (remaining.isNotEmpty) cards.add(WrapUpCard(remaining: remaining));
  }

  if (focus != null && focus.days > 3) cards.add(focus);
  return cards.take(limit).toList();
}

MeetingPrepCard? _meetingPrep(
  DateTime now,
  DateTime today,
  List<Task> tasks,
  List<Meeting> meetings,
  List<MeetingSeries> series,
) {
  final todays = occurrencesBetween(
    fromDay: today,
    toDay: today,
    meetings: meetings,
    series: series,
  );
  for (final o in todays) {
    final untilStart = o.startsAt.difference(now);
    final ongoing = untilStart.isNegative && o.endsAt.isAfter(now);
    if (!ongoing && (untilStart.isNegative || untilStart > meetingPrepWindow)) {
      continue;
    }
    final previous = _previousMeeting(o, meetings);
    return MeetingPrepCard(
      meeting: o,
      minutesUntil: untilStart.inMinutes,
      previous: previous,
      openFromPrevious: previous == null
          ? const []
          : (tasks
                .where((t) => t.meetingId == previous.id && !t.isDone)
                .toList()
              ..sort(compareOpenTasks)),
    );
  }
  return null;
}

/// 같은 반복 회의의 직전 기록. 반복이 아니면 같은 프로젝트의 직전 회의.
Meeting? _previousMeeting(MeetingOccurrence o, List<Meeting> meetings) {
  final seriesId = o.series?.id ?? o.meeting?.seriesId;
  final projectId = o.projectId;
  if (seriesId == null && projectId == null) return null;
  Meeting? best;
  for (final m in meetings) {
    if (m.cancelled || m.id == o.meeting?.id) continue;
    if (!m.startsAt.isBefore(o.startsAt)) continue;
    final same = seriesId != null
        ? m.seriesId == seriesId
        : m.projectId == projectId;
    if (!same) continue;
    if (best == null || m.startsAt.isAfter(best.startsAt)) best = m;
  }
  return best;
}

DeadlineFocusCard? _deadlineFocus(
  DateTime now,
  DateTime today,
  List<Task> tasks,
  List<Deadline> deadlines,
) {
  final upcoming =
      deadlines.where((d) => !d.done && d.dueAt.isAfter(now)).toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  if (upcoming.isEmpty) return null;
  final d = upcoming.first;
  final days = dDays(now, d.dueAt);
  if (days > deadlineFocusDays) return null;

  final dueDay = dateOnly(d.dueAt.toLocal());
  final titles = {
    for (final t in tasks)
      if (t.projectId == d.projectId) t.title,
  };
  final milestones = [
    for (final (label, before) in milestoneTemplate)
      if (!DateTime(
        dueDay.year,
        dueDay.month,
        dueDay.day - before,
      ).isBefore(today))
        Milestone(
          label,
          DateTime(dueDay.year, dueDay.month, dueDay.day - before),
          created: titles.contains(milestoneTaskTitle(d, label)),
        ),
  ];
  final projectTasks = d.projectId == null
      ? const <Task>[]
      : (tasks.where((t) => t.projectId == d.projectId && !t.isDone).toList()
              ..sort(compareOpenTasks))
            .take(3)
            .toList();
  return DeadlineFocusCard(
    deadline: d,
    days: days,
    milestones: milestones,
    projectTasks: projectTasks,
  );
}
