import 'package:flutter_test/flutter_test.dart';
import 'package:school_life/features/calendar/domain/calendar_logic.dart';
import 'package:school_life/features/deadlines/domain/deadline.dart';
import 'package:school_life/features/meetings/domain/meeting.dart';
import 'package:school_life/features/tasks/domain/task.dart';

void main() {
  DateTime d(int day, [int hour = 0, int minute = 0]) =>
      DateTime(2026, 12, day, hour, minute);

  final series = MeetingSeries(
    id: 's',
    title: '랩미팅',
    weekday: DateTime.tuesday,
    startMinutes: 14 * 60,
    startsOn: d(1),
  );

  Map<DateTime, DayEvents> events({
    List<Task> tasks = const [],
    List<Meeting> meetings = const [],
    List<Deadline> deadlines = const [],
  }) => eventsBetween(
    fromDay: d(1),
    toDay: d(31),
    tasks: tasks,
    meetings: meetings,
    series: [series],
    deadlines: deadlines,
  );

  test('반복 회차가 매주 해당 요일에 들어간다', () {
    final e = events();
    expect(e.keys.toList()..sort(), [d(1), d(8), d(15), d(22), d(29)]);
    expect(e[d(8)]!.meetings.single.startsAt, d(8, 14));
  });

  test('취소된 회차는 빠진다', () {
    final e = events(
      meetings: [
        Meeting(
          id: 'm',
          title: '랩미팅',
          startsAt: d(8, 14),
          seriesId: 's',
          cancelled: true,
        ),
      ],
    );
    expect(e.containsKey(d(8)), isFalse);
  });

  test('외부 마감은 마감 시각의 로컬 날짜에 들어간다', () {
    final e = events(
      deadlines: [
        Deadline(id: 'a', title: 'a', dueAt: d(10, 23, 59).toUtc()),
        Deadline(id: 'b', title: 'b', dueAt: d(11, 0, 1).toUtc(), done: true),
        Deadline(id: '범위밖', title: 'x', dueAt: DateTime(2027, 1, 1).toUtc()),
      ],
    );
    expect(e[d(10)]!.deadlines.map((x) => x.id), ['a']);
    expect(e[d(10)]!.hasOpenDeadlines, isTrue);
    expect(e[d(11)]!.hasOpenDeadlines, isFalse);
    expect(
      e.values.expand((x) => x.deadlines).map((x) => x.id),
      isNot(contains('범위밖')),
    );
  });

  test('할 일은 마감일 기준, 미완료 먼저, 마감 없는 건 제외', () {
    final e = events(
      tasks: [
        Task(id: '완료', title: '완료', dueDate: d(3), status: TaskStatus.done),
        Task(id: '할일', title: '할일', dueDate: d(3)),
        const Task(id: '마감없음', title: '마감없음'),
      ],
    );
    expect(e[d(3)]!.tasks.map((t) => t.id), ['할일', '완료']);
    expect(e[d(3)]!.hasOpenTasks, isTrue);
    expect(e.values.expand((x) => x.tasks).length, 2);
  });
}
