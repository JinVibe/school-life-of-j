import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_client.dart';

class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  bool get isSignedIn => _client.auth.currentSession != null;

  String? get email => _client.auth.currentUser?.email;

  Stream<AuthState> authStateChanges() => _client.auth.onAuthStateChange;

  Future<void> signIn({required String email, required String password}) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signOut() => _client.auth.signOut();
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(supabaseClientProvider)),
);

/// 로그인한 사용자 id (로그아웃이면 null).
/// 데이터 스트림 provider 들이 이걸 watch 해서, 계정이 바뀌면 다시 구독한다.
final authUserIdProvider = StreamProvider<String?>(
  (ref) => ref
      .watch(authRepositoryProvider)
      .authStateChanges()
      .map((s) => s.session?.user.id),
);
