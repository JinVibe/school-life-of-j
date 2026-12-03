import 'package:flutter_test/flutter_test.dart';
import 'package:school_life/features/deadlines/domain/deadline.dart';
import 'package:school_life/features/home/domain/home_builder.dart';
import 'package:school_life/features/projects/domain/project.dart';
import 'package:school_life/features/requirements/domain/requirement.dart';

final aoe = zoneByLabel('AoE')!;
final kst = zoneByLabel('KST')!;

Deadline deadline(String id, DateTime dueAt, {bool done = false}) =>
    Deadline(id: id, title: id, dueAt: dueAt.toUtc(), done: done);

Requirement count(
  String id, {
  double? target,
  double current = 0,
  int order = 0,
}) => Requirement(
  id: id,
  title: id,
  kind: RequirementKind.count,
  target: target,
  current: current,
  sortOrder: order,
);

Requirement check(String id, {bool done = false, int order = 0}) => Requirement(
  id: id,
  title: id,
  kind: RequirementKind.check,
  done: done,
  sortOrder: order,
);

HomeData home({
  required DateTime now,
  List<Deadline> deadlines = const [],
  List<Requirement> requirements = const [],
  Map<String, int> linked = const {},
}) => buildHome(
  now: now,
  tasks: const [],
  meetings: const [],
  series: const [],
  deadlines: deadlines,
  requirements: requirements,
  linkedAcceptedCounts: linked,
);

void main() {
  // 2026-12-02 (수) 오후 3시, 로컬
  final now = DateTime(2026, 12, 2, 15);

  group('표준시 변환', () {
    test('AoE 12.10 23:59 는 UTC 12.11 11:59', () {
      final utc = zonedToUtc(DateTime(2026, 12, 10), 23 * 60 + 59, aoe);
      expect(utc, DateTime.utc(2026, 12, 11, 11, 59));
    });

    test('KST 자정은 UTC 전날 15시', () {
      expect(
        zonedToUtc(DateTime(2026, 12, 10), 0, kst),
        DateTime.utc(2026, 12, 9, 15),
      );
    });

    test('입력한 표준시로 되돌리면 원래 날짜와 시각', () {
      final utc = zonedToUtc(DateTime(2026, 12, 31), 23 * 60 + 59, aoe);
      final back = utcToZoned(utc, aoe);
      expect(back.date, DateTime(2026, 12, 31));
      expect(back.minutes, 23 * 60 + 59);
    });

    test('모르는 표기는 null', () {
      expect(zoneByLabel('XYZ'), isNull);
    });
  });

  group('D-day', () {
    test('마감 시각의 로컬 날짜 기준으로 센다', () {
      expect(dDays(now, DateTime(2026, 12, 11, 20, 59)), 9);
      expect(dDays(now, DateTime(2026, 12, 2, 23, 59)), 0);
      expect(dDays(now, DateTime(2026, 12, 1, 9)), -1);
    });

    test('표기', () {
      expect(dDayLabel(12), 'D-12');
      expect(dDayLabel(0), 'D-day');
      expect(dDayLabel(-3), 'D+3');
    });

    test(
      'KST 기기에서 AoE 12.10 23:59 마감은 12.11 기준 D-9',
      () {
        final due = zonedToUtc(DateTime(2026, 12, 10), 23 * 60 + 59, aoe);
        expect(dDays(now, due), 9);
      },
      skip: DateTime(2026, 12, 2).timeZoneOffset != const Duration(hours: 9)
          ? '기기 시간대가 KST 가 아님'
          : false,
    );

    test('json 은 UTC 로 저장하고 표기는 그대로', () {
      final d = Deadline.fromJson({
        'id': 'd',
        'title': 'NeurIPS',
        'due_at': '2026-12-11T11:59:00+00:00',
        'tz_label': 'AoE',
      });
      expect(d.dueAt, DateTime.utc(2026, 12, 11, 11, 59));
      expect(d.toJson()['due_at'], '2026-12-11T11:59:00.000Z');
      expect(d.toJson()['tz_label'], 'AoE');
      expect(d.toJson().containsKey('user_id'), isFalse);
    });
  });

  group('홈 다가오는 마감', () {
    test('지나지 않은 미완료 마감 중 가까운 2개', () {
      final h = home(
        now: now,
        deadlines: [
          deadline('먼것', DateTime(2027, 1, 20)),
          deadline('완료', DateTime(2026, 12, 3), done: true),
          deadline('지남', DateTime(2026, 12, 2, 14)),
          deadline('오늘밤', DateTime(2026, 12, 2, 23, 59)),
          deadline('다음주', DateTime(2026, 12, 9, 12)),
        ],
      );
      expect(h.upcomingDeadlines.map((d) => (d.deadline.id, d.days)), [
        ('오늘밤', 0),
        ('다음주', 7),
      ]);
    });

    test('마감만 있어도 홈이 비어 있지 않다', () {
      final h = home(
        now: now,
        deadlines: [deadline('a', DateTime(2026, 12, 5))],
      );
      expect(h.isEmpty, isFalse);
    });
  });

  group('졸업요건', () {
    final projects = [
      const Project(id: 'p1', title: 'p1', status: ProjectStatus.accepted),
      const Project(id: 'p2', title: 'p2', status: ProjectStatus.published),
      const Project(id: 'p3', title: 'p3', status: ProjectStatus.submitted),
    ];

    test('연결 프로젝트 중 accepted/published 만 센다', () {
      final counts = linkedAcceptedCounts(
        links: const [
          RequirementLink('논문', 'p1'),
          RequirementLink('논문', 'p2'),
          RequirementLink('논문', 'p3'),
          RequirementLink('저널', 'p3'),
        ],
        projects: projects,
      );
      expect(counts, {'논문': 2});
    });

    test('한 줄 요약: 정렬 순서대로, count 는 입력값 + 연결 수', () {
      final h = home(
        now: now,
        requirements: [
          check('자격시험', order: 2),
          count('학점', target: 24, current: 18, order: 0),
          count('논문', target: 1, order: 1),
        ],
        linked: const {'논문': 1},
      );
      expect(h.requirementSummary, '학점 18/24 · 논문 1/1 · 자격시험 미완료');
      expect(h.requirements.map((r) => r.complete), [false, true, false]);
    });

    test('진행 비율은 0~1, 목표가 없으면 null', () {
      expect(
        RequirementProgress(count('a', target: 24, current: 18)).ratio,
        0.75,
      );
      expect(RequirementProgress(count('a', target: 2, current: 5)).ratio, 1);
      expect(RequirementProgress(count('a')).ratio, isNull);
      expect(RequirementProgress(check('a')).ratio, isNull);
    });

    test('숫자 표기와 numeric 문자열 읽기', () {
      expect(formatNumber(18), '18');
      expect(formatNumber(18.5), '18.5');
      final r = Requirement.fromJson({
        'id': 'r',
        'title': '학점',
        'kind': 'count',
        'target': '24',
        'current': 18.5,
      });
      expect(r.target, 24);
      expect(RequirementProgress(r).summary, '학점 18.5/24');
      expect(r.toJson()['kind'], 'count');
      expect(r.toJson().containsKey('user_id'), isFalse);
    });
  });
}
