import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/error_message.dart';
import '../../../core/widgets.dart';
import '../data/project_repository.dart';
import '../domain/project.dart';

/// projectId 가 null 이면 새 프로젝트, 있으면 수정.
class ProjectFormScreen extends ConsumerWidget {
  const ProjectFormScreen({super.key, this.projectId});

  final String? projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = projectId;
    if (id == null) return const _ProjectForm(initial: null);

    final project = ref.watch(projectByIdProvider(id));
    // 같은 key 라 스트림이 갱신돼도 폼 상태(입력 중인 값)는 유지된다.
    return Scaffold(
      body: AsyncBody(
        value: project,
        data: (p) => p == null
            ? const CenteredMessage('프로젝트를 찾을 수 없습니다.')
            : _ProjectForm(key: ValueKey(p.id), initial: p),
      ),
    );
  }
}

class _ProjectForm extends ConsumerStatefulWidget {
  const _ProjectForm({super.key, required this.initial});

  final Project? initial;

  @override
  ConsumerState<_ProjectForm> createState() => _ProjectFormState();
}

class _ProjectFormState extends ConsumerState<_ProjectForm> {
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _shortName = TextEditingController(
    text: widget.initial?.shortName,
  );
  late final _role = TextEditingController(text: widget.initial?.myRole);
  late final _venue = TextEditingController(text: widget.initial?.venue);
  late final _note = TextEditingController(text: widget.initial?.note);
  late ProjectStatus _status = widget.initial?.status ?? ProjectStatus.active;
  bool _saving = false;

  bool get _isNew => widget.initial == null;

  @override
  void dispose() {
    for (final c in [_title, _shortName, _role, _venue, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _clean(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() => _saving = true);

    final base = widget.initial;
    final project = Project(
      id: base?.id ?? '',
      title: title,
      shortName: _clean(_shortName),
      myRole: _clean(_role),
      venue: _clean(_venue),
      status: _status,
      note: _clean(_note),
      archived: base?.archived ?? false,
      sortOrder: base?.sortOrder ?? 0,
      createdAt: base?.createdAt,
    );

    final repo = ref.read(projectRepositoryProvider);
    try {
      if (_isNew) {
        await repo.create(project);
      } else {
        await repo.update(project);
      }
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _title.text.trim().isNotEmpty && !_saving;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? '새 프로젝트' : '프로젝트 수정'),
        actions: [
          TextButton(
            onPressed: canSave ? _save : null,
            child: const Text('저장'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            TextField(
              controller: _title,
              autofocus: _isNew,
              decoration: const InputDecoration(labelText: '제목'),
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _shortName,
              decoration: const InputDecoration(
                labelText: '짧은 이름',
                hintText: '홈 화면 태그용 (예: LLM양자화)',
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _role,
              decoration: const InputDecoration(
                labelText: '역할',
                hintText: '1저자, 공저자, 교신 등',
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _venue,
              decoration: const InputDecoration(labelText: '목표 학회/저널'),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 24),
            Text(
              '상태',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in ProjectStatus.values)
                  _StatusChip(
                    label: s.label,
                    selected: s == _status,
                    onTap: () => setState(() => _status = s),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: '메모'),
              minLines: 1,
              maxLines: 6,
            ),
          ],
        ),
      ),
    );
  }
}

/// 테두리만 있는 선택 칩. 선택되면 포인트 색 테두리/글자.
class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.point : AppColors.divider,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 14,
            color: selected ? AppColors.point : AppColors.textSecondary,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
