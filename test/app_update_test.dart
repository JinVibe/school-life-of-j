import 'package:flutter_test/flutter_test.dart';
import 'package:school_life/core/app_update.dart';

void main() {
  test('버전 표시값이 달라졌을 때만 새 버전', () {
    expect(isNewVersion('"a"', '"b"'), isTrue);
    expect(isNewVersion('"a"', '"a"'), isFalse);
    // 오프라인 등으로 모르면 새로고침하지 않는다.
    expect(isNewVersion(null, '"b"'), isFalse);
    expect(isNewVersion('"a"', null), isFalse);
  });
}
