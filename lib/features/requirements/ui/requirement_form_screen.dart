import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/select_chip.dart';
import '../../../core/widgets.dart';
import '../../projects/data/project_repository.dart';
import '../data/requirement_repository.dart';
import '../domain/requirement.dart';

/// 졸업요건 추가/수정. [requirementId] 가 있으면 수정.
class RequirementFormScreen extends ConsumerWidget {
  const RequirementFormScreen({super.key, this.requirementId});

  final String? requirementId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = requirementId;
    if (id == null) return const _RequirementForm(initial: null, links: {});

    final requirement = ref.watch(requirementByIdProvider(id));
    final links = ref.watch(requirementLinksProvider);
    // 같은 key 라 스트림이 갱신돼도 입력 중인 값은 유지된다.
    return Scaffold(
      appBar: AppBar(),
      body: AsyncBody(
        value: requirement,
        data: (r) => r == null
            ? const CenteredMessage('요건을 찾을 수 없습니다.')
            : AsyncBody(
                value: links,
                data: (all) => _RequirementForm(
                  key: ValueKey(r.id),
                  initial: r,
                  links: {
                    for (final l in all)
                      if (l.requirementId == r.id) l.projectId,
                  },
                ),
              ),
      ),
    );
  }
}

class _RequirementForm extends ConsumerStatefulWidget {
  const _RequirementForm({
    super.key,
    required this.initial,
    required this.links,
  });

  final Requirement? initial;

  /// 처음 연결돼 있던 프로젝트.
  final Set<String> links;

  @override
  ConsumerState<_RequirementForm> createState() => _RequirementFormState();
}

class _RequirementFormState extends ConsumerState<_RequirementForm> {
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _target = TextEditingController(
    text: widget.initial?.target == null
        ? null
        : formatNumber(widget.initial!.target!),
  );
  late final _current = TextEditingController(
    text: widget.initial == null ? null : formatNumber(widget.initial!.current),
  );
  late final _unit = TextEditingController(text: widget.initial?.unit);
  late final _note = TextEditingController(text: widget.initial?.note);
  late RequirementKind _kind = widget.initial?.kind ?? RequirementKind.count;
  late DateTime? _due = widget.initial?.dueDate;
  late final Set<String> _projects = {...widget.links};
  bool _saving = false;

  bool get _isNew => widget.initial == null;

  @override
  void dispose() {
    for (final c in [_title, _target, _current, _unit, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _clean(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _pickDue() async {
    final today = dateOnly(readNow(ref));
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? today,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year + 8),
    );
    if (picked != null) setState(() => _due = dateOnly(picked));
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() => _saving = true);

    final base = widget.initial;
    final isCount = _kind == RequirementKind.count;
    final draft = Requirement(
      id: base?.id ?? '',
      title: title,
      kind: _kind,
      target: isCount ? double.tryParse(_target.text.trim()) : null,
      current: isCount ? double.tryParse(_current.text.trim()) ?? 0 : 0,
      unit: isCount ? _clean(_unit) : null,
      dueDate: _due,
      done: base?.done ?? false,
      note: _clean(_note),
      sortOrder: base?.sortOrder ?? 0,
      createdAt: base?.createdAt,
    );

    final repo = ref.read(requirementRepositoryProvider);
    try {
      final id = _isNew ? await repo.create(draft) : draft.id;
      if (!_isNew) await repo.update(draft);
      await repo.setLinks(
        id,
        before: widget.links,
        projectIds: isCount ? _projects : const {},
      );
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('요건을 삭제할까요?'),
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
    try {
      await ref.read(requirementRepositoryProvider).delete(widget.initial!.id);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final labelStyle = textTheme.bodySmall?.copyWith(
      color: AppColors.textTertiary,
    );
    final projects = (ref.watch(allProjectsProvider).value ?? const [])
        .where((p) => !p.archived || _projects.contains(p.id))
        .toList();
    final canSave = _title.text.trim().isNotEmpty && !_saving;
    final numberInput = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    const numberKeyboard = TextInputType.numberWithOptions(decimal: true);

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(text, style: labelStyle),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? '새 졸업요건' : '졸업요건 수정'),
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
              decoration: const InputDecoration(
                labelText: '이름',
                hintText: '예: 학점, 논문, 자격시험',
              ),
              onChanged: (_) => setState(() {}),
            ),
            label('형태'),
            Wrap(
              spacing: 8,
              children: [
                SelectChip(
                  label: '숫자 (학점, 편수)',
                  selected: _kind == RequirementKind.count,
                  onTap: () => setState(() => _kind = RequirementKind.count),
                ),
                SelectChip(
                  label: '체크 (통과 여부)',
                  selected: _kind == RequirementKind.check,
                  onTap: () => setState(() => _kind = RequirementKind.check),
                ),
              ],
            ),
            if (_kind == RequirementKind.count) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _current,
                      keyboardType: numberKeyboard,
                      inputFormatters: numberInput,
                      decoration: const InputDecoration(labelText: '현재'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _target,
                      keyboardType: numberKeyboard,
                      inputFormatters: numberInput,
                      decoration: const InputDecoration(labelText: '목표'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _unit,
                      decoration: const InputDecoration(
                        labelText: '단위',
                        hintText: '학점, 편',
                      ),
                    ),
                  ),
                ],
              ),
              label('연결 프로젝트'),
              Text(
                '게재 승인·출판 상태인 프로젝트는 자동으로 1씩 더해집니다.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              if (projects.isEmpty)
                Text('프로젝트가 없습니다.', style: labelStyle)
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in projects)
                      SelectChip(
                        label: p.tag,
                        selected: _projects.contains(p.id),
                        onTap: () => setState(() {
                          if (!_projects.remove(p.id)) _projects.add(p.id);
                        }),
                      ),
                  ],
                ),
            ],
            label('마감일'),
            Row(
              children: [
                InkWell(
                  onTap: _pickDue,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      _due == null ? '선택' : formatLongDate(_due!),
                      style: textTheme.bodyMedium?.copyWith(
                        color: _due == null
                            ? AppColors.textDisabled
                            : AppColors.text,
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
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              minLines: 1,
              maxLines: 5,
              decoration: const InputDecoration(labelText: '메모'),
            ),
            if (!_isNew) ...[
              const SizedBox(height: 40),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _delete,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textTertiary,
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('요건 삭제'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
