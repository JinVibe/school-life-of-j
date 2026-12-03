import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/widgets.dart';
import '../../projects/data/project_repository.dart';
import '../data/requirement_repository.dart';
import '../domain/requirement.dart';

/// 졸업요건 탭. count 형은 진행 바, check 형은 체크박스.
class RequirementsScreen extends ConsumerStatefulWidget {
  const RequirementsScreen({super.key});

  @override
  ConsumerState<RequirementsScreen> createState() => _RequirementsScreenState();
}

class _RequirementsScreenState extends ConsumerState<RequirementsScreen> {
  /// 낙관적 체크 상태: 서버 값이 따라오면 지운다.
  final _checking = <String, bool>{};

  Future<void> _toggle(Requirement r, bool done) async {
    setState(() => _checking[r.id] = done);
    try {
      await ref
          .read(requirementRepositoryProvider)
          .update(r.copyWith(done: done));
    } catch (e) {
      if (!mounted) return;
      setState(() => _checking.remove(r.id));
      showErrorSnackBar(context, e);
    }
  }

  Future<void> _editValue(Requirement r, int linked) async {
    final value = await showDialog<double>(
      context: context,
      builder: (_) => _ValueDialog(requirement: r, linked: linked),
    );
    if (value == null || value == r.current) return;
    try {
      await ref
          .read(requirementRepositoryProvider)
          .update(r.copyWith(current: value));
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final requirements = ref.watch(allRequirementsProvider);
    final counts = linkedAcceptedCounts(
      links: ref.watch(requirementLinksProvider).value ?? const [],
      projects: ref.watch(allProjectsProvider).value ?? const [],
    );
    final today = dateOnly(readNow(ref));

    return Scaffold(
      appBar: AppBar(
        title: const Text('졸업요건'),
        actions: [
          IconButton(
            tooltip: '요건 추가',
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/requirements/new'),
          ),
        ],
      ),
      body: AsyncBody(
        value: requirements,
        data: (list) {
          // 서버 값이 따라온 낙관적 상태는 정리한다.
          for (final r in list) {
            if (_checking[r.id] == r.done) _checking.remove(r.id);
          }
          if (list.isEmpty) {
            return CenteredMessage(
              '졸업요건을 직접 입력해 두면\n홈에서 한 줄로 확인할 수 있습니다.\n예: 전공 학점, 1저자 논문, 자격시험',
              action: TextButton(
                onPressed: () => context.push('/requirements/new'),
                child: const Text('요건 추가'),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 96),
            children: [
              for (final r in list) ...[
                switch (r.kind) {
                  RequirementKind.count => _CountRow(
                    progress: RequirementProgress(r, linked: counts[r.id] ?? 0),
                    today: today,
                    onEditValue: () => _editValue(r, counts[r.id] ?? 0),
                  ),
                  RequirementKind.check => _CheckRow(
                    requirement: r,
                    done: _checking[r.id] ?? r.done,
                    today: today,
                    onToggle: (v) => _toggle(r, v),
                  ),
                },
                const Divider(indent: 20, endIndent: 20),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// 마감일 문구. 지났고 미완료면 빨간색.
Widget? _dueText(
  BuildContext context,
  DateTime? due,
  DateTime today, {
  required bool complete,
}) {
  if (due == null) return null;
  final overdue = !complete && due.isBefore(today);
  return Text(
    '${formatShortDate(due)}까지',
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: overdue ? AppColors.overdue : AppColors.textTertiary,
    ),
  );
}

class _CountRow extends StatelessWidget {
  const _CountRow({
    required this.progress,
    required this.today,
    required this.onEditValue,
  });

  final RequirementProgress progress;
  final DateTime today;
  final VoidCallback onEditValue;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final r = progress.requirement;
    final unit = r.unit?.trim().isEmpty ?? true ? '' : ' ${r.unit!.trim()}';
    final target = r.target == null ? '' : ' / ${formatNumber(r.target!)}';
    final due = _dueText(
      context,
      r.dueDate,
      today,
      complete: progress.complete,
    );

    return InkWell(
      onTap: () => context.push('/requirements/${r.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(r.title, style: textTheme.bodyLarge)),
                // 값만 따로 탭해서 수정.
                InkWell(
                  onTap: onEditValue,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: formatNumber(progress.value),
                            style: textTheme.titleSmall?.copyWith(
                              color: progress.complete
                                  ? AppColors.point
                                  : AppColors.text,
                            ),
                          ),
                          TextSpan(
                            text: '$target$unit',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (progress.ratio != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: progress.ratio,
                    minHeight: 3,
                    color: AppColors.point,
                    backgroundColor: AppColors.fill,
                  ),
                ),
              ),
            if (progress.linked > 0 || due != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    if (progress.linked > 0)
                      Text(
                        '연결 프로젝트 ${progress.linked}개 포함',
                        style: textTheme.bodySmall,
                      ),
                    if (progress.linked > 0 && due != null)
                      Text(' · ', style: textTheme.bodySmall),
                    ?due,
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.requirement,
    required this.done,
    required this.today,
    required this.onToggle,
  });

  final Requirement requirement;
  final bool done;
  final DateTime today;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final due = _dueText(context, requirement.dueDate, today, complete: done);
    return InkWell(
      onTap: () => context.push('/requirements/${requirement.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 20, 4),
        child: Row(
          children: [
            Checkbox(value: done, onChanged: (v) => onToggle(v ?? false)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      requirement.title,
                      style: textTheme.bodyLarge?.copyWith(
                        color: done ? AppColors.textTertiary : AppColors.text,
                      ),
                    ),
                    if (due != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: due,
                      ),
                  ],
                ),
              ),
            ),
            Text(done ? '완료' : '미완료', style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// count 형 값 수정. 연결 프로젝트 수는 자동이라 직접 입력분만 고친다.
class _ValueDialog extends StatefulWidget {
  const _ValueDialog({required this.requirement, required this.linked});

  final Requirement requirement;
  final int linked;

  @override
  State<_ValueDialog> createState() => _ValueDialogState();
}

class _ValueDialogState extends State<_ValueDialog> {
  late final _value = TextEditingController(
    text: formatNumber(widget.requirement.current),
  );

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _submit() {
    final v = double.tryParse(_value.text.trim());
    if (v == null || v < 0) return;
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.requirement.unit?.trim();
    return AlertDialog(
      title: Text(widget.requirement.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _value,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            decoration: InputDecoration(
              labelText: widget.linked > 0 ? '직접 입력분' : '현재',
              suffixText: unit?.isEmpty ?? true ? null : unit,
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (widget.linked > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '연결 프로젝트 ${widget.linked}개는 자동으로 더해집니다.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(foregroundColor: AppColors.textTertiary),
          child: const Text('취소'),
        ),
        TextButton(onPressed: _submit, child: const Text('저장')),
      ],
    );
  }
}
