import 'package:flutter_test/flutter_test.dart';
import 'package:school_life/features/projects/domain/project.dart';

void main() {
  group('Project.fromJson / toJson', () {
    test('DB 행을 읽고, 쓰기용 맵에는 id/user_id/타임스탬프를 넣지 않는다', () {
      final p = Project.fromJson({
        'id': 'p1',
        'user_id': 'u1',
        'title': 'LLM 양자화 연구',
        'short_name': 'LLM양자화',
        'my_role': '1저자',
        'venue': 'NeurIPS',
        'status': 'submitted',
        'note': null,
        'archived': false,
        'sort_order': 2,
        'created_at': '2026-11-30T01:00:00+00:00',
        'updated_at': '2026-11-30T01:00:00+00:00',
      });

      expect(p.status, ProjectStatus.submitted);
      expect(p.sortOrder, 2);
      expect(p.tag, 'LLM양자화');

      final json = p.toJson();
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('user_id'), isFalse);
      expect(json.containsKey('created_at'), isFalse);
      expect(json['status'], 'submitted');
      expect(json['short_name'], 'LLM양자화');
    });

    test('알 수 없는 status 는 active 로, short_name 이 비면 태그는 제목', () {
      final p = Project.fromJson({
        'id': 'p2',
        'title': '기타 과제',
        'status': '??',
      });
      expect(p.status, ProjectStatus.active);
      expect(p.tag, '기타 과제');
      expect(
        Project.fromJson({'id': 'p3', 'title': '제목', 'short_name': '  '}).tag,
        '제목',
      );
    });
  });

  test('정렬: sort_order 오름차순, 같으면 최근 생성 순', () {
    Project make(String id, int order, String created) => Project(
      id: id,
      title: id,
      sortOrder: order,
      createdAt: DateTime.parse(created),
    );
    final list = [
      make('old', 0, '2026-01-01T00:00:00Z'),
      make('later', 1, '2026-12-01T00:00:00Z'),
      make('new', 0, '2026-06-01T00:00:00Z'),
    ]..sort(compareProjects);
    expect(list.map((p) => p.id), ['new', 'old', 'later']);
  });
}
