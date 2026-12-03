import 'package:flutter_test/flutter_test.dart';
import 'package:school_life/features/projects/data/venue_catalog.dart';
import 'package:school_life/features/projects/domain/venue.dart';

void main() {
  List<String> values(String q, {int limit = 8}) =>
      searchVenues(q, venueCatalog, limit: limit).map((v) => v.value).toList();

  group('내장 목록 검색', () {
    test('약어 앞글자만 쳐도 나온다 (u → UIST, UbiComp)', () {
      final r = values('u', limit: 50);
      expect(r, containsAll(['UIST', 'UbiComp', 'UMAP']));
    });

    test('대소문자 무시, 약어가 정확하면 맨 앞', () {
      expect(values('chi').first, 'CHI');
      expect(values('CHI').first, 'CHI');
      expect(values('uist').first, 'UIST');
    });

    test('약어 앞글자가 이름 부분 일치보다 앞선다', () {
      final r = values('neur', limit: 20);
      expect(r.first, 'NeurIPS');
      expect(r, contains('Neuron'));
    });

    test('이름의 단어로도 찾는다', () {
      expect(values('marketing'), contains('JM'));
      expect(values('journal of marketing').first, 'JM');
    });

    test('한글 이름은 부분 일치', () {
      expect(values('국어국문'), contains('국어국문학'));
      expect(values('HCI학회'), contains('한국HCI학회 논문지'));
    });

    test('특수문자·공백 무시 (chi play, CHIPLAY)', () {
      expect(values('chiplay'), contains('CHI PLAY'));
      expect(values('s&p'), contains('S&P'));
    });

    test('빈 검색어는 결과 없음, 개수 제한', () {
      expect(values('  '), isEmpty);
      expect(values('a', limit: 5).length, 5);
    });
  });

  test('내장 목록에 같은 이름이 두 번 들어가지 않는다', () {
    final names = venueCatalog.map((v) => v.name).toList();
    expect(names.toSet().length, names.length);
  });

  group('OpenAlex 결과', () {
    test('응답을 읽고, 출판사 모름은 비운다', () {
      final r = parseOpenAlexSources({
        'results': [
          {'display_name': 'Journal of Marketing', 'hint': 'SAGE Publishing'},
          {'display_name': ' U ', 'hint': 'host organization unknown'},
          {'hint': '이름 없음'},
        ],
      });
      expect(r.map((v) => v.name), ['Journal of Marketing', 'U']);
      expect(r.first.caption, 'SAGE Publishing');
      expect(r.last.caption, isNull);
      expect(r.first.value, 'Journal of Marketing');
    });

    test('형식이 다르면 빈 목록', () {
      expect(parseOpenAlexSources({'error': 'x'}), isEmpty);
    });

    test('내장 결과 뒤에 붙이고, 같은 이름은 한 번만', () {
      final local = searchVenues('journal of marketing', venueCatalog);
      final merged = mergeVenues(local, const [
        Venue.external('Journal of Marketing', publisher: 'SAGE'),
        Venue.external('European Journal of Marketing'),
      ]);
      expect(merged.where((v) => v.name == 'Journal of Marketing').length, 1);
      expect(merged.last.name, 'European Journal of Marketing');
    });
  });
}
