import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_client.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/task.dart';

class TaskRepository {
  TaskRepository(this._client);

  final SupabaseClient _client;

  Stream<List<Task>> watchAll() => _client
      .from('tasks')
      .stream(primaryKey: ['id'])
      .map((rows) => rows.map(Task.fromJson).toList());

  /// 새 할 일을 만들고 id 를 돌려준다. user_id 는 DB 기본값(auth.uid()).
  Future<String> create(Task draft) async {
    final row = await _client
        .from('tasks')
        .insert(draft.toJson())
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> update(Task task) =>
      _client.from('tasks').update(task.toJson()).eq('id', task.id);

  Future<void> delete(String id) => _client.from('tasks').delete().eq('id', id);
}

final taskRepositoryProvider = Provider<TaskRepository>(
  (ref) => TaskRepository(ref.watch(supabaseClientProvider)),
);

/// 서버 상태 그대로의 스트림.
final _serverTasksProvider = StreamProvider<List<Task>>((ref) async* {
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) {
    yield const [];
    return;
  }
  yield* ref.watch(taskRepositoryProvider).watchAll();
});

/// 아직 서버 id 를 받지 못한 낙관적 할 일인지 (수정/체크 막기용).
bool isLocalTask(Task task) => task.id.startsWith(_localPrefix);

const _localPrefix = 'local-';

/// 낙관적 업데이트 한 건.
/// - task 가 null 이면 삭제 대기
/// - serverId 는 새로 만든 할 일이 서버에서 받은 id (임시 id 와 다름)
class PendingTaskChange {
  const PendingTaskChange(this.task, {this.settled = false, this.serverId});

  final Task? task;
  final bool settled;
  final String? serverId;
}

/// 화면에 쓰는 할 일 목록 = 서버 스트림 + 아직 반영 안 된 낙관적 변경.
final tasksProvider = Provider<AsyncValue<List<Task>>>((ref) {
  final server = ref.watch(_serverTasksProvider);
  final pending = ref.watch(taskControllerProvider);
  return server.whenData((list) => _applyPending(list, pending));
});

List<Task> _applyPending(
  List<Task> server,
  Map<String, PendingTaskChange> pending,
) {
  if (pending.isEmpty) return server;
  final serverIds = {for (final t in server) t.id};
  final result = <Task>[];
  for (final t in server) {
    final p = pending[t.id];
    if (p == null) {
      result.add(t);
    } else if (p.task != null) {
      result.add(p.task!);
    }
  }
  // 서버 행 중 이미 임시 행과 짝지어진 것 (같은 내용이 두 번 매칭되지 않게)
  final claimed = <String>{
    for (final p in pending.values)
      if (p.serverId != null) p.serverId!,
  };
  pending.forEach((id, p) {
    // 아직 서버에 없는 새 할 일 (서버에 실제 행이 생겼으면 그걸 쓴다)
    final created = p.task;
    if (created == null || !isLocalTask(created)) return;
    if (p.serverId != null && serverIds.contains(p.serverId)) return;
    // insert 응답보다 실시간 이벤트가 먼저 오면 id 를 아직 모른다.
    // 같은 내용의 새 서버 행이 있으면 그것으로 간주해 중복 표시를 막는다.
    final match = server.where(
      (s) =>
          !claimed.contains(s.id) &&
          !pending.containsKey(s.id) &&
          s.sameContent(created),
    );
    if (match.isNotEmpty) {
      claimed.add(match.first.id);
      return;
    }
    result.add(created);
  });
  return result;
}

class TaskController extends Notifier<Map<String, PendingTaskChange>> {
  var _tempSeq = 0;

  @override
  Map<String, PendingTaskChange> build() {
    ref.watch(authUserIdProvider); // 계정이 바뀌면 초기화
    ref.listen(_serverTasksProvider, (_, next) {
      final list = next.value;
      if (list != null) _dropReflected(list);
    });
    return const {};
  }

  TaskRepository get _repo => ref.read(taskRepositoryProvider);

  /// 서버 스트림에 이미 반영된 대기 항목을 지운다.
  void _dropReflected(List<Task> server) {
    if (state.isEmpty) return;
    final byId = {for (final t in server) t.id: t};
    final next = Map.of(state)
      ..removeWhere((id, p) {
        if (!p.settled) return false;
        if (p.serverId != null) return byId.containsKey(p.serverId);
        final s = byId[id];
        if (p.task == null) return s == null;
        return s != null && s.sameContent(p.task!);
      });
    if (next.length != state.length) state = next;
  }

  void _set(String id, PendingTaskChange p) => state = {...state, id: p};

  void _remove(String id) => state = Map.of(state)..remove(id);

  void _settle(String id, {String? serverId}) {
    final p = state[id];
    if (p == null) return;
    _set(id, PendingTaskChange(p.task, settled: true, serverId: serverId));
    // 스트림이 응답보다 먼저 도착했을 수도 있으니 한 번 확인.
    final server = ref.read(_serverTasksProvider).value;
    if (server != null) _dropReflected(server);
  }

  Future<void> create(Task draft) async {
    final tempId = '$_localPrefix${_tempSeq++}';
    _set(
      tempId,
      PendingTaskChange(
        Task(
          id: tempId,
          title: draft.title,
          projectId: draft.projectId,
          meetingId: draft.meetingId,
          detail: draft.detail,
          dueDate: draft.dueDate,
          dueTime: draft.dueTime,
          status: draft.status,
          priority: draft.priority,
          createdAt: DateTime.now().toUtc(),
        ),
      ),
    );
    try {
      final id = await _repo.create(draft);
      _settle(tempId, serverId: id);
    } catch (_) {
      _remove(tempId);
      rethrow;
    }
  }

  Future<void> update(Task task) async {
    final previous = state[task.id];
    _set(task.id, PendingTaskChange(task));
    try {
      await _repo.update(task);
      _settle(task.id);
    } catch (_) {
      previous == null ? _remove(task.id) : _set(task.id, previous);
      rethrow;
    }
  }

  Future<void> setDone(Task task, bool done) =>
      update(task.withDone(done, now: DateTime.now()));

  Future<void> delete(Task task) async {
    final previous = state[task.id];
    _set(task.id, const PendingTaskChange(null));
    try {
      await _repo.delete(task.id);
      _settle(task.id);
    } catch (_) {
      previous == null ? _remove(task.id) : _set(task.id, previous);
      rethrow;
    }
  }
}

final taskControllerProvider =
    NotifierProvider<TaskController, Map<String, PendingTaskChange>>(
      TaskController.new,
    );
