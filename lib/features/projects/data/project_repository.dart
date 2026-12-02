import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_client.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/project.dart';

class ProjectRepository {
  ProjectRepository(this._client);

  final SupabaseClient _client;

  /// 보관된 것까지 모두 구독한다(보관 해제 화면에서도 쓰기 때문).
  Stream<List<Project>> watchAll() => _client
      .from('projects')
      .stream(primaryKey: ['id'])
      .map(
        (rows) => rows.map(Project.fromJson).toList()..sort(compareProjects),
      );

  /// 새 프로젝트를 만들고 id 를 돌려준다. user_id 는 DB 기본값(auth.uid()).
  Future<String> create(Project draft) async {
    final row = await _client
        .from('projects')
        .insert(draft.toJson())
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> update(Project project) =>
      _client.from('projects').update(project.toJson()).eq('id', project.id);

  Future<void> setArchived(String id, {required bool archived}) =>
      _client.from('projects').update({'archived': archived}).eq('id', id);
}

final projectRepositoryProvider = Provider<ProjectRepository>(
  (ref) => ProjectRepository(ref.watch(supabaseClientProvider)),
);

final allProjectsProvider = StreamProvider<List<Project>>((ref) async* {
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) {
    yield const [];
    return;
  }
  yield* ref.watch(projectRepositoryProvider).watchAll();
});

final projectByIdProvider = Provider.family<AsyncValue<Project?>, String>((
  ref,
  id,
) {
  return ref.watch(allProjectsProvider).whenData((list) {
    for (final p in list) {
      if (p.id == id) return p;
    }
    return null;
  });
});
