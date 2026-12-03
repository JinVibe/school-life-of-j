import 'package:flutter_test/flutter_test.dart';
import 'package:school_life/features/home/domain/home_builder.dart' as hb;
import 'package:school_life/features/home/domain/meeting_schedule.dart';
import 'package:school_life/features/meetings/domain/meeting.dart';
import 'package:school_life/features/tasks/domain/task.dart';

MeetingSeries series(
  String id, {
  required int weekday,
  required DateTime startsOn,
  int hour = 14,
  int interval = 1,
  DateTime? endsOn,
  bool active = true,
  int duration = 60,
}) => MeetingSeries(
  id: id,
  title: id,
  weekday: weekday,
  startMinutes: hour * 60,
  startsOn: startsOn,
  intervalWeeks: interval,
  endsOn: endsOn,
  active: active,
  durationMin: duration,
);

Meeting meeting(
  String id,
  DateTime startsAt, {
  String? seriesId,
  bool cancelled = false,
  String? title,
  int duration = 60,
}) => Meeting(
  id: id,
  title: title ?? id,
  startsAt: startsAt,
  seriesId: seriesId,
  cancelled: cancelled,
  durationMin: duration,
);

hb.HomeData buildHome({
  required DateTime now,
  required List<Task> tasks,
  required List<Meeting> meetings,
  required List<MeetingSeries> series,
}) => hb.buildHome(
  now: now,
  tasks: tasks,
  meetings: meetings,
  series: series,
  deadlines: const [],
  requirements: const [],
  linkedAcceptedCounts: const {},
);

void main() {
  // 2026-12-02 (수) 오후 3시, 로컬
  final now = DateTime(2026, 12, 2, 15);
  DateTime d(int day, [int hour = 0]) => DateTime(2026, 12, day, hour);

  List<DateTime> starts(MeetingSeries s, DateTime from, DateTime to) =>
      seriesStartsBetween(s, from, to);

  group('반복 회차 계산', () {
    test('starts_on 이후 첫 해당 요일부터 매주', () {
      // 11.30(월) 시작, 목요일 반복 → 12.3 이 첫 회차
      final s = series('목', weekday: 4, startsOn: DateTime(2026, 11, 30));
      expect(starts(s, DateTime(2026, 11, 1), d(17)), [
        d(3, 14),
        d(10, 14),
        d(17, 14),
      ]);
    });

    test('격주: 시작 주 기준으로 2주 간격', () {
      final s = series(
        '격주',
        weekday: 3,
        startsOn: DateTime(2026, 11, 18),
        interval: 2,
      );
      expect(starts(s, DateTime(2026, 11, 15), d(31)), [
        DateTime(2026, 11, 18, 14),
        d(2, 14),
        d(16, 14),
        d(30, 14),
      ]);
      // 중간부터 물어도 같은 위상
      expect(starts(s, d(3), d(20)), [d(16, 14)]);
    });

    test('ends_on 당일은 포함, 다음 날부터 제외', () {
      final incl = series('포함', weekday: 3, startsOn: d(2), endsOn: d(9));
      expect(starts(incl, d(1), d(31)), [d(2, 14), d(9, 14)]);

      final excl = series('제외', weekday: 3, startsOn: d(2), endsOn: d(8));
      expect(starts(excl, d(1), d(31)), [d(2, 14)]);
    });

    test('비활성 규칙은 회차가 없다', () {
      final s = series('꺼짐', weekday: 3, startsOn: d(1), active: false);
      expect(starts(s, d(1), d(31)), isEmpty);
    });

    test('월/연도 경계를 넘어도 7일 간격', () {
      final s = series('연말', weekday: 4, startsOn: d(24));
      expect(starts(s, d(30), DateTime(2027, 1, 8)), [
        d(31, 14),
        DateTime(2027, 1, 7, 14),
      ]);
    });
  });

  group('기간 안의 회의', () {
    test('실제 행이 있으면 같은 회차 자리를 대신하고 중복되지 않는다', () {
      final s = series('랩미팅', weekday: 3, startsOn: DateTime(2026, 11, 4));
      final row = meeting('m1', d(2, 14), seriesId: '랩미팅', title: '랩미팅(기록)');
      final list = occurrencesBetween(
        fromDay: d(2),
        toDay: d(2),
        meetings: [row],
        series: [s],
      );
      expect(list.single.meeting?.id, 'm1');
      expect(list.single.title, '랩미팅(기록)');
      expect(list.single.series?.id, '랩미팅');
    });

    test('UTC 문자열로 읽은 행도 같은 회차로 맞춘다', () {
      final s = series('랩미팅', weekday: 3, startsOn: DateTime(2026, 11, 4));
      final row = Meeting.fromJson({
        'id': 'm1',
        'title': '랩미팅',
        'series_id': '랩미팅',
        'starts_at': d(2, 14).toUtc().toIso8601String(),
      });
      final list = occurrencesBetween(
        fromDay: d(2),
        toDay: d(2),
        meetings: [row],
        series: [s],
      );
      expect(list.single.meeting?.id, 'm1');
    });

    test('취소된 회차는 빠지고, includeCancelled 면 취소 상태로 남는다', () {
      final s = series('랩미팅', weekday: 3, startsOn: DateTime(2026, 11, 4));
      final cancelled = meeting(
        'm1',
        d(2, 14),
        seriesId: '랩미팅',
        cancelled: true,
      );
      expect(
        occurrencesBetween(
          fromDay: d(2),
          toDay: d(2),
          meetings: [cancelled],
          series: [s],
        ),
        isEmpty,
      );
      final all = occurrencesBetween(
        fromDay: d(2),
        toDay: d(2),
        meetings: [cancelled],
        series: [s],
        includeCancelled: true,
      );
      expect(all.single.cancelled, isTrue);
    });

    test('단발성 회의와 반복 회차를 시간순으로 합친다', () {
      final s = series('오후', weekday: 3, startsOn: d(1), hour: 14);
      final morning = meeting('오전', d(2, 10));
      final tomorrow = meeting('내일', d(3, 9));
      final list = occurrencesBetween(
        fromDay: d(2),
        toDay: d(2),
        meetings: [morning, tomorrow],
        series: [s],
      );
      expect(list.map((o) => o.title), ['오전', '오후']);
      expect(list.last.meeting, isNull);
    });
  });

  group('반복 설정을 바꾼 뒤', () {
    test('16시 회차를 열어 둔 날, 규칙을 10시로 바꿔도 그날은 하나만 뜬다', () {
      final s = series('랩미팅', weekday: 3, startsOn: d(2), hour: 10);
      final list = occurrencesBetween(
        fromDay: d(2),
        toDay: d(9),
        meetings: [meeting('기록', d(2, 16), seriesId: '랩미팅')],
        series: [s],
      );
      expect(list.map((o) => (o.startsAt, o.meeting?.id)), [
        (d(2, 16), '기록'),
        (d(9, 10), null),
      ]);
    });

    test('요일을 바꿔도 같은 주에는 하나만 (화 → 목)', () {
      final s = series('랩미팅', weekday: 4, startsOn: DateTime(2026, 11, 1));
      final list = occurrencesBetween(
        fromDay: d(1),
        toDay: d(10),
        meetings: [meeting('화요일기록', d(1, 14), seriesId: '랩미팅')],
        series: [s],
      );
      expect(list.map((o) => o.startsAt), [d(1, 14), d(10, 14)]);
    });

    test('삭제한 회차가 있는 주에는 바뀐 시각의 회차도 안 생긴다', () {
      final s = series('랩미팅', weekday: 3, startsOn: d(2), hour: 10);
      final list = occurrencesBetween(
        fromDay: d(2),
        toDay: d(2),
        meetings: [meeting('삭제', d(2, 16), seriesId: '랩미팅', cancelled: true)],
        series: [s],
      );
      expect(list, isEmpty);
    });

    test('오늘 이후 열어 둔 회차는 새 시각으로 옮기고, 지난 회차는 그대로', () {
      final s = series(
        '랩미팅',
        weekday: 3,
        startsOn: DateTime(2026, 11, 4),
        hour: 10,
        duration: 90,
      );
      final moved = rescheduleForRule(
        series: s,
        now: d(2, 9),
        meetings: [
          meeting('지난주', DateTime(2026, 11, 25, 16), seriesId: '랩미팅'),
          meeting('오늘', d(2, 16), seriesId: '랩미팅'),
          meeting('다음주', d(9, 16), seriesId: '랩미팅'),
          meeting('삭제됨', d(16, 16), seriesId: '랩미팅', cancelled: true),
          meeting('다른규칙', d(9, 16), seriesId: '다른'),
          meeting('단발', d(9, 16)),
        ],
      );
      expect(moved.map((m) => (m.id, m.startsAt, m.durationMin)), [
        ('오늘', d(2, 10), 90),
        ('다음주', d(9, 10), 90),
      ]);
    });

    test('요일을 바꾸면 같은 주의 새 요일로 옮긴다', () {
      final s = series('랩미팅', weekday: 5, startsOn: d(1));
      final moved = rescheduleForRule(
        series: s,
        now: d(2),
        meetings: [meeting('수요일', d(9, 14), seriesId: '랩미팅')],
      );
      expect(moved.single.startsAt, d(11, 14));
    });

    test('이미 새 자리에 있는 행이 있으면 그 주의 다른 행은 옮기지 않는다', () {
      final s = series('랩미팅', weekday: 3, startsOn: d(1), hour: 10);
      final moved = rescheduleForRule(
        series: s,
        now: d(2),
        meetings: [
          meeting('옛시각', d(9, 16), seriesId: '랩미팅'),
          meeting('새시각', d(9, 10), seriesId: '랩미팅'),
        ],
      );
      expect(moved, isEmpty);
    });

    test('다음 회의도 그 주의 기록을 쓴다', () {
      final s = series('랩미팅', weekday: 3, startsOn: d(1), hour: 10);
      final next = nextOccurrenceOf(
        s,
        now: d(2, 9),
        meetings: [meeting('기록', d(2, 16), seriesId: '랩미팅')],
      );
      expect(next?.meeting?.id, '기록');
    });
  });

  group('다가오는 회의', () {
    test('반복 규칙마다 끝나지 않은 다음 회차 1개', () {
      // 오늘 14:00~15:00 회차는 15:00 에 끝났으므로 다음 주
      final s = series('랩미팅', weekday: 3, startsOn: DateTime(2026, 11, 4));
      final next = nextOccurrenceOf(s, now: now, meetings: const []);
      expect(next?.startsAt, d(9, 14));
    });

    test('진행 중인 회차는 아직 다음 회의다', () {
      final s = series(
        '긴회의',
        weekday: 3,
        startsOn: DateTime(2026, 11, 4),
        duration: 120,
      );
      final next = nextOccurrenceOf(s, now: now, meetings: const []);
      expect(next?.startsAt, d(2, 14));
    });

    test('취소된 회차는 건너뛴다', () {
      final s = series('랩미팅', weekday: 3, startsOn: DateTime(2026, 11, 4));
      final next = nextOccurrenceOf(
        s,
        now: now,
        meetings: [meeting('m', d(9, 14), seriesId: '랩미팅', cancelled: true)],
      );
      expect(next?.startsAt, d(16, 14));
    });

    test('ends_on 이 지난 규칙은 다음 회차가 없다', () {
      final s = series('끝남', weekday: 4, startsOn: d(1), endsOn: d(2));
      expect(nextOccurrenceOf(s, now: now, meetings: const []), isNull);
    });

    test('규칙의 다음 회차 + 앞으로의 실제 회의, 끝난 회의와 취소는 제외', () {
      final s = series('랩미팅', weekday: 3, startsOn: DateTime(2026, 11, 4));
      final list = upcomingMeetings(
        now: now,
        series: [s],
        meetings: [
          meeting('끝남', d(2, 10)),
          meeting('취소', d(4, 10), cancelled: true),
          meeting('금요일', d(4, 10)),
          // 미리 열어 둔 다다음 주 회차는 실제 행으로 함께 보인다
          meeting('미리', d(16, 14), seriesId: '랩미팅'),
        ],
      );
      expect(list.map((o) => o.title), ['금요일', '랩미팅', '미리']);
      expect(list[1].startsAt, d(9, 14));
    });
  });

  test('지난 회의는 끝난 실제 행만, 최신순', () {
    final list = pastMeetings(
      now: now,
      meetings: [
        meeting('지난주', DateTime(2026, 11, 25, 14)),
        meeting('오늘오전', d(2, 10)),
        meeting('진행중', d(2, 14), duration: 120),
        meeting('취소', d(1, 10), cancelled: true),
        meeting('내일', d(3, 10)),
      ],
    );
    expect(list.map((m) => m.id), ['오늘오전', '지난주']);
  });

  group('홈 오늘 섹션', () {
    test('오늘 회의는 끝난 것도 포함해 시간순, 다른 날은 제외', () {
      final s = series('랩미팅', weekday: 3, startsOn: DateTime(2026, 11, 4));
      final home = buildHome(
        now: now,
        tasks: const [],
        series: [s],
        meetings: [meeting('저녁', d(2, 19)), meeting('내일', d(3, 10))],
      );
      expect(home.todayMeetings.map((o) => o.title), ['랩미팅', '저녁']);
      expect(home.isEmpty, isFalse);
    });

    test('오늘 회차가 취소되면 오늘 섹션에 없다', () {
      final s = series('랩미팅', weekday: 3, startsOn: DateTime(2026, 11, 4));
      final home = buildHome(
        now: now,
        tasks: [Task(id: 't', title: 't', dueDate: d(2))],
        series: [s],
        meetings: [meeting('m', d(2, 14), seriesId: '랩미팅', cancelled: true)],
      );
      expect(home.todayMeetings, isEmpty);
      expect(home.todayTasks.single.id, 't');
    });

    test('자정이 지나면 어제 회의는 오늘 섹션에서 빠진다', () {
      final home = buildHome(
        now: d(3),
        tasks: const [],
        series: const [],
        meetings: [meeting('어제밤', d(2, 23))],
      );
      expect(home.todayMeetings, isEmpty);
    });
  });

  group('모델', () {
    test('반복 규칙 문구와 시간 변환', () {
      final s = MeetingSeries.fromJson({
        'id': 's',
        'title': '랩미팅',
        'weekday': 2,
        'start_time': '09:30:00',
        'interval_weeks': 2,
        'starts_on': '2026-12-01',
      });
      expect(s.ruleLabel, '2주마다 화 09:30');
      expect(s.toJson()['start_time'], '09:30:00');
      expect(s.toJson()['starts_on'], '2026-12-01');
      expect(s.toJson().containsKey('user_id'), isFalse);
    });

    test('회의 시간 문구', () {
      expect(formatDuration(30), '30분');
      expect(formatDuration(60), '1시간');
      expect(formatDuration(90), '1시간 30분');
    });

    test('회의록 미리보기는 내용이 있는 첫 줄', () {
      expect(notesPreview('\n  \n  결정: 실험 2개 추가 \n다음'), '결정: 실험 2개 추가');
      expect(notesPreview('   '), isNull);
      expect(notesPreview(null), isNull);
    });
  });
}
