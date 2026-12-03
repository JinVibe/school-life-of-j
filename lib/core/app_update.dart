import 'package:flutter/widgets.dart';

import 'app_update_stub.dart'
    if (dart.library.js_interop) 'app_update_web.dart'
    as platform;

/// 배포 버전 표시값이 바뀌었는지. 둘 중 하나라도 모르면 바뀌지 않은 것으로 본다.
bool isNewVersion(String? loaded, String? latest) =>
    loaded != null && latest != null && loaded != latest;

/// 앱이 백그라운드에서 돌아올 때 새 버전이 배포됐으면 페이지를 새로고침한다.
///
/// PWA 는 화면을 백그라운드에 둔 채 이어서 보여 주는 경우가 많아,
/// 새로 배포해도 앱을 완전히 닫기 전까지 옛 버전이 남는다.
/// 웹이 아닌 빌드에서는 아무것도 하지 않는다.
class AppUpdateWatcher extends StatefulWidget {
  const AppUpdateWatcher({super.key, required this.child});

  final Widget child;

  @override
  State<AppUpdateWatcher> createState() => _AppUpdateWatcherState();
}

class _AppUpdateWatcherState extends State<AppUpdateWatcher>
    with WidgetsBindingObserver {
  /// 너무 자주 확인하지 않는다.
  static const _minInterval = Duration(seconds: 30);

  String? _loaded;
  DateTime? _lastCheck;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 지금 실행 중인 버전의 표시값을 기억해 둔다.
    platform.latestVersionTag().then((tag) => _loaded = tag);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final now = DateTime.now();
    if (_checking ||
        (_lastCheck != null && now.difference(_lastCheck!) < _minInterval)) {
      return;
    }
    _checking = true;
    _lastCheck = now;
    try {
      final latest = await platform.latestVersionTag();
      if (_loaded == null) {
        _loaded = latest;
      } else if (isNewVersion(_loaded, latest)) {
        platform.reloadPage();
      }
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
