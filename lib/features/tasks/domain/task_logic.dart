import 'task.dart';

/// 미완료 할 일 정렬: 마감일 빠른 순(없으면 맨 뒤) → 마감 시각 → 중요 → 생성순.
int compareOpenTasks(Task a, Task b) {
  final ad = a.dueDate, bd = b.dueDate;
  if (ad != bd) {
    if (ad == null) return 1;
    if (bd == null) return -1;
    return ad.compareTo(bd);
  }
  final at = a.dueTime, bt = b.dueTime;
  if (at != bt) {
    if (at == null) return 1;
    if (bt == null) return -1;
    return at.compareTo(bt);
  }
  if (a.priority != b.priority) return b.priority.compareTo(a.priority);
  if (a.sortOrder != b.sortOrder) return a.sortOrder.compareTo(b.sortOrder);
  return _compareCreated(a, b);
}

/// 완료된 할 일 정렬: 최근 완료 순.
int compareDoneTasks(Task a, Task b) {
  final ac = a.completedAt, bc = b.completedAt;
  if (ac != null && bc != null && ac != bc) return bc.compareTo(ac);
  return _compareCreated(b, a);
}

int _compareCreated(Task a, Task b) {
  final ac = a.createdAt, bc = b.createdAt;
  if (ac == null || bc == null) return a.title.compareTo(b.title);
  return ac.compareTo(bc);
}

/// 빠른 추가의 프로젝트 칩 순서: 최근에 할 일을 만든 프로젝트부터,
/// 할 일이 없는 프로젝트는 원래 순서대로 뒤에.
List<String> recentProjectIds({
  required List<String> projectIds,
  required List<Task> tasks,
}) {
  final latest = <String, DateTime>{};
  for (final t in tasks) {
    final pid = t.projectId, created = t.createdAt;
    if (pid == null || created == null) continue;
    final prev = latest[pid];
    if (prev == null || created.isAfter(prev)) latest[pid] = created;
  }
  final indexed = projectIds.asMap().entries.toList()
    ..sort((a, b) {
      final la = latest[a.value], lb = latest[b.value];
      if (la != null && lb != null) return lb.compareTo(la);
      if (la != null) return -1;
      if (lb != null) return 1;
      return a.key.compareTo(b.key);
    });
  return [for (final e in indexed) e.value];
}

/// 프로젝트별 남은(미완료) 할 일 수.
Map<String, int> openTaskCounts(List<Task> tasks) {
  final counts = <String, int>{};
  for (final t in tasks) {
    final pid = t.projectId;
    if (pid == null || t.isDone) continue;
    counts[pid] = (counts[pid] ?? 0) + 1;
  }
  return counts;
}
