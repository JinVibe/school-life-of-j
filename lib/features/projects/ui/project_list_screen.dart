import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/error_message.dart';
import '../../../core/widgets.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../auth/data/auth_repository.dart';
import '../../deadlines/data/deadline_repository.dart';
import '../../deadlines/domain/deadline.dart';
import '../../home/domain/meeting_schedule.dart';
import '../../meetings/data/meeting_repository.dart';
import '../../papers/data/paper_repository.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task_logic.dart';
import '../data/project_repository.dart';
import '../domain/project.dart';

class ProjectListScreen extends ConsumerStatefulWidget {
  const ProjectListScreen({super.key});

  @override
  ConsumerState<ProjectListScreen> createState() => _ProjectListScreenState();
}

class _ProjectListScreenState extends ConsumerState<ProjectListScreen> {
  bool _showArchived = false;

  Future<void> _signOut() async {
    try {
      await ref.read(authRepositoryProvider).signOut();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(allProjectsProvider);
    final openCounts = openTaskCounts(
      ref.watch(tasksProvider).value ?? const [],
    );
    final now = readNow(ref);
    final md = ref.watch(meetingDataProvider).value;
    DateTime? nextMeeting(String projectId) {
      if (md == null) return null;
      final next = upcomingMeetings(
        now: now,
        meetings: md.meetings.where((m) => m.projectId == projectId).toList(),
        series: md.series.where((s) => s.projectId == projectId).toList(),
      );
      return next.isEmpty ? null : next.first.startsAt;
    }

    final deadlines = ref.watch(allDeadlinesProvider).value ?? const [];
    // 지나지 않은 미완료 마감 중 가장 가까운 것: "D-12 NeurIPS"
    String? nearestDeadline(String projectId) {
      final open =
          deadlines
              .where(
                (d) =>
                    d.projectId == projectId && !d.done && d.dueAt.isAfter(now),
              )
              .toList()
            ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
      if (open.isEmpty) return null;
      final d = open.first;
      return '${dDayLabel(dDays(now, d.dueAt))} ${d.title}';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('프로젝트'),
        actions: [
          IconButton(
            tooltip: '프로젝트 추가',
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/projects/new'),
          ),
          PopupMenuButton<String>(
            tooltip: '더보기',
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              if (v == 'logout') _signOut();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'logout', child: Text('로그아웃')),
            ],
          ),
        ],
      ),
      body: AsyncBody(
        value: projects,
        data: (all) {
          final active = all.where((p) => !p.archived).toList();
          final archived = all.where((p) => p.archived).toList();
          return ListView(
            children: [
              const _PapersEntry(),
              const Divider(),
              if (active.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: CenteredMessage(
                    '진행 중인 프로젝트가 없습니다.\n참여 중인 논문이나 과제를 추가해 보세요.',
                    action: TextButton(
                      onPressed: () => context.push('/projects/new'),
                      child: const Text('프로젝트 추가'),
                    ),
                  ),
                ),
              for (final p in active) ...[
                _ProjectRow(
                  project: p,
                  openTasks: openCounts[p.id] ?? 0,
                  nextMeeting: nextMeeting(p.id),
                  deadline: nearestDeadline(p.id),
                ),
                const Divider(indent: 20, endIndent: 20),
              ],
              if (archived.isNotEmpty) ...[
                InkWell(
                  onTap: () => setState(() => _showArchived = !_showArchived),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                    child: Text(
                      _showArchived
                          ? '보관된 프로젝트 접기'
                          : '보관된 프로젝트 ${archived.length}개',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                if (_showArchived)
                  for (final p in archived) ...[
                    _ProjectRow(
                      project: p,
                      openTasks: openCounts[p.id] ?? 0,
                      dimmed: true,
                    ),
                    const Divider(indent: 20, endIndent: 20),
                  ],
              ],
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({
    required this.project,
    required this.openTasks,
    this.nextMeeting,
    this.deadline,
    this.dimmed = false,
  });

  final Project project;
  final int openTasks;
  final DateTime? nextMeeting;

  /// 가장 가까운 외부 마감 ("D-12 NeurIPS").
  final String? deadline;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final meta = [
      project.status.label,
      if (project.venue?.trim().isNotEmpty ?? false) project.venue!.trim(),
      if (project.myRole?.trim().isNotEmpty ?? false) project.myRole!.trim(),
      if (openTasks > 0) '남은 할 일 $openTasks',
      if (nextMeeting != null) '다음 회의 ${formatShortDate(nextMeeting!)}',
      ?deadline,
    ].join(' · ');

    return InkWell(
      onTap: () => context.push('/projects/${project.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              project.title,
              style: textTheme.titleSmall?.copyWith(
                fontSize: 16,
                color: dimmed ? AppColors.textTertiary : AppColors.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(meta, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// 목록 맨 위 "읽은 논문" 진입 행.
class _PapersEntry extends ConsumerWidget {
  const _PapersEntry();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(allPapersProvider).value?.length;
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: () => context.push('/papers'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '읽은 논문',
                style: textTheme.titleSmall?.copyWith(fontSize: 16),
              ),
            ),
            if (count != null && count > 0)
              Text('$count편', style: textTheme.bodySmall),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AppColors.textDisabled,
            ),
          ],
        ),
      ),
    );
  }
}
