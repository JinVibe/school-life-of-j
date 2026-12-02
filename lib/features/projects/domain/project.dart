enum ProjectStatus {
  idea('아이디어'),
  active('진행 중'),
  submitted('투고'),
  revision('수정 중'),
  accepted('게재 승인'),
  published('출판'),
  dropped('중단');

  const ProjectStatus(this.label);

  final String label;

  static ProjectStatus fromName(String? name) => ProjectStatus.values
      .firstWhere((s) => s.name == name, orElse: () => ProjectStatus.active);
}

/// projects 테이블 한 행.
class Project {
  const Project({
    required this.id,
    required this.title,
    this.shortName,
    this.myRole,
    this.venue,
    this.status = ProjectStatus.active,
    this.note,
    this.archived = false,
    this.sortOrder = 0,
    this.createdAt,
  });

  final String id;
  final String title;
  final String? shortName;
  final String? myRole;
  final String? venue;
  final ProjectStatus status;
  final String? note;
  final bool archived;
  final int sortOrder;
  final DateTime? createdAt;

  /// 홈/목록에 붙는 작은 태그. short_name 이 없으면 제목.
  String get tag {
    final s = shortName?.trim();
    return (s == null || s.isEmpty) ? title : s;
  }

  factory Project.fromJson(Map<String, dynamic> json) => Project(
    id: json['id'] as String,
    title: json['title'] as String,
    shortName: json['short_name'] as String?,
    myRole: json['my_role'] as String?,
    venue: json['venue'] as String?,
    status: ProjectStatus.fromName(json['status'] as String?),
    note: json['note'] as String?,
    archived: json['archived'] as bool? ?? false,
    sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    createdAt: json['created_at'] == null
        ? null
        : DateTime.parse(json['created_at'] as String),
  );

  /// insert/update 용. id, user_id, 타임스탬프는 DB에 맡긴다.
  Map<String, dynamic> toJson() => {
    'title': title,
    'short_name': shortName,
    'my_role': myRole,
    'venue': venue,
    'status': status.name,
    'note': note,
    'archived': archived,
    'sort_order': sortOrder,
  };

  Project copyWith({
    String? title,
    String? shortName,
    String? myRole,
    String? venue,
    ProjectStatus? status,
    String? note,
    bool? archived,
    int? sortOrder,
  }) => Project(
    id: id,
    title: title ?? this.title,
    shortName: shortName ?? this.shortName,
    myRole: myRole ?? this.myRole,
    venue: venue ?? this.venue,
    status: status ?? this.status,
    note: note ?? this.note,
    archived: archived ?? this.archived,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt,
  );
}

/// 목록 정렬: sort_order 오름차순, 같으면 최근 생성 순.
int compareProjects(Project a, Project b) {
  final byOrder = a.sortOrder.compareTo(b.sortOrder);
  if (byOrder != 0) return byOrder;
  final ac = a.createdAt, bc = b.createdAt;
  if (ac == null || bc == null) return a.title.compareTo(b.title);
  return bc.compareTo(ac);
}
