import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/select_chip.dart';
import '../../projects/data/project_repository.dart';
import '../../projects/domain/project.dart';
import '../data/task_repository.dart';
import '../domain/task.dart';
import '../domain/task_logic.dart';

/// 빠른 할 일 추가. 제목 → (프로젝트) → (마감) → 엔터.
Future<void> showQuickAddSheet(
  BuildContext context, {
  String? projectId,
  String? meetingId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) =>
        _QuickAddSheet(initialProjectId: projectId, meetingId: meetingId),
  );
}

class _QuickAddSheet extends ConsumerStatefulWidget {
  const _QuickAddSheet({this.initialProjectId, this.meetingId});

  final String? initialProjectId;
  final String? meetingId;

  @override
  ConsumerState<_QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<_QuickAddSheet> {
  final _title = TextEditingController();
  late String? _projectId = widget.initialProjectId;
  DateTime? _due;
  bool _dueInitialized = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate(DateTime today) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? today,
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 3),
    );
    if (picked != null) setState(() => _due = dateOnly(picked));
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final controller = ref.read(taskControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    // 낙관적으로 바로 닫고, 실패하면 스낵바.
    controller
        .create(
          Task(
            id: '',
            title: title,
            projectId: _projectId,
            meetingId: widget.meetingId,
            dueDate: _due,
          ),
        )
        .catchError((Object e) {
          messenger.showSnackBar(
            SnackBar(content: Text('추가하지 못했습니다. ${errorMessage(e)}')),
          );
        });
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(readNow(ref));
    if (!_dueInitialized) {
      _due = today;
      _dueInitialized = true;
    }
    final tomorrow = today.add(const Duration(days: 1));
    final friday = upcomingFriday(today);

    final projects = (ref.watch(allProjectsProvider).value ?? const <Project>[])
        .where((p) => !p.archived || p.id == _projectId)
        .toList();
    final byId = {for (final p in projects) p.id: p};
    final order = recentProjectIds(
      projectIds: projects.map((p) => p.id).toList(),
      tasks: ref.watch(tasksProvider).value ?? const [],
    );

    final isPreset = _due == today || _due == tomorrow || _due == friday.date;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _title,
                      autofocus: true,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        hintText: '할 일',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                      style: Theme.of(context).textTheme.bodyLarge,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _save(),
                    ),
                  ),
                  TextButton(
                    onPressed: _title.text.trim().isEmpty ? null : _save,
                    child: const Text('추가'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _ChipRow(
                children: [
                  SelectChip(
                    label: '기타',
                    selected: _projectId == null,
                    onTap: () => setState(() => _projectId = null),
                  ),
                  for (final id in order)
                    SelectChip(
                      label: byId[id]!.tag,
                      selected: _projectId == id,
                      onTap: () => setState(() => _projectId = id),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _ChipRow(
                children: [
                  SelectChip(
                    label: '오늘',
                    selected: _due == today,
                    onTap: () => setState(() => _due = today),
                  ),
                  SelectChip(
                    label: '내일',
                    selected: _due == tomorrow,
                    onTap: () => setState(() => _due = tomorrow),
                  ),
                  if (friday.date != today && friday.date != tomorrow)
                    SelectChip(
                      label: friday.nextWeek ? '다음 주 금요일' : '이번 주 금요일',
                      selected: _due == friday.date,
                      onTap: () => setState(() => _due = friday.date),
                    ),
                  SelectChip(
                    label: (_due != null && !isPreset)
                        ? formatShortDate(_due!)
                        : '날짜 선택',
                    selected: _due != null && !isPreset,
                    onTap: () => _pickDate(today),
                  ),
                  SelectChip(
                    label: '마감 없음',
                    selected: _due == null,
                    onTap: () => setState(() => _due = null),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 가로 스크롤되는 칩 한 줄.
class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final c in children)
            Padding(padding: const EdgeInsets.only(right: 8), child: c),
        ],
      ),
    );
  }
}
