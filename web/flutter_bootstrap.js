{{flutter_js}}
{{flutter_build_config}}

// Flutter 의 서비스 워커는 deprecated 되었고(flutter/flutter#156910),
// 업데이트 후 옛 버전이 캐시에 남지 않도록 서비스 워커를 등록하지 않는다.
// 새 버전은 호스팅의 HTTP 캐시 검증(ETag)으로 바로 반영된다.
_flutter.loader.load();
