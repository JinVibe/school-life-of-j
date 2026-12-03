import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_client.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/deadline.dart';

class DeadlineRepository {
  DeadlineRepository(this._client);

  final SupabaseClient _client;

  Stream<List<Deadline>> watchAll() => _client
      .from('deadlines')
      .stream(primaryKey: ['id'])
      .map(
        (rows) => rows.map(Deadline.fromJson).toList()..sort(compareDeadlines),
      );

  /// user_id 는 DB 기본값(auth.uid()).
  Future<void> create(Deadline draft) =>
      _client.from('deadlines').insert(draft.toJson());

  Future<void> update(Deadline deadline) =>
      _client.from('deadlines').update(deadline.toJson()).eq('id', deadline.id);

  Future<void> setDone(String id, {required bool done}) =>
      _client.from('deadlines').update({'done': done}).eq('id', id);

  Future<void> delete(String id) =>
      _client.from('deadlines').delete().eq('id', id);
}

final deadlineRepositoryProvider = Provider<DeadlineRepository>(
  (ref) => DeadlineRepository(ref.watch(supabaseClientProvider)),
);

final allDeadlinesProvider = StreamProvider<List<Deadline>>((ref) async* {
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) {
    yield const [];
    return;
  }
  yield* ref.watch(deadlineRepositoryProvider).watchAll();
});

final deadlineByIdProvider = Provider.family<AsyncValue<Deadline?>, String>((
  ref,
  id,
) {
  return ref.watch(allDeadlinesProvider).whenData((list) {
    for (final d in list) {
      if (d.id == id) return d;
    }
    return null;
  });
});
