import 'package:flutter_test/flutter_test.dart';
import 'package:school_life/features/deadlines/domain/deadline.dart';
import 'package:school_life/features/home/domain/focus_cards.dart';
import 'package:school_life/features/meetings/domain/meeting.dart';
import 'package:school_life/features/tasks/domain/task.dart';

DateTime d(int day, [int hour = 0, int minute = 0]) =>
    DateTime(2026, 12, day, hour, minute);

final labMeeting = MeetingSeries(
  id: 'lab',
  title: '랩미팅',
  projectId: 'p',
  weekday: DateTime.wednesday,
  startMinutes: 14 * 60,
  startsOn: DateTime(2026, 11, 4),
);

List<FocusCard> cards(
  DateTime now, {
  List<Task> tasks = const [],
  List<Meeting> meetings = const [],
  List<MeetingSeries> series = const [],
  List<Deadline> deadlines = const [],
  int limit = 5,
}) => buildFocusCards(
  now: now,
  tasks: tasks,
  meetings: meetings,
  series: series,
  deadlines: deadlines,
  limit: limit,
);

void main() {
  group('회의 준비', () {
    final lastWeek = Meeting(
      id: 'm-1125',
      title: '랩미팅',
      seriesId: 'lab',
      projectId: 'p',
      startsAt: DateTime(2026, 11, 25, 14),
      notes: '실험 2개 추가하기',
    );
    final tasks = [
      const Task(id: '열림', title: '실험 추가', meetingId: 'm-1125'),
      const Task(
        id: '완료',
        title: '자료 조사',
        meetingId: 'm-1125',
        status: TaskStatus.done,
      ),
    ];

    test('시작 90분 전부터 지난 회의 기록과 남은 할 일을 보여 준다', () {
      final c =
          cards(
                d(2, 13),
                series: [labMeeting],
                meetings: [lastWeek],
                tasks: tasks,
              ).single
              as MeetingPrepCard;
      expect(c.minutesUntil, 60);
      expect(c.previous?.id, 'm-1125');
      expect(c.openFromPrevious.map((t) => t.id), ['열림']);
    });

    test('90분보다 많이 남았으면 없다', () {
      expect(cards(d(2, 12), series: [labMeeting]), isEmpty);
    });

    test('진행 중인 회의도 준비 카드로 (남은 분 음수)', () {
      final c = cards(d(2, 14, 30), series: [labMeeting]).single;
      expect((c as MeetingPrepCard).minutesUntil, -30);
    });

    test('끝난 회의는 없다', () {
      expect(cards(d(2, 15, 1), series: [labMeeting]), isEmpty);
    });
  });

  group('마감 집중 + 역산 체크포인트', () {
    final neurips = Deadline(
      id: 'n',
      title: 'NeurIPS 투고',
      projectId: 'p',
      dueAt: d(16, 23, 59).toUtc(),
    );

    test('14일 이내면 오늘 이후 체크포인트만, 만든 건 표시', () {
      final c =
          cards(
                d(2, 13),
                deadlines: [neurips],
                tasks: [
                  Task(
                    id: 't',
                    title: milestoneTaskTitle(neurips, '초안 완성'),
                    projectId: 'p',
                  ),
                ],
              ).single
              as DeadlineFocusCard;
      expect(c.days, 14);
      // 실험·결과 정리(D-21, 11.25)는 지나서 빠진다
      expect(c.milestones.map((m) => (m.label, m.date, m.created)), [
        ('초안 완성', d(2), true),
        ('공저자·교수님 검토', d(9), false),
        ('최종 교정', d(13), false),
      ]);
      expect(c.missing.map((m) => m.label), ['공저자·교수님 검토', '최종 교정']);
    });

    test('15일 이상 남았으면 없다', () {
      expect(cards(d(1, 13), deadlines: [neurips]), isEmpty);
    });

    test('완료했거나 지난 마감은 건너뛰고 다음 마감', () {
      final c =
          cards(
                d(2, 13),
                deadlines: [
                  Deadline(
                    id: '완료',
                    title: 'a',
                    dueAt: d(3).toUtc(),
                    done: true,
                  ),
                  Deadline(id: '지남', title: 'b', dueAt: d(2, 9).toUtc()),
                  neurips,
                ],
              ).single
              as DeadlineFocusCard;
      expect(c.deadline.id, 'n');
    });

    test('프로젝트의 미완료 할 일 3개까지', () {
      final c =
          cards(
                d(2, 13),
                deadlines: [neurips],
                tasks: [
                  for (var i = 0; i < 5; i++)
                    Task(
                      id: 't$i',
                      title: 't$i',
                      projectId: 'p',
                      dueDate: d(3 + i),
                    ),
                  Task(id: '다른', title: '다른', projectId: 'q', dueDate: d(3)),
                ],
              ).single
              as DeadlineFocusCard;
      expect(c.projectTasks.map((t) => t.id), ['t0', 't1', 't2']);
    });
  });

  group('아침 / 저녁', () {
    final overdue = Task(id: '어제', title: '어제', dueDate: d(1));
    final todayTask = Task(id: '오늘', title: '오늘', dueDate: d(2));

    test('아침: 오늘 개수와 어제까지 못 끝낸 일', () {
      final c =
          cards(
                d(2, 9),
                tasks: [overdue, todayTask],
                series: [labMeeting],
              ).single
              as PlanTodayCard;
      expect(c.meetingCount, 1);
      expect(c.taskCount, 1);
      expect(c.carryOver.map((t) => t.id), ['어제']);
    });

    test('아침이라도 아무것도 없으면 카드 없음', () {
      expect(cards(d(2, 9)), isEmpty);
    });

    test('저녁: 오늘·지난 미완료 일을 정리 대상으로', () {
      final c =
          cards(
                d(2, 20),
                tasks: [
                  overdue,
                  todayTask,
                  Task(id: '내일', title: '내일', dueDate: d(3)),
                ],
              ).single
              as WrapUpCard;
      expect(c.remaining.map((t) => t.id), ['어제', '오늘']);
    });

    test('낮에는 아침/저녁 카드가 없다', () {
      expect(cards(d(2, 14, 59), tasks: [overdue]), isEmpty);
    });
  });

  test('우선순위: 회의 준비 → D-3 이내 마감 → 아침 → 그 밖의 마감, 최대 개수', () {
    final soon = Deadline(id: '임박', title: '임박', dueAt: d(4, 12).toUtc());
    final later = Deadline(id: '여유', title: '여유', dueAt: d(12).toUtc());
    final morningMeeting = MeetingSeries(
      id: 's',
      title: '아침회의',
      weekday: DateTime.wednesday,
      startMinutes: 10 * 60,
      startsOn: d(1),
    );
    final all = cards(
      d(2, 9),
      series: [morningMeeting],
      deadlines: [soon],
      tasks: [Task(id: 'x', title: 'x', dueDate: d(1))],
    );
    expect(all.map((c) => c.runtimeType), [
      MeetingPrepCard,
      DeadlineFocusCard,
      PlanTodayCard,
    ]);

    final calm = cards(
      d(2, 9),
      deadlines: [later],
      tasks: [Task(id: 'x', title: 'x', dueDate: d(1))],
    );
    expect(calm.map((c) => c.runtimeType), [PlanTodayCard, DeadlineFocusCard]);

    final limited = cards(
      d(2, 9),
      series: [morningMeeting],
      deadlines: [soon],
      tasks: [Task(id: 'x', title: 'x', dueDate: d(1))],
      limit: 2,
    );
    expect(limited.length, 2);
  });
}
