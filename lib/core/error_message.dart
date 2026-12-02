import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 예외를 사용자에게 보여줄 한국어 문구로 바꾼다.
String errorMessage(Object error) {
  if (error is AuthException) {
    final msg = error.message.toLowerCase();
    if (msg.contains('invalid login credentials')) {
      return '이메일 또는 비밀번호가 올바르지 않습니다.';
    }
    if (msg.contains('email not confirmed')) {
      return '이메일 인증이 완료되지 않은 계정입니다.';
    }
    return '로그인에 실패했습니다. (${error.message})';
  }
  final text = error.toString().toLowerCase();
  if (error is TimeoutException ||
      text.contains('socketexception') ||
      text.contains('failed to fetch') ||
      text.contains('clientexception') ||
      text.contains('network')) {
    return '네트워크에 연결할 수 없습니다. 연결 상태를 확인해 주세요.';
  }
  if (error is PostgrestException) {
    return '저장에 실패했습니다. (${error.message})';
  }
  return '문제가 발생했습니다. 잠시 후 다시 시도해 주세요.';
}

void showErrorSnackBar(BuildContext context, Object error) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(errorMessage(error))));
}
