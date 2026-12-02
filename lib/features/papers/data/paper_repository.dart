import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_client.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/paper.dart';
import '../domain/paper_logic.dart';

class PaperRepository {
  PaperRepository(this._client);

  final SupabaseClient _client;

  Stream<List<Paper>> watchAll() => _client
      .from('papers')
      .stream(primaryKey: ['id'])
      .map((rows) => rows.map(Paper.fromJson).toList()..sort(comparePapers));

  /// 제목만으로 새 논문을 만들고 id 를 돌려준다. user_id 는 DB 기본값.
  Future<String> create({required String title, String? projectId}) async {
    final row = await _client
        .from('papers')
        .insert({'title': title, 'project_id': projectId})
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> update(Paper paper) =>
      _client.from('papers').update(paper.toJson()).eq('id', paper.id);

  Future<void> delete(String id) =>
      _client.from('papers').delete().eq('id', id);
}

final paperRepositoryProvider = Provider<PaperRepository>(
  (ref) => PaperRepository(ref.watch(supabaseClientProvider)),
);

final allPapersProvider = StreamProvider<List<Paper>>((ref) async* {
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) {
    yield const [];
    return;
  }
  yield* ref.watch(paperRepositoryProvider).watchAll();
});

final paperByIdProvider = Provider.family<AsyncValue<Paper?>, String>((
  ref,
  id,
) {
  return ref.watch(allPapersProvider).whenData((list) {
    for (final p in list) {
      if (p.id == id) return p;
    }
    return null;
  });
});
