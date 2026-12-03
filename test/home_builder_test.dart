import 'package:flutter_test/flutter_test.dart';
import 'package:school_life/features/home/domain/home_builder.dart' as hb;
import 'package:school_life/features/tasks/domain/task.dart';

/// 회의 없이 할 일만 넣는 경우.
hb.HomeData buildHome({required DateTime now, required List<Task> tasks}) =>
    hb.buildHome(
      now: now,
      tasks: tasks,
      meetings: const [],
      series: const [],
      deadlines: const [],
      requirements: const [],
      linkedAcceptedCounts: const {},
    );

Task task(
  String id, {
  DateTime? due,
  TaskStatus status = TaskStatus.todo,
  String? dueTime,
  int priority = 0,
}) => Task(
  id: id,
  title: id,
  dueDate: due,
  dueTime: dueTime,
  status: status,
  priority: priority,
  createdAt: DateTime.utc(2026, 1, 1),
);

void main() {
  // 2026-12-02 (수) 오후 3시, 로컬
  final now = DateTime(2026, 12, 2, 15);
  DateTime d(int day) => DateTime(2026, 12, day);

  List<String> ids(Iterable<Task> ts) => ts.map((t) => t.id).toList();

  group('분류', () {
    test('지난 일 / 오늘 / 이번 주로 나뉘고 지난 일수를 센다', () {
      final home = buildHome(
        now: now,
        tasks: [
          task('3일전', due: DateTime(2026, 11, 29)),
          task('어제', due: d(1)),
          task('오늘', due: d(2)),
          task('내일', due: d(3)),
        ],
      );
      expect(home.overdue.map((o) => (o.task.id, o.daysOverdue)), [
        ('3일전', 3),
        ('어제', 1),
      ]);
      expect(ids(home.todayTasks), ['오늘']);
      expect(home.thisWeek.single.date, d(3));
      expect(ids(home.thisWeek.single.tasks), ['내일']);
    });

    test('이번 주 경계: 7일째는 포함, 8일째는 제외', () {
      final home = buildHome(
        now: now,
        tasks: [
          task('7일째', due: d(9)),
          task('8일째', due: d(10)),
        ],
      );
      expect(home.thisWeek.map((g) => g.date), [d(9)]);
      expect(ids(home.thisWeek.expand((g) => g.tasks)), ['7일째']);
    });

    test('완료된 할 일과 마감 없는 할 일은 어디에도 없다', () {
      final home = buildHome(
        now: now,
        tasks: [
          task('완료-연체', due: d(1), status: TaskStatus.done),
          task('완료-오늘', due: d(2), status: TaskStatus.done),
          task('완료-이번주', due: d(4), status: TaskStatus.done),
          task('마감없음'),
        ],
      );
      expect(home.isEmpty, isTrue);
    });

    test('doing 상태도 미완료로 본다', () {
      final home = buildHome(
        now: now,
        tasks: [task('진행중', due: d(2), status: TaskStatus.doing)],
      );
      expect(ids(home.todayTasks), ['진행중']);
    });
  });

  group('오늘 판단은 로컬 날짜 기준', () {
    test('자정 직전(23:59)에도 같은 날이 오늘', () {
      final home = buildHome(
        now: DateTime(2026, 12, 2, 23, 59, 59),
        tasks: [
          task('오늘', due: d(2)),
          task('내일', due: d(3)),
        ],
      );
      expect(ids(home.todayTasks), ['오늘']);
      expect(home.overdue, isEmpty);
    });

    test('자정이 지나면(00:00) 어제 마감은 1일 지남', () {
      final home = buildHome(
        now: DateTime(2026, 12, 3),
        tasks: [task('어제', due: d(2))],
      );
      expect(home.overdue.single.daysOverdue, 1);
    });

    test('UTC 로 들어온 now 는 로컬로 바꿔서 판단한다', () {
      final home = buildHome(
        now: now.toUtc(),
        tasks: [task('오늘', due: d(2))],
      );
      expect(ids(home.todayTasks), ['오늘']);
    });

    test('월/연도 경계도 일수로 센다', () {
      final home = buildHome(
        now: DateTime(2027, 1, 2, 9),
        tasks: [
          task('작년', due: DateTime(2026, 12, 31)),
          task('다음주', due: DateTime(2027, 1, 9)),
        ],
      );
      expect(home.overdue.single.daysOverdue, 2);
      expect(home.thisWeek.single.date, DateTime(2027, 1, 9));
    });
  });

  group('정렬', () {
    test('이번 주는 날짜순으로 묶이고, 같은 날 안에서는 시각 → 중요 순', () {
      final home = buildHome(
        now: now,
        tasks: [
          task('금', due: d(4)),
          task('목-보통', due: d(3)),
          task('목-중요', due: d(3), priority: 1),
          task('목-9시', due: d(3), dueTime: '09:00:00'),
        ],
      );
      expect(home.thisWeek.map((g) => g.date), [d(3), d(4)]);
      expect(ids(home.thisWeek.first.tasks), ['목-9시', '목-중요', '목-보통']);
    });

    test('지난 일은 오래된 것부터', () {
      final home = buildHome(
        now: now,
        tasks: [
          task('어제', due: d(1)),
          task('5일전', due: DateTime(2026, 11, 27)),
        ],
      );
      expect(ids(home.overdue.map((o) => o.task)), ['5일전', '어제']);
    });
  });
}
