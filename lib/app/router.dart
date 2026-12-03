import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/data/auth_repository.dart';
import '../features/auth/ui/login_screen.dart';
import '../features/calendar/ui/calendar_screen.dart';
import '../features/deadlines/ui/deadline_form_screen.dart';
import '../features/home/ui/home_screen.dart';
import '../features/meetings/domain/meeting.dart';
import '../features/meetings/ui/meeting_detail_screen.dart';
import '../features/meetings/ui/meeting_form_screen.dart';
import '../features/papers/ui/paper_detail_screen.dart';
import '../features/papers/ui/paper_list_screen.dart';
import '../features/projects/ui/project_detail_screen.dart';
import '../features/projects/ui/project_form_screen.dart';
import '../features/projects/ui/project_list_screen.dart';
import '../features/requirements/ui/requirement_form_screen.dart';
import '../features/requirements/ui/requirements_screen.dart';
import '../features/tasks/ui/task_edit_screen.dart';
import 'shell.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// 로그인 상태가 바뀌면 redirect 를 다시 평가하게 한다.
class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

// 정적 호스팅이라 기본값인 hash URL 전략을 그대로 쓴다 (usePathUrlStrategy 호출 금지).
final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final refresh = _StreamListenable(auth.authStateChanges());
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final atLogin = state.matchedLocation == '/login';
      if (!auth.isSignedIn) return atLogin ? null : '/login';
      if (atLogin) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/tasks/:id',
        builder: (_, state) =>
            TaskEditScreen(taskId: state.pathParameters['id']!),
      ),
      // 'new', 'series/:id' 가 ':id' 보다 먼저 매칭되도록 순서를 지킨다.
      GoRoute(
        path: '/meetings/new',
        builder: (_, state) =>
            MeetingFormScreen(projectId: state.uri.queryParameters['project']),
      ),
      GoRoute(
        path: '/meetings/series/:id',
        builder: (_, state) =>
            MeetingFormScreen(seriesId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/meetings/:id',
        builder: (_, state) => MeetingDetailScreen(
          meetingId: state.pathParameters['id']!,
          initial: state.extra is Meeting ? state.extra! as Meeting : null,
        ),
      ),
      GoRoute(
        path: '/deadlines/new',
        builder: (_, state) =>
            DeadlineFormScreen(projectId: state.uri.queryParameters['project']),
      ),
      GoRoute(
        path: '/deadlines/:id',
        builder: (_, state) =>
            DeadlineFormScreen(deadlineId: state.pathParameters['id']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/projects',
                builder: (_, _) => const ProjectListScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootKey,
                    builder: (_, _) => const ProjectFormScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (_, state) => ProjectDetailScreen(
                      projectId: state.pathParameters['id']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootKey,
                        builder: (_, state) => ProjectFormScreen(
                          projectId: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: '/papers',
                builder: (_, _) => const PaperListScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) =>
                        PaperDetailScreen(paperId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calendar',
                builder: (_, _) => const CalendarScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/requirements',
                builder: (_, _) => const RequirementsScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootKey,
                    builder: (_, _) => const RequirementFormScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootKey,
                    builder: (_, state) => RequirementFormScreen(
                      requirementId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
