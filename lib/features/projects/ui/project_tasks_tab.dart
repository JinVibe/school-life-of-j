import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/widgets.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_logic.dart';
import '../../tasks/ui/quick_add_sheet.dart';
import '../../tasks/ui/task_row.dart';

/// 프로젝트 상세의 할 일 탭: 미완료(마감순) → 완료(접힘).
class ProjectTasksTab extends ConsumerStatefulWidget {
  const ProjectTasksTab({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<ProjectTasksTab> createState() => _ProjectTasksTabState();
}

class _ProjectTasksTabState extends ConsumerState<ProjectTasksTab> {
  bool _showDone = false;

  Future<void> _toggle(Task task, bool done) async {
    if (isLocalTask(task)) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(taskControllerProvider.notifier).setDone(task, done);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(readNow(ref));
    final tasks = ref.watch(tasksProvider);
    final textTheme = Theme.of(context).textTheme;

    return AsyncBody(
      value: tasks,
      data: (all) {
        final mine = all.where((t) => t.projectId == widget.projectId);
        final open = mine.where((t) => !t.isDone).toList()
          ..sort(compareOpenTasks);
        final done = mine.where((t) => t.isDone).toList()
          ..sort(compareDoneTasks);

        String? caption(Task t) {
          final due = t.dueDate;
          if (due == null) return null;
          final diff = daysBetween(today, due);
          if (!t.isDone && diff < 0) return '${-diff}일 지남';
          if (diff == 0) return '오늘';
          return formatShortDate(due);
        }

        Widget row(Task t) => TaskRow(
          key: ValueKey(t.id),
          task: t,
          caption: caption(t),
          captionIsAlert:
              !t.isDone &&
              t.dueDate != null &&
              daysBetween(today, t.dueDate!) < 0,
          onToggle: (v) => _toggle(t, v),
          onTap: isLocalTask(t) ? null : () => context.push('/tasks/${t.id}'),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () =>
                  showQuickAddSheet(context, projectId: widget.projectId),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                child: Text(
                  '할 일 추가',
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.point),
                ),
              ),
            ),
            if (open.isEmpty && done.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: CenteredMessage('아직 할 일이 없습니다.'),
              ),
            for (final t in open) row(t),
            if (done.isNotEmpty) ...[
              InkWell(
                onTap: () => setState(() => _showDone = !_showDone),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: Text(
                    _showDone ? '완료 접기' : '완료 ${done.length}개',
                    style: textTheme.bodySmall,
                  ),
                ),
              ),
              if (_showDone)
                for (final t in done) row(t),
            ],
          ],
        );
      },
    );
  }
}
