import 'paper.dart';

const _statusOrder = {
  PaperStatus.reading: 0,
  PaperStatus.toRead: 1,
  PaperStatus.read: 2,
};

/// 목록 정렬: 읽는 중 → 읽을 것 → 읽음.
/// 읽음은 읽은 날짜 최신순(없으면 뒤), 나머지는 최근 추가 순.
int comparePapers(Paper a, Paper b) {
  final byStatus = _statusOrder[a.status]!.compareTo(_statusOrder[b.status]!);
  if (byStatus != 0) return byStatus;
  if (a.status == PaperStatus.read && a.readOn != b.readOn) {
    if (a.readOn == null) return 1;
    if (b.readOn == null) return -1;
    return b.readOn!.compareTo(a.readOn!);
  }
  final ac = a.createdAt, bc = b.createdAt;
  if (ac == null || bc == null) return a.title.compareTo(b.title);
  return bc.compareTo(ac);
}

/// 검색: 공백으로 나눈 모든 단어가 제목/저자/학회 중 어딘가에 들어 있으면 일치.
/// 대소문자 무시.
bool paperMatches(Paper p, String query) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final haystack = [
    p.title,
    p.authors ?? '',
    p.venue ?? '',
  ].join(' ').toLowerCase();
  return words.every(haystack.contains);
}

/// 목록 행의 회색 보조 문구: "저자 · 연도 · 상태".
String paperMeta(Paper p) {
  final authors = p.authors?.trim();
  return [
    if (authors != null && authors.isNotEmpty) authors,
    if (p.year != null) '${p.year}',
    p.status.label,
  ].join(' · ');
}
