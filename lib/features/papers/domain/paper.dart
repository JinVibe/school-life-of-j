import '../../../core/date_utils.dart';

enum PaperStatus {
  toRead('to_read', '읽을 것'),
  reading('reading', '읽는 중'),
  read('read', '읽음');

  const PaperStatus(this.db, this.label);

  /// DB enum 값.
  final String db;
  final String label;

  static PaperStatus fromDb(String? value) => PaperStatus.values.firstWhere(
    (s) => s.db == value,
    orElse: () => PaperStatus.toRead,
  );
}

/// papers 테이블 한 행. readOn 은 로컬 날짜.
class Paper {
  const Paper({
    required this.id,
    required this.title,
    this.projectId,
    this.authors,
    this.year,
    this.venue,
    this.url,
    this.status = PaperStatus.toRead,
    this.readOn,
    this.problem,
    this.method,
    this.result,
    this.myThoughts,
    this.createdAt,
  });

  final String id;
  final String title;
  final String? projectId;
  final String? authors;
  final int? year;
  final String? venue;
  final String? url;
  final PaperStatus status;
  final DateTime? readOn;

  // 요약 4칸
  final String? problem;
  final String? method;
  final String? result;
  final String? myThoughts;

  final DateTime? createdAt;

  factory Paper.fromJson(Map<String, dynamic> json) => Paper(
    id: json['id'] as String,
    title: json['title'] as String,
    projectId: json['project_id'] as String?,
    authors: json['authors'] as String?,
    year: (json['year'] as num?)?.toInt(),
    venue: json['venue'] as String?,
    url: json['url'] as String?,
    status: PaperStatus.fromDb(json['status'] as String?),
    readOn: json['read_on'] == null
        ? null
        : parseDbDate(json['read_on'] as String),
    problem: json['problem'] as String?,
    method: json['method'] as String?,
    result: json['result'] as String?,
    myThoughts: json['my_thoughts'] as String?,
    createdAt: json['created_at'] == null
        ? null
        : DateTime.parse(json['created_at'] as String),
  );

  /// insert/update 용. id, user_id, 타임스탬프는 DB에 맡긴다.
  Map<String, dynamic> toJson() => {
    'title': title,
    'project_id': projectId,
    'authors': authors,
    'year': year,
    'venue': venue,
    'url': url,
    'status': status.db,
    'read_on': readOn == null ? null : toDbDate(readOn!),
    'problem': problem,
    'method': method,
    'result': result,
    'my_thoughts': myThoughts,
  };

  /// 상태 변경. '읽음'으로 바꿀 때 읽은 날짜가 비어 있으면 오늘로 채운다.
  Paper withStatus(PaperStatus next, {required DateTime today}) => Paper(
    id: id,
    title: title,
    projectId: projectId,
    authors: authors,
    year: year,
    venue: venue,
    url: url,
    status: next,
    readOn: next == PaperStatus.read && readOn == null
        ? dateOnly(today)
        : readOn,
    problem: problem,
    method: method,
    result: result,
    myThoughts: myThoughts,
    createdAt: createdAt,
  );
}
