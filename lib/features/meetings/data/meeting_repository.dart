import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_client.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/meeting.dart';

class MeetingRepository {
  MeetingRepository(this._client);

  final SupabaseClient _client;

  // ===== 반복 규칙 =====

  Stream<List<MeetingSeries>> watchSeries() => _client
      .from('meeting_series')
      .stream(primaryKey: ['id'])
      .map((rows) => rows.map(MeetingSeries.fromJson).toList());

  /// user_id 는 DB 기본값(auth.uid()).
  Future<String> createSeries(MeetingSeries draft) async {
    final row = await _client
        .from('meeting_series')
        .insert(draft.toJson())
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> updateSeries(MeetingSeries series) => _client
      .from('meeting_series')
      .update(series.toJson())
      .eq('id', series.id);

  /// 이미 기록된 회차(meetings 행)는 series_id 만 비워진 채 남는다.
  Future<void> deleteSeries(String id) =>
      _client.from('meeting_series').delete().eq('id', id);

  // ===== 회의 =====

  Stream<List<Meeting>> watchMeetings() => _client
      .from('meetings')
      .stream(primaryKey: ['id'])
      .map((rows) => rows.map(Meeting.fromJson).toList());

  /// 단발성 회의를 만들고 id 를 돌려준다.
  Future<String> createMeeting(Meeting draft) async {
    final row = await _client
        .from('meetings')
        .insert(draft.toJson())
        .select('id')
        .single();
    return row['id'] as String;
  }

  /// 반복 회차를 meetings 행으로 만든다(이미 있으면 그 행).
  /// unique(series_id, starts_at) 충돌은 무시해서, 다른 기기에서 먼저 만든
  /// 행의 회의록/장소를 덮어쓰지 않는다.
  Future<Meeting> materialize(MeetingSeries series, DateTime startsAt) async {
    final at = startsAt.toUtc().toIso8601String();
    await _client
        .from('meetings')
        .upsert(
          {
            'project_id': series.projectId,
            'series_id': series.id,
            'title': series.title,
            'starts_at': at,
            'duration_min': series.durationMin,
            'location': series.location,
          },
          onConflict: 'series_id,starts_at',
          ignoreDuplicates: true,
        );
    final row = await _client
        .from('meetings')
        .select()
        .eq('series_id', series.id)
        .eq('starts_at', at)
        .single();
    return Meeting.fromJson(row);
  }

  Future<void> updateMeeting(Meeting meeting) =>
      _client.from('meetings').update(meeting.toJson()).eq('id', meeting.id);

  /// 반복 회의의 한 회차만 삭제. 행을 지우면 그 자리에 회차가 다시 계산되므로
  /// 행은 "삭제됨(cancelled)" 표시로 남기고 회의록은 비운다.
  Future<void> deleteOccurrence(String id) => _client
      .from('meetings')
      .update({'cancelled': true, 'notes': null})
      .eq('id', id);

  /// 이 회의에서 나온 할 일은 meeting_id 만 비워진 채 남는다.
  Future<void> deleteMeeting(String id) =>
      _client.from('meetings').delete().eq('id', id);
}

final meetingRepositoryProvider = Provider<MeetingRepository>(
  (ref) => MeetingRepository(ref.watch(supabaseClientProvider)),
);

final allSeriesProvider = StreamProvider<List<MeetingSeries>>((ref) async* {
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) {
    yield const [];
    return;
  }
  yield* ref.watch(meetingRepositoryProvider).watchSeries();
});

final allMeetingsProvider = StreamProvider<List<Meeting>>((ref) async* {
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) {
    yield const [];
    return;
  }
  yield* ref.watch(meetingRepositoryProvider).watchMeetings();
});

final meetingByIdProvider = Provider.family<AsyncValue<Meeting?>, String>((
  ref,
  id,
) {
  return ref.watch(allMeetingsProvider).whenData((list) {
    for (final m in list) {
      if (m.id == id) return m;
    }
    return null;
  });
});

final seriesByIdProvider = Provider.family<AsyncValue<MeetingSeries?>, String>((
  ref,
  id,
) {
  return ref.watch(allSeriesProvider).whenData((list) {
    for (final s in list) {
      if (s.id == id) return s;
    }
    return null;
  });
});

/// 회의 + 반복 규칙을 한 번에. 둘 다 받아야 데이터로 본다.
final meetingDataProvider =
    Provider<
      AsyncValue<({List<Meeting> meetings, List<MeetingSeries> series})>
    >((ref) {
      final meetings = ref.watch(allMeetingsProvider);
      final series = ref.watch(allSeriesProvider);
      if (meetings.hasValue && series.hasValue) {
        return AsyncData((
          meetings: meetings.requireValue,
          series: series.requireValue,
        ));
      }
      if (meetings.hasError) {
        return AsyncError(meetings.error!, meetings.stackTrace!);
      }
      if (series.hasError) return AsyncError(series.error!, series.stackTrace!);
      return const AsyncLoading();
    });
