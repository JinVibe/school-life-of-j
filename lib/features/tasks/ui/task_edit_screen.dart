import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/select_chip.dart';
import '../../../core/widgets.dart';
import '../../projects/data/project_repository.dart';
import '../data/task_repository.dart';
import '../domain/task.dart';

/// 할 일 수정 / 삭제.
class TaskEditScreen extends ConsumerWidget {
  const TaskEditScreen({super.key, required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(tasksProvider).whenData((list) {
      for (final t in list) {
        if (t.id == taskId) return t;
      }
      return null;
    });
    return Scaffold(
      body: AsyncBody(
        value: task,
        data: (t) => t == null
            ? const CenteredMessage('할 일을 찾을 수 없습니다.')
            : _TaskForm(key: ValueKey(t.id), initial: t),
      ),
    );
  }
}

class _TaskForm extends ConsumerStatefulWidget {
  const _TaskForm({super.key, required this.initial});

  final Task initial;

  @override
  ConsumerState<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<_TaskForm> {
  late final _title = TextEditingController(text: widget.initial.title);
  late final _detail = TextEditingController(text: widget.initial.detail);
  late String? _projectId = widget.initial.projectId;
  late DateTime? _due = widget.initial.dueDate;

  @override
  void dispose() {
    _title.dispose();
    _detail.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = dateOnly(readNow(ref));
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? today,
      firstDate: DateTime(today.year - 2),
      lastDate: DateTime(today.year + 3),
    );
    if (picked != null) setState(() => _due = dateOnly(picked));
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final detail = _detail.text.trim();
    final t = widget.initial;
    final updated = Task(
      id: t.id,
      title: title,
      projectId: _projectId,
      meetingId: t.meetingId,
      detail: detail.isEmpty ? null : detail,
      dueDate: _due,
      dueTime: t.dueTime,
      status: t.status,
      priority: t.priority,
      completedAt: t.completedAt,
      sortOrder: t.sortOrder,
      createdAt: t.createdAt,
    );
    final messenger = ScaffoldMessenger.of(context);
    ref.read(taskControllerProvider.notifier).update(updated).catchError((
      Object e,
    ) {
      messenger.showSnackBar(
        SnackBar(content: Text('저장하지 못했습니다. ${errorMessage(e)}')),
      );
    });
    context.pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('할 일을 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textTertiary,
            ),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    ref.read(taskControllerProvider.notifier).delete(widget.initial).catchError(
      (Object e) {
        messenger.showSnackBar(
          SnackBar(content: Text('삭제하지 못했습니다. ${errorMessage(e)}')),
        );
      },
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final projects = (ref.watch(allProjectsProvider).value ?? const [])
        .where((p) => !p.archived || p.id == _projectId)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('할 일'),
        actions: [
          TextButton(
            onPressed: _title.text.trim().isEmpty ? null : _save,
            child: const Text('저장'),
          ),
          PopupMenuButton<String>(
            tooltip: '더보기',
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              if (v == 'delete') _delete();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'delete', child: Text('삭제')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: '제목'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 24),
            Text('프로젝트', style: textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SelectChip(
                  label: '기타',
                  selected: _projectId == null,
                  onTap: () => setState(() => _projectId = null),
                ),
                for (final p in projects)
                  SelectChip(
                    label: p.tag,
                    selected: _projectId == p.id,
                    onTap: () => setState(() => _projectId = p.id),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Text('마감', style: textTheme.bodySmall),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _due == null ? '마감 없음' : formatShortDate(_due!),
                        style: textTheme.bodyLarge?.copyWith(
                          color: _due == null
                              ? AppColors.textDisabled
                              : AppColors.text,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_due != null)
                  TextButton(
                    onPressed: () => setState(() => _due = null),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textTertiary,
                    ),
                    child: const Text('지우기'),
                  ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 16),
            TextField(
              controller: _detail,
              decoration: const InputDecoration(labelText: '메모'),
              minLines: 1,
              maxLines: 8,
            ),
          ],
        ),
      ),
    );
  }
}
