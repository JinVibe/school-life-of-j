import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/error_message.dart';
import '../../../core/widgets.dart';
import '../data/project_repository.dart';
import '../domain/project.dart';
import 'project_tasks_tab.dart';

class ProjectDetailScreen extends ConsumerWidget {
  const ProjectDetailScreen({super.key, required this.projectId});

  final String projectId;

  Future<void> _toggleArchive(
    BuildContext context,
    WidgetRef ref,
    Project project,
  ) async {
    final archiving = !project.archived;
    final messenger = ScaffoldMessenger.of(context);
    if (archiving) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('프로젝트를 보관할까요?'),
          content: const Text('목록에서 숨겨지고, 보관된 프로젝트에서 다시 꺼낼 수 있습니다.'),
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
              child: const Text('보관'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    try {
      await ref
          .read(projectRepositoryProvider)
          .setArchived(project.id, archived: archiving);
      if (!context.mounted) return;
      if (archiving) {
        context.pop();
        messenger.showSnackBar(const SnackBar(content: Text('프로젝트를 보관했습니다.')));
      }
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = ref.watch(projectByIdProvider(projectId));
    final current = project.value;

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (current != null)
            PopupMenuButton<String>(
              tooltip: '더보기',
              icon: const Icon(Icons.more_vert),
              onSelected: (v) {
                switch (v) {
                  case 'edit':
                    context.push('/projects/${current.id}/edit');
                  case 'archive':
                    _toggleArchive(context, ref, current);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('수정')),
                PopupMenuItem(
                  value: 'archive',
                  child: Text(current.archived ? '보관 해제' : '보관'),
                ),
              ],
            ),
        ],
      ),
      body: AsyncBody(
        value: project,
        data: (p) => p == null
            ? const CenteredMessage('프로젝트를 찾을 수 없습니다.')
            : _ProjectBody(project: p),
      ),
    );
  }
}

enum _Tab {
  tasks('할 일'),
  meetings('회의'),
  deadlines('마감');

  const _Tab(this.label);

  final String label;
}

class _ProjectBody extends StatefulWidget {
  const _ProjectBody({required this.project});

  final Project project;

  @override
  State<_ProjectBody> createState() => _ProjectBodyState();
}

class _ProjectBodyState extends State<_ProjectBody> {
  var _tab = _Tab.tasks;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        _ProjectHeader(project: widget.project),
        _TabBar(selected: _tab, onSelect: (t) => setState(() => _tab = t)),
        ...switch (_tab) {
          _Tab.tasks => [ProjectTasksTab(projectId: widget.project.id)],
          // 회의는 Phase 3, 외부 마감은 Phase 4 에서 채운다.
          _Tab.meetings || _Tab.deadlines => [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: CenteredMessage('준비 중입니다.'),
            ),
          ],
        },
      ],
    );
  }
}

/// 밑줄형 세그먼트 탭.
class _TabBar extends StatelessWidget {
  const _TabBar({required this.selected, required this.onSelect});

  final _Tab selected;
  final ValueChanged<_Tab> onSelect;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.divider, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          for (final t in _Tab.values)
            InkWell(
              onTap: () => onSelect(t),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: t == selected
                          ? AppColors.text
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Text(
                  t.label,
                  style: textTheme.titleSmall?.copyWith(
                    color: t == selected
                        ? AppColors.text
                        : AppColors.textTertiary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProjectHeader extends StatelessWidget {
  const _ProjectHeader({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    String orDash(String? v) =>
        (v == null || v.trim().isEmpty) ? '-' : v.trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (project.archived)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('보관됨', style: textTheme.labelSmall),
            ),
          Text(project.title, style: textTheme.titleLarge),
          if (project.shortName?.trim().isNotEmpty ?? false) ...[
            const SizedBox(height: 4),
            Text(project.shortName!.trim(), style: textTheme.bodySmall),
          ],
          const SizedBox(height: 20),
          _InfoRow(label: '역할', value: orDash(project.myRole)),
          _InfoRow(label: '목표 학회', value: orDash(project.venue)),
          _InfoRow(label: '상태', value: project.status.label),
          if (project.note?.trim().isNotEmpty ?? false) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
            Text(
              project.note!.trim(),
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ),
          Expanded(child: Text(value, style: textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
