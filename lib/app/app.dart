import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme.dart';

const _locale = Locale('ko', 'KR');

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: '연구 일정',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: _locale,
      supportedLocales: const [_locale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => _maxWidth(child),
    );
  }
}

/// 넓은 화면에서는 최대 640px 로 가운데 정렬.
Widget _maxWidth(Widget? child) => ColoredBox(
  color: AppColors.background,
  child: Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppTheme.maxContentWidth),
      child: child,
    ),
  ),
);

/// env.json 없이 실행했을 때 안내 화면.
class MissingEnvApp extends StatelessWidget {
  const MissingEnvApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Supabase 설정이 없습니다.\n'
              '--dart-define-from-file=env.json 옵션으로 실행해 주세요.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
