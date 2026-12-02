import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:school_life/core/date_utils.dart';
import 'package:school_life/features/tasks/domain/task.dart';
import 'package:school_life/features/tasks/domain/task_logic.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ko_KR'));

  group('date_utils', () {
    test('DB date 문자열 왕복', () {
      final d = parseDbDate('2026-12-03');
      expect(d, DateTime(2026, 12, 3));
      expect(toDbDate(d), '2026-12-03');
      expect(toDbDate(DateTime(987, 1, 5)), '0987-01-05');
    });

    test('짧은 날짜 표기는 "12.3 (목)"', () {
      expect(formatShortDate(DateTime(2026, 12, 3)), '12.3 (목)');
    });

    test('upcomingFriday: 월~금은 이번 주, 토/일은 다음 주', () {
      // 2026-11-30 은 월요일
      expect(upcomingFriday(DateTime(2026, 11, 30, 10)), (
        date: DateTime(2026, 12, 4),
        nextWeek: false,
      ));
      expect(upcomingFriday(DateTime(2026, 12, 4, 23)), (
        date: DateTime(2026, 12, 4),
        nextWeek: false,
      ));
      expect(upcomingFriday(DateTime(2026, 12, 5)), (
        date: DateTime(2026, 12, 11),
        nextWeek: true,
      ));
      expect(upcomingFriday(DateTime(2026, 12, 6)), (
        date: DateTime(2026, 12, 11),
        nextWeek: true,
      ));
    });
  });

  group('Task json', () {
    test('due_date 는 날짜 문자열로 왕복하고 쓰기 맵에 id/user_id 가 없다', () {
      final t = Task.fromJson({
        'id': 't1',
        'user_id': 'u1',
        'title': '실험 돌리기',
        'project_id': 'p1',
        'due_date': '2026-12-03',
        'status': 'todo',
        'priority': 0,
        'created_at': '2026-12-01T00:00:00Z',
      });
      expect(t.dueDate, DateTime(2026, 12, 3));
      final json = t.toJson();
      expect(json['due_date'], '2026-12-03');
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('user_id'), isFalse);
    });

    test('withDone 은 completed_at 을 같이 맞춘다', () {
      const t = Task(id: 't', title: 't');
      final now = DateTime.utc(2026, 12, 2, 6);
      final done = t.withDone(true, now: now);
      expect(done.status, TaskStatus.done);
      expect(done.completedAt, now);
      final undone = done.withDone(false, now: now);
      expect(undone.status, TaskStatus.todo);
      expect(undone.completedAt, isNull);
      expect(undone.sameContent(t), isTrue);
    });
  });

  test('compareOpenTasks: 마감 있는 것 먼저, 마감 없는 것은 뒤', () {
    final list = [
      const Task(id: '없음', title: '없음'),
      Task(id: '12/5', title: '12/5', dueDate: DateTime(2026, 12, 5)),
      Task(id: '12/3', title: '12/3', dueDate: DateTime(2026, 12, 3)),
    ]..sort(compareOpenTasks);
    expect(list.map((t) => t.id), ['12/3', '12/5', '없음']);
  });

  test('recentProjectIds: 최근 할 일을 만든 프로젝트부터, 나머지는 원래 순서', () {
    Task t(String pid, int day) => Task(
      id: '$pid$day',
      title: 'x',
      projectId: pid,
      createdAt: DateTime.utc(2026, 12, day),
    );
    final order = recentProjectIds(
      projectIds: ['a', 'b', 'c', 'd'],
      tasks: [t('b', 1), t('c', 3), t('b', 2)],
    );
    expect(order, ['c', 'b', 'a', 'd']);
  });

  test('openTaskCounts: 프로젝트별 미완료 수', () {
    final counts = openTaskCounts([
      const Task(id: '1', title: '', projectId: 'a'),
      const Task(id: '2', title: '', projectId: 'a', status: TaskStatus.done),
      const Task(id: '3', title: '', projectId: 'b'),
      const Task(id: '4', title: ''),
    ]);
    expect(counts, {'a': 1, 'b': 1});
  });
}
