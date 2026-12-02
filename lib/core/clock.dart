import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 화면용 "지금". 1분마다 갱신되어 자정이 지나면 홈 분류가 바뀐다.
/// 순수 로직에는 이 값을 인자로 넘긴다.
final nowProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now());
});

/// 값이 아직 없으면 현재 시각.
DateTime readNow(WidgetRef ref) =>
    ref.watch(nowProvider).value ?? DateTime.now();
