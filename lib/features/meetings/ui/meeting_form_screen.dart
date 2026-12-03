import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/select_chip.dart';
import '../../../core/widgets.dart';
import '../../home/domain/meeting_schedule.dart';
import '../../projects/data/project_repository.dart';
import '../data/meeting_repository.dart';
import '../domain/meeting.dart';

/// 회의 추가(한 번 / 반복) 또는 반복 회의 규칙 수정.
/// [seriesId] 가 있으면 그 규칙을 수정한다.
class MeetingFormScreen extends ConsumerWidget {
  const MeetingFormScreen({super.key, this.projectId, this.seriesId});

  /// 새로 만들 때 미리 고를 프로젝트.
  final String? projectId;
  final String? seriesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = seriesId;
    if (id == null) return _MeetingForm(projectId: projectId, initial: null);

    final series = ref.watch(seriesByIdProvider(id));
    // 같은 key 라 스트림이 갱신돼도 입력 중인 값은 유지된다.
    return Scaffold(
      appBar: AppBar(),
      body: AsyncBody(
        value: series,
        data: (s) => s == null
            ? const CenteredMessage('반복 회의를 찾을 수 없습니다.')
            : _MeetingForm(key: ValueKey(s.id), initial: s),
      ),
    );
  }
}

class _MeetingForm extends ConsumerStatefulWidget {
  const _MeetingForm({super.key, this.projectId, required this.initial});

  final String? projectId;
  final MeetingSeries? initial;

  @override
  ConsumerState<_MeetingForm> createState() => _MeetingFormState();
}

class _MeetingFormState extends ConsumerState<_MeetingForm> {
  static const _durations = [30, 60, 90, 120];
  static const _intervals = [1, 2, 3, 4];

  late final _title = TextEditingController(text: widget.initial?.title);
  late final _location = TextEditingController(text: widget.initial?.location);
  late String? _projectId = widget.initial?.projectId ?? widget.projectId;

  /// 새로 만들 때만 고른다. 수정은 항상 반복.
  late bool _repeat = widget.initial != null;

  /// 한 번: 날짜 / 반복: 시작일
  late DateTime _date;
  late int _weekday;
  late int _interval = widget.initial?.intervalWeeks ?? 1;
  late DateTime? _endsOn = widget.initial?.endsOn;
  late int _startMinutes;
  late int _duration = widget.initial?.durationMin ?? 60;
  bool _saving = false;

  bool get _isNew => widget.initial == null;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final s = widget.initial;
    _date = s?.startsOn ?? dateOnly(now);
    _weekday = s?.weekday ?? now.weekday;
    // 새 회의 기본 시각: 다음 정각.
    _startMinutes = s?.startMinutes ?? ((now.hour + 1) % 24) * 60;
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool end}) async {
    final today = dateOnly(readNow(ref));
    final picked = await showDatePicker(
      context: context,
      initialDate: end ? (_endsOn ?? _date) : _date,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year + 3),
    );
    if (picked == null) return;
    setState(() {
      if (end) {
        _endsOn = dateOnly(picked);
      } else {
        _date = dateOnly(picked);
        // 한 번짜리는 고른 날의 요일, 반복은 요일을 따로 고른다.
        if (!_repeat) _weekday = _date.weekday;
      }
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _startMinutes ~/ 60,
        minute: _startMinutes % 60,
      ),
    );
    if (picked != null) {
      setState(() => _startMinutes = picked.hour * 60 + picked.minute);
    }
  }

  String? _clean(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty || _saving) return;
    if (_repeat && _endsOn != null && _endsOn!.isBefore(_date)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('종료일이 시작일보다 빠릅니다.')));
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(meetingRepositoryProvider);
    try {
      if (_repeat) {
        final series = MeetingSeries(
          id: widget.initial?.id ?? '',
          projectId: _projectId,
          title: title,
          weekday: _weekday,
          startMinutes: _startMinutes,
          durationMin: _duration,
          intervalWeeks: _interval,
          startsOn: _date,
          endsOn: _endsOn,
          location: _clean(_location),
          active: widget.initial?.active ?? true,
        );
        if (_isNew) {
          await repo.createSeries(series);
        } else {
          await repo.updateSeries(series);
          // 미리 열어 둔 앞으로의 회차도 새 요일·시각으로 옮긴다.
          final moves = rescheduleForRule(
            series: series,
            meetings: ref.read(allMeetingsProvider).value ?? const [],
            now: readNow(ref),
          );
          for (final m in moves) {
            await repo.updateMeeting(m);
          }
        }
        if (mounted) context.pop();
      } else {
        final draft = Meeting(
          id: '',
          projectId: _projectId,
          title: title,
          startsAt: DateTime(
            _date.year,
            _date.month,
            _date.day,
            _startMinutes ~/ 60,
            _startMinutes % 60,
          ),
          durationMin: _duration,
          location: _clean(_location),
        );
        final id = await repo.createMeeting(draft);
        // 만든 회의로 바로 이동해서 회의록을 쓸 수 있게 한다.
        if (mounted) {
          context.pushReplacement('/meetings/$id', extra: _withId(draft, id));
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  Meeting _withId(Meeting m, String id) => Meeting(
    id: id,
    projectId: m.projectId,
    title: m.title,
    startsAt: m.startsAt,
    durationMin: m.durationMin,
    location: m.location,
  );

  Future<void> _deleteSeries() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('반복 회의를 삭제할까요?'),
        content: const Text('앞으로의 회차가 사라집니다. 회의록을 남긴 지난 회의는 그대로 남습니다.'),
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
      await ref
          .read(meetingRepositoryProvider)
          .deleteSeries(widget.initial!.id);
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
        .where((p) => !p.archived || p.id == _projectId)
        .toList();
    final durations = {..._durations, _duration}.toList()..sort();
    final intervals = {..._intervals, _interval}.toList()..sort();
    final canSave = _title.text.trim().isNotEmpty && !_saving;

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(text, style: labelStyle),
    );

    Widget chips(List<Widget> children) =>
        Wrap(spacing: 8, runSpacing: 8, children: children);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? '새 회의' : '반복 회의 수정'),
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
                labelText: '제목',
                hintText: '예: 랩미팅, 교수님 면담',
              ),
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
            ),
            label('프로젝트'),
            chips([
              SelectChip(
                label: '없음',
                selected: _projectId == null,
                onTap: () => setState(() => _projectId = null),
              ),
              for (final p in projects)
                SelectChip(
                  label: p.tag,
                  selected: _projectId == p.id,
                  onTap: () => setState(() => _projectId = p.id),
                ),
            ]),
            if (_isNew) ...[
              label('반복'),
              chips([
                SelectChip(
                  label: '한 번',
                  selected: !_repeat,
                  onTap: () => setState(() => _repeat = false),
                ),
                SelectChip(
                  label: '반복',
                  selected: _repeat,
                  onTap: () => setState(() {
                    _repeat = true;
                    _weekday = _date.weekday;
                  }),
                ),
              ]),
            ],
            if (_repeat) ...[
              label('요일'),
              chips([
                for (var w = 1; w <= 7; w++)
                  SelectChip(
                    label: weekdayLabel(w),
                    selected: _weekday == w,
                    onTap: () => setState(() => _weekday = w),
                  ),
              ]),
              label('간격'),
              chips([
                for (final i in intervals)
                  SelectChip(
                    label: i == 1 ? '매주' : '$i주마다',
                    selected: _interval == i,
                    onTap: () => setState(() => _interval = i),
                  ),
              ]),
            ],
            const SizedBox(height: 16),
            _PickRow(
              label: _repeat ? '시작일' : '날짜',
              value: formatLongDate(_date),
              onTap: () => _pickDate(end: false),
            ),
            if (_repeat)
              _PickRow(
                label: '종료일',
                value: _endsOn == null ? '없음' : formatLongDate(_endsOn!),
                muted: _endsOn == null,
                onTap: () => _pickDate(end: true),
                trailing: _endsOn == null
                    ? null
                    : TextButton(
                        onPressed: () => setState(() => _endsOn = null),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textTertiary,
                        ),
                        child: const Text('지우기'),
                      ),
              ),
            _PickRow(
              label: '시작 시각',
              value: formatMinutes(_startMinutes),
              onTap: _pickTime,
            ),
            label('길이'),
            chips([
              for (final d in durations)
                SelectChip(
                  label: formatDuration(d),
                  selected: _duration == d,
                  onTap: () => setState(() => _duration = d),
                ),
            ]),
            const SizedBox(height: 16),
            TextField(
              controller: _location,
              decoration: const InputDecoration(labelText: '장소'),
            ),
            if (!_isNew) ...[
              const SizedBox(height: 40),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _deleteSeries,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textTertiary,
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('반복 회의 삭제'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 라벨 + 탭해서 고르는 값.
class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.muted = false,
    this.trailing,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final bool muted;
  final Widget? trailing;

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
            Expanded(
              child: Text(
                value,
                style: textTheme.bodyMedium?.copyWith(
                  color: muted ? AppColors.textDisabled : AppColors.text,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
