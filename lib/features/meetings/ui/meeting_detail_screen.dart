import 'dart:async';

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
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_logic.dart';
import '../../tasks/ui/quick_add_sheet.dart';
import '../../tasks/ui/task_row.dart';
import '../data/meeting_repository.dart';
import '../domain/meeting.dart';

/// 회의 상세. 제목/장소/회의록(단발성 회의는 날짜·시간도)이 자동 저장된다.
class MeetingDetailScreen extends ConsumerWidget {
  const MeetingDetailScreen({super.key, required this.meetingId, this.initial});

  final String meetingId;

  /// 방금 만든 회차처럼 스트림에 아직 안 들어왔을 수 있는 행.
  final Meeting? initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meeting = ref.watch(meetingByIdProvider(meetingId));
    final fallback = initial?.id == meetingId ? initial : null;
    final current = meeting.value ?? fallback;
    if (current != null) {
      // 같은 key 라 스트림이 갱신돼도 입력 중인 내용은 유지된다.
      return _MeetingEditor(key: ValueKey(current.id), meeting: current);
    }
    return Scaffold(
      appBar: AppBar(),
      body: AsyncBody(
        value: meeting,
        data: (_) => const CenteredMessage('회의를 찾을 수 없습니다.'),
      ),
    );
  }
}

enum _SaveState { saved, dirty, saving, failed }

class _MeetingEditor extends ConsumerStatefulWidget {
  const _MeetingEditor({super.key, required this.meeting});

  /// 최신 서버 값(또는 막 만든 값).
  final Meeting meeting;

  @override
  ConsumerState<_MeetingEditor> createState() => _MeetingEditorState();
}

class _MeetingEditorState extends ConsumerState<_MeetingEditor> {
  static const _debounce = Duration(milliseconds: 800);
  static const _durations = [30, 60, 90, 120];

  late final MeetingRepository _repo = ref.read(meetingRepositoryProvider);

  late final _title = TextEditingController(text: widget.meeting.title);
  late final _location = TextEditingController(text: widget.meeting.location);
  late final _notes = TextEditingController(text: widget.meeting.notes);
  late DateTime _startsAt = widget.meeting.startsAt;
  late int _duration = widget.meeting.durationMin;

  Timer? _timer;
  var _saveState = _SaveState.saved;
  var _deleted = false;

  bool get _isSeries => widget.meeting.seriesId != null;

  @override
  void dispose() {
    _timer?.cancel();
    // 화면을 나갈 때 저장 안 된 내용이 있으면 마지막으로 저장.
    final unsaved =
        _saveState == _SaveState.dirty || _saveState == _SaveState.failed;
    if (unsaved && !_deleted) {
      final m = _current();
      if (m != null) _repo.updateMeeting(m).ignore();
    }
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// 지금 입력값으로 만든 회의. 제목이 비어 있으면 저장하지 않는다(null).
  /// 취소 여부 등 입력칸이 없는 값은 최신 서버 값을 따른다.
  Meeting? _current() {
    final title = _title.text.trim();
    if (title.isEmpty) return null;
    final location = _location.text.trim();
    return widget.meeting.copyWith(
      title: title,
      startsAt: _startsAt,
      durationMin: _duration,
      location: () => location.isEmpty ? null : location,
      // 회의록은 줄바꿈/공백을 그대로 보존하고, 완전히 빈 칸만 null.
      notes: () => _notes.text.trim().isEmpty ? null : _notes.text,
    );
  }

  void _changed() {
    setState(() => _saveState = _SaveState.dirty);
    _timer?.cancel();
    _timer = Timer(_debounce, _save);
  }

  Future<void> _save() async {
    final m = _current();
    if (m == null || !mounted) return;
    setState(() => _saveState = _SaveState.saving);
    try {
      await _repo.updateMeeting(m);
      // 저장 중에 또 고쳤으면 dirty 를 유지한다.
      if (mounted && _saveState == _SaveState.saving) {
        setState(() => _saveState = _SaveState.saved);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saveState = _SaveState.failed);
      showErrorSnackBar(context, e);
    }
  }

  Future<void> _pickDate() async {
    final today = dateOnly(readNow(ref));
    final picked = await showDatePicker(
      context: context,
      initialDate: _startsAt,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year + 3),
    );
    if (picked == null) return;
    _startsAt = DateTime(
      picked.year,
      picked.month,
      picked.day,
      _startsAt.hour,
      _startsAt.minute,
    );
    _changed();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startsAt),
    );
    if (picked == null) return;
    _startsAt = DateTime(
      _startsAt.year,
      _startsAt.month,
      _startsAt.day,
      picked.hour,
      picked.minute,
    );
    _changed();
  }

  Future<void> _setCancelled(bool cancelled) async {
    try {
      await _repo.setCancelled(widget.meeting.id, cancelled: cancelled);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(cancelled ? '이 회차를 취소했습니다.' : '취소를 되돌렸습니다.')),
      );
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('회의를 삭제할까요?'),
        content: const Text('회의록도 함께 삭제됩니다. 이 회의에서 나온 할 일은 남습니다.'),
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
    _timer?.cancel();
    try {
      await _repo.deleteMeeting(widget.meeting.id);
      _deleted = true;
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  String get _saveLabel => switch (_saveState) {
    _SaveState.saved => '저장됨',
    _SaveState.dirty || _SaveState.saving => '저장 중',
    _SaveState.failed => '저장 실패',
  };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final meeting = widget.meeting;
    final series = meeting.seriesId == null
        ? null
        : ref.watch(seriesByIdProvider(meeting.seriesId!)).value;
    final project = meeting.projectId == null
        ? null
        : ref.watch(projectByIdProvider(meeting.projectId!)).value;
    final meta = [
      if (project != null) project.tag,
      if (series != null) series.ruleLabel,
    ].join(' · ');
    final end = _startsAt.add(Duration(minutes: _duration));
    final durations = {..._durations, _duration}.toList()..sort();

    return Scaffold(
      appBar: AppBar(
        actions: [
          Center(
            child: Text(
              _title.text.trim().isEmpty ? '제목을 입력하세요' : _saveLabel,
              style: textTheme.labelSmall,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: '더보기',
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              switch (v) {
                case 'cancel':
                  _setCancelled(true);
                case 'restore':
                  _setCancelled(false);
                case 'series':
                  context.push('/meetings/series/${meeting.seriesId}');
                case 'delete':
                  _delete();
              }
            },
            itemBuilder: (_) => [
              if (_isSeries) ...[
                PopupMenuItem(
                  value: meeting.cancelled ? 'restore' : 'cancel',
                  child: Text(meeting.cancelled ? '취소 되돌리기' : '이 회차 취소'),
                ),
                if (series != null)
                  const PopupMenuItem(value: 'series', child: Text('반복 설정 수정')),
              ] else
                const PopupMenuItem(value: 'delete', child: Text('삭제')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 48),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (meeting.cancelled)
                    Text('취소된 회차', style: textTheme.labelSmall),
                  TextField(
                    controller: _title,
                    onChanged: (_) => _changed(),
                    minLines: 1,
                    maxLines: 3,
                    style: textTheme.titleLarge?.copyWith(
                      decoration: meeting.cancelled
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                    decoration: const InputDecoration(
                      hintText: '제목',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                  if (meta.isNotEmpty) Text(meta, style: textTheme.bodySmall),
                  const SizedBox(height: 12),
                  _InfoRow(
                    label: '날짜',
                    value: formatLongDate(_startsAt),
                    onTap: _isSeries ? null : _pickDate,
                  ),
                  _InfoRow(
                    label: '시간',
                    value:
                        '${formatTime(_startsAt)} ~ ${formatTime(end)}'
                        ' (${formatDuration(_duration)})',
                    onTap: _isSeries ? null : _pickTime,
                  ),
                  if (!_isSeries)
                    Padding(
                      padding: const EdgeInsets.only(left: 80, top: 4),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final d in durations)
                            SelectChip(
                              label: formatDuration(d),
                              selected: d == _duration,
                              onTap: () {
                                _duration = d;
                                _changed();
                              },
                            ),
                        ],
                      ),
                    ),
                  TextField(
                    controller: _location,
                    onChanged: (_) => _changed(),
                    decoration: const InputDecoration(labelText: '장소'),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    '회의록',
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                  TextField(
                    controller: _notes,
                    onChanged: (_) => _changed(),
                    minLines: 6,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    style: textTheme.bodyMedium?.copyWith(height: 1.6),
                    decoration: const InputDecoration(
                      hintText: '논의한 내용, 결정한 것, 다음까지 할 것',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.only(top: 6),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            _MeetingTasks(meeting: meeting),
          ],
        ),
      ),
    );
  }
}

/// 하단 "이 회의에서 나온 할 일".
class _MeetingTasks extends ConsumerWidget {
  const _MeetingTasks({required this.meeting});

  final Meeting meeting;

  Future<void> _toggle(BuildContext context, WidgetRef ref, Task t, bool v) {
    if (isLocalTask(t)) return Future.value();
    final messenger = ScaffoldMessenger.of(context);
    return ref.read(taskControllerProvider.notifier).setDone(t, v).catchError((
      Object e,
    ) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = dateOnly(readNow(ref));
    final textTheme = Theme.of(context).textTheme;
    final all = ref.watch(tasksProvider).value ?? const <Task>[];
    final mine = all.where((t) => t.meetingId == meeting.id);
    final tasks = [
      ...mine.where((t) => !t.isDone).toList()..sort(compareOpenTasks),
      ...mine.where((t) => t.isDone).toList()..sort(compareDoneTasks),
    ];

    String? caption(Task t) {
      final due = t.dueDate;
      if (due == null) return null;
      final diff = daysBetween(today, due);
      if (!t.isDone && diff < 0) return '${-diff}일 지남';
      if (diff == 0) return '오늘';
      return formatShortDate(due);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('이 회의에서 나온 할 일'),
        for (final t in tasks)
          TaskRow(
            key: ValueKey(t.id),
            task: t,
            caption: caption(t),
            captionIsAlert:
                !t.isDone &&
                t.dueDate != null &&
                daysBetween(today, t.dueDate!) < 0,
            onToggle: (v) => _toggle(context, ref, t, v),
            onTap: isLocalTask(t) ? null : () => context.push('/tasks/${t.id}'),
          ),
        InkWell(
          onTap: () => showQuickAddSheet(
            context,
            projectId: meeting.projectId,
            meetingId: meeting.id,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            child: Text(
              '할 일 추가',
              style: textTheme.bodyMedium?.copyWith(color: AppColors.point),
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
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
      ),
    );
  }
}
