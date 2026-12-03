import '../../../core/date_utils.dart';
import '../../projects/domain/project.dart';

enum RequirementKind {
  count('숫자'),
  check('체크');

  const RequirementKind(this.label);

  final String label;

  static RequirementKind fromName(String? name) => RequirementKind.values
      .firstWhere((k) => k.name == name, orElse: () => RequirementKind.check);
}

/// requirements 한 행.
class Requirement {
  const Requirement({
    required this.id,
    required this.title,
    required this.kind,
    this.target,
    this.current = 0,
    this.unit,
    this.dueDate,
    this.done = false,
    this.note,
    this.sortOrder = 0,
    this.createdAt,
  });

  final String id;
  final String title;
  final RequirementKind kind;

  /// count 일 때 목표치.
  final double? target;

  /// count 일 때 직접 입력한 값.
  final double current;
  final String? unit;
  final DateTime? dueDate;

  /// check 일 때 사용.
  final bool done;
  final String? note;
  final int sortOrder;
  final DateTime? createdAt;

  factory Requirement.fromJson(Map<String, dynamic> json) => Requirement(
    id: json['id'] as String,
    title: json['title'] as String,
    kind: RequirementKind.fromName(json['kind'] as String?),
    target: _num(json['target']),
    current: _num(json['current']) ?? 0,
    unit: json['unit'] as String?,
    dueDate: json['due_date'] == null
        ? null
        : parseDbDate(json['due_date'] as String),
    done: json['done'] as bool? ?? false,
    note: json['note'] as String?,
    sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    createdAt: json['created_at'] == null
        ? null
        : DateTime.parse(json['created_at'] as String),
  );

  /// insert/update 용. id, user_id, 타임스탬프는 DB에 맡긴다.
  Map<String, dynamic> toJson() => {
    'title': title,
    'kind': kind.name,
    'target': target,
    'current': current,
    'unit': unit,
    'due_date': dueDate == null ? null : toDbDate(dueDate!),
    'done': done,
    'note': note,
    'sort_order': sortOrder,
  };

  Requirement copyWith({double? current, bool? done}) => Requirement(
    id: id,
    title: title,
    kind: kind,
    target: target,
    current: current ?? this.current,
    unit: unit,
    dueDate: dueDate,
    done: done ?? this.done,
    note: note,
    sortOrder: sortOrder,
    createdAt: createdAt,
  );
}

/// numeric 은 숫자 또는 문자열로 올 수 있다.
double? _num(Object? v) => switch (v) {
  null => null,
  num n => n.toDouble(),
  String s => double.tryParse(s),
  _ => null,
};

/// requirement_projects 한 행.
class RequirementLink {
  const RequirementLink(this.requirementId, this.projectId);

  final String requirementId;
  final String projectId;

  factory RequirementLink.fromJson(Map<String, dynamic> json) =>
      RequirementLink(
        json['requirement_id'] as String,
        json['project_id'] as String,
      );
}

/// 18.0 → "18", 18.5 → "18.5"
String formatNumber(double v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

/// sort_order 오름차순, 같으면 먼저 만든 순.
int compareRequirements(Requirement a, Requirement b) {
  final c = a.sortOrder.compareTo(b.sortOrder);
  if (c != 0) return c;
  final ac = a.createdAt, bc = b.createdAt;
  if (ac == null || bc == null) return a.title.compareTo(b.title);
  return ac.compareTo(bc);
}

/// 요건별로 연결된 프로젝트 중 accepted/published 인 개수.
Map<String, int> linkedAcceptedCounts({
  required List<RequirementLink> links,
  required List<Project> projects,
}) {
  final accepted = {
    for (final p in projects)
      if (p.status == ProjectStatus.accepted ||
          p.status == ProjectStatus.published)
        p.id,
  };
  final result = <String, int>{};
  for (final l in links) {
    if (accepted.contains(l.projectId)) {
      result[l.requirementId] = (result[l.requirementId] ?? 0) + 1;
    }
  }
  return result;
}

/// 요건 하나의 진행 상황.
class RequirementProgress {
  const RequirementProgress(this.requirement, {this.linked = 0});

  final Requirement requirement;

  /// 연결 프로젝트에서 자동으로 센 값.
  final int linked;

  /// count: 직접 입력 + 연결 프로젝트.
  double get value => requirement.current + linked;

  bool get complete => switch (requirement.kind) {
    RequirementKind.count =>
      requirement.target != null && value >= requirement.target!,
    RequirementKind.check => requirement.done,
  };

  /// 0~1, count 이고 목표가 있을 때만.
  double? get ratio {
    final t = requirement.target;
    if (requirement.kind != RequirementKind.count || t == null || t <= 0) {
      return null;
    }
    return (value / t).clamp(0, 1).toDouble();
  }

  /// 홈 한 줄 요약의 한 조각: "학점 18/24", "자격시험 미완료"
  String get summary {
    final r = requirement;
    switch (r.kind) {
      case RequirementKind.count:
        final t = r.target;
        final v = formatNumber(value);
        return t == null ? '${r.title} $v' : '${r.title} $v/${formatNumber(t)}';
      case RequirementKind.check:
        return '${r.title} ${r.done ? '완료' : '미완료'}';
    }
  }
}
