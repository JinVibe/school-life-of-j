import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_client.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/requirement.dart';

class RequirementRepository {
  RequirementRepository(this._client);

  final SupabaseClient _client;

  Stream<List<Requirement>> watchAll() => _client
      .from('requirements')
      .stream(primaryKey: ['id'])
      .map(
        (rows) =>
            rows.map(Requirement.fromJson).toList()..sort(compareRequirements),
      );

  Stream<List<RequirementLink>> watchLinks() => _client
      .from('requirement_projects')
      .stream(primaryKey: ['requirement_id', 'project_id'])
      .map((rows) => rows.map(RequirementLink.fromJson).toList());

  /// 새 요건을 만들고 id 를 돌려준다. user_id 는 DB 기본값(auth.uid()).
  Future<String> create(Requirement draft) async {
    final row = await _client
        .from('requirements')
        .insert(draft.toJson())
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> update(Requirement r) =>
      _client.from('requirements').update(r.toJson()).eq('id', r.id);

  Future<void> delete(String id) =>
      _client.from('requirements').delete().eq('id', id);

  /// 연결 프로젝트를 [projectIds] 로 맞춘다 (빠진 건 지우고 새 건 추가).
  Future<void> setLinks(
    String requirementId, {
    required Set<String> before,
    required Set<String> projectIds,
  }) async {
    final removed = before.difference(projectIds);
    final added = projectIds.difference(before);
    if (removed.isNotEmpty) {
      await _client
          .from('requirement_projects')
          .delete()
          .eq('requirement_id', requirementId)
          .inFilter('project_id', removed.toList());
    }
    if (added.isNotEmpty) {
      await _client.from('requirement_projects').insert([
        for (final p in added)
          {'requirement_id': requirementId, 'project_id': p},
      ]);
    }
  }
}

final requirementRepositoryProvider = Provider<RequirementRepository>(
  (ref) => RequirementRepository(ref.watch(supabaseClientProvider)),
);

final allRequirementsProvider = StreamProvider<List<Requirement>>((ref) async* {
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) {
    yield const [];
    return;
  }
  yield* ref.watch(requirementRepositoryProvider).watchAll();
});

final requirementLinksProvider = StreamProvider<List<RequirementLink>>((
  ref,
) async* {
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) {
    yield const [];
    return;
  }
  yield* ref.watch(requirementRepositoryProvider).watchLinks();
});

final requirementByIdProvider =
    Provider.family<AsyncValue<Requirement?>, String>((ref, id) {
      return ref.watch(allRequirementsProvider).whenData((list) {
        for (final r in list) {
          if (r.id == id) return r;
        }
        return null;
      });
    });
