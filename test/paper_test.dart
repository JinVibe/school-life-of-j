import 'package:flutter_test/flutter_test.dart';
import 'package:school_life/features/papers/domain/paper.dart';
import 'package:school_life/features/papers/domain/paper_logic.dart';

void main() {
  group('Paper json', () {
    test('DB enum 값과 날짜를 왕복하고, 쓰기 맵에 id/user_id 가 없다', () {
      final p = Paper.fromJson({
        'id': 'x',
        'user_id': 'u',
        'title': 'Attention Is All You Need',
        'authors': 'Vaswani et al.',
        'year': 2017,
        'status': 'to_read',
        'read_on': '2026-12-01',
        'problem': '순차 연산',
        'my_thoughts': '내 생각',
      });
      expect(p.status, PaperStatus.toRead);
      expect(p.readOn, DateTime(2026, 12, 1));
      final json = p.toJson();
      expect(json['status'], 'to_read');
      expect(json['read_on'], '2026-12-01');
      expect(json['my_thoughts'], '내 생각');
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('user_id'), isFalse);
    });
  });

  group('withStatus', () {
    final today = DateTime(2026, 12, 2, 15, 30);

    test('읽음으로 바꾸면 비어 있던 읽은 날짜를 오늘로 채운다', () {
      const p = Paper(id: 'x', title: 't');
      final read = p.withStatus(PaperStatus.read, today: today);
      expect(read.readOn, DateTime(2026, 12, 2));
    });

    test('이미 읽은 날짜가 있으면 그대로 둔다', () {
      final p = Paper(id: 'x', title: 't', readOn: DateTime(2026, 11, 1));
      expect(
        p.withStatus(PaperStatus.read, today: today).readOn,
        DateTime(2026, 11, 1),
      );
    });

    test('읽음이 아닌 상태로 바꿀 때는 날짜를 건드리지 않는다', () {
      const p = Paper(id: 'x', title: 't');
      expect(p.withStatus(PaperStatus.reading, today: today).readOn, isNull);
    });
  });

  test('정렬: 읽는 중 → 읽을 것(최근 추가 순) → 읽음(읽은 날짜 최신순, 없으면 뒤)', () {
    Paper p(String id, PaperStatus s, {DateTime? readOn, int created = 1}) =>
        Paper(
          id: id,
          title: id,
          status: s,
          readOn: readOn,
          createdAt: DateTime.utc(2026, 1, created),
        );
    final list = [
      p('읽음-날짜없음', PaperStatus.read),
      p('읽음-11월', PaperStatus.read, readOn: DateTime(2026, 11, 1)),
      p('읽을것-옛날', PaperStatus.toRead, created: 1),
      p('읽음-12월', PaperStatus.read, readOn: DateTime(2026, 12, 1)),
      p('읽는중', PaperStatus.reading),
      p('읽을것-최근', PaperStatus.toRead, created: 5),
    ]..sort(comparePapers);
    expect(list.map((x) => x.id), [
      '읽는중',
      '읽을것-최근',
      '읽을것-옛날',
      '읽음-12월',
      '읽음-11월',
      '읽음-날짜없음',
    ]);
  });

  group('검색', () {
    const paper = Paper(
      id: 'x',
      title: 'Attention Is All You Need',
      authors: 'Vaswani et al.',
      venue: 'NeurIPS',
    );

    test('빈 검색어는 모두 일치', () {
      expect(paperMatches(paper, '  '), isTrue);
    });

    test('대소문자 무시, 여러 단어는 모두 들어 있어야 일치', () {
      expect(paperMatches(paper, 'attention'), isTrue);
      expect(paperMatches(paper, 'vaswani neurips'), isTrue);
      expect(paperMatches(paper, 'attention icml'), isFalse);
    });
  });

  test('보조 문구: 저자 · 연도 · 상태, 빈 값은 생략', () {
    expect(
      paperMeta(
        const Paper(
          id: 'x',
          title: 't',
          authors: 'Kim',
          year: 2025,
          status: PaperStatus.read,
        ),
      ),
      'Kim · 2025 · 읽음',
    );
    expect(paperMeta(const Paper(id: 'x', title: 't')), '읽을 것');
  });
}
