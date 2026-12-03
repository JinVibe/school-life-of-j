/// 학회/저널 분야 (목록 보조 문구용).
enum VenueField {
  cs('컴퓨터'),
  eng('공학'),
  sci('자연과학'),
  med('의학·생명'),
  biz('경영·경제'),
  soc('사회과학'),
  edu('교육'),
  hum('어문·인문'),
  design('디자인');

  const VenueField(this.label);

  final String label;
}

/// 학회 또는 저널 하나.
class Venue {
  const Venue(this.acronym, this.name, this.field, {this.korean = false})
    : publisher = null;

  /// OpenAlex 처럼 분야 대신 출판사 정보만 있는 경우.
  const Venue.external(this.name, {this.publisher})
    : acronym = null,
      field = null,
      korean = false;

  final String? acronym;
  final String name;
  final VenueField? field;

  /// 국내 학회/학술지.
  final bool korean;

  /// 외부 검색 결과의 출판사.
  final String? publisher;

  /// 입력칸에 채울 값: 약어가 있으면 약어, 없으면 이름.
  String get value => acronym ?? name;

  /// 목록 보조 문구: "컴퓨터 · 국내", "Elsevier BV"
  String? get caption {
    if (field != null) {
      return korean ? '${field!.label} · 국내' : field!.label;
    }
    return publisher;
  }
}

String _norm(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[\s\-_:&().,/]+'), ' ').trim();

String _compact(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^0-9a-z가-힣]'), '');

/// 검색어와 얼마나 잘 맞는지. 작을수록 앞에. 안 맞으면 null.
///
/// 0: 약어가 검색어로 시작 (u → UIST, UbiComp)
/// 1: 이름이 검색어로 시작
/// 2: 이름의 어떤 단어가 검색어로 시작 (marketing → Journal of Marketing)
/// 3: 이름 어딘가에 들어 있음 (한글 부분 일치 포함)
int? venueMatchRank(Venue v, String query) {
  final q = _norm(query);
  if (q.isEmpty) return null;
  final qc = _compact(query);
  final acronym = v.acronym;
  if (acronym != null && qc.isNotEmpty && _compact(acronym).startsWith(qc)) {
    return 0;
  }
  final name = _norm(v.name);
  if (name.startsWith(q)) return 1;
  if (name.contains(' $q')) return 2;
  if (qc.isNotEmpty && _compact(v.name).contains(qc)) return 3;
  return null;
}

/// 내장 목록 검색. 잘 맞는 순, 같으면 약어가 짧은 순 → 이름순.
List<Venue> searchVenues(String query, List<Venue> catalog, {int limit = 8}) {
  final ranked = <(int, Venue)>[];
  for (final v in catalog) {
    final r = venueMatchRank(v, query);
    if (r != null) ranked.add((r, v));
  }
  ranked.sort((a, b) {
    final c = a.$1.compareTo(b.$1);
    if (c != 0) return c;
    final la = a.$2.acronym?.length ?? 99, lb = b.$2.acronym?.length ?? 99;
    if (la != lb) return la.compareTo(lb);
    return a.$2.name.compareTo(b.$2.name);
  });
  return [for (final r in ranked.take(limit)) r.$2];
}

/// 내장 결과 뒤에 외부 결과를 붙인다. 이름이 같은 건 한 번만.
List<Venue> mergeVenues(
  List<Venue> local,
  List<Venue> remote, {
  int limit = 12,
}) {
  final seen = {for (final v in local) _compact(v.name)};
  return [
    ...local,
    for (final v in remote)
      if (seen.add(_compact(v.name))) v,
  ].take(limit).toList();
}

/// OpenAlex `/autocomplete/sources` 응답 → 학회/저널 목록.
List<Venue> parseOpenAlexSources(Map<String, dynamic> json) {
  final results = json['results'];
  if (results is! List) return const [];
  return [
    for (final r in results)
      if (r is Map && r['display_name'] is String)
        Venue.external(
          (r['display_name'] as String).trim(),
          publisher: switch (r['hint']) {
            final String h
                when h.isNotEmpty && h != 'host organization unknown' =>
              h,
            _ => null,
          },
        ),
  ];
}
