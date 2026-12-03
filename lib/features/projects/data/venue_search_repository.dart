import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../domain/venue.dart';

/// OpenAlex(공개 학술 DB)에서 학회/저널 이름 검색.
/// 검색어만 보내고 계정·개인 정보는 보내지 않는다.
class VenueSearchRepository {
  VenueSearchRepository(this._client);

  final http.Client _client;

  static const _timeout = Duration(seconds: 4);

  /// 실패하면(오프라인 등) 빈 목록. 입력 보조 기능이라 오류를 띄우지 않는다.
  Future<List<Venue>> search(String query) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final uri = Uri.https('api.openalex.org', '/autocomplete/sources', {
      'q': q,
    });
    try {
      final res = await _client.get(uri).timeout(_timeout);
      if (res.statusCode != 200) return const [];
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      if (body is! Map<String, dynamic>) return const [];
      return parseOpenAlexSources(body);
    } catch (_) {
      return const [];
    }
  }
}

final venueSearchRepositoryProvider = Provider<VenueSearchRepository>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return VenueSearchRepository(client);
});
