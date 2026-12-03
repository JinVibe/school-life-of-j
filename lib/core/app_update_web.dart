import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

/// 서버에 올라가 있는 main.dart.js 의 ETag (배포할 때마다 바뀐다).
/// 캐시를 거치지 않고 서버에 직접 물어본다. 실패하면 null.
Future<String?> latestVersionTag() async {
  try {
    final uri = Uri.base.resolve('main.dart.js');
    final res = await http
        .head(uri, headers: {'Cache-Control': 'no-cache'})
        .timeout(const Duration(seconds: 5));
    if (res.statusCode != 200) return null;
    return res.headers['etag'] ?? res.headers['last-modified'];
  } catch (_) {
    return null;
  }
}

/// 페이지를 새로 불러온다. hash URL 이라 보던 화면 그대로 다시 열린다.
void reloadPage() => web.window.location.reload();
