import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/select_chip.dart';
import '../../../core/widgets.dart';
import '../../meetings/domain/meeting.dart';
import '../../projects/data/project_repository.dart';
import '../data/deadline_repository.dart';
import '../domain/deadline.dart';

/// 외부 마감 추가/수정. [deadlineId] 가 있으면 수정.
class DeadlineFormScreen extends ConsumerWidget {
  const DeadlineFormScreen({super.key, this.projectId, this.deadlineId});

  /// 새로 만들 때 미리 고를 프로젝트.
  final String? projectId;
  final String? deadlineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = deadlineId;
    if (id == null) return _DeadlineForm(projectId: projectId, initial: null);

    final deadline = ref.watch(deadlineByIdProvider(id));
    // 같은 key 라 스트림이 갱신돼도 입력 중인 값은 유지된다.
    return Scaffold(
      appBar: AppBar(),
      body: AsyncBody(
        value: deadline,
        data: (d) => d == null
            ? const CenteredMessage('마감을 찾을 수 없습니다.')
            : _DeadlineForm(key: ValueKey(d.id), initial: d),
      ),
    );
  }
}

class _DeadlineForm extends ConsumerStatefulWidget {
  const _DeadlineForm({super.key, this.projectId, required this.initial});

  final String? projectId;
  final Deadline? initial;

  @override
  ConsumerState<_DeadlineForm> createState() => _DeadlineFormState();
}

class _DeadlineFormState extends ConsumerState<_DeadlineForm> {
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _url = TextEditingController(text: widget.initial?.url);
  late String? _projectId = widget.initial?.projectId ?? widget.projectId;
  late bool _done = widget.initial?.done ?? false;

  /// 고른 표준시 기준의 날짜와 시각(자정부터 분).
  late DeadlineZone _zone;
  late DateTime _date;
  late int _minutes;
  bool _saving = false;

  bool get _isNew => widget.initial == null;

  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    _zone = (d == null ? null : zoneByLabel(d.tzLabel)) ?? deadlineZones.first;
    if (d == null) {
      _date = dateOnly(DateTime.now());
      // 학회 마감은 대부분 23:59.
      _minutes = 23 * 60 + 59;
    } else {
      final z = utcToZoned(d.dueAt, _zone);
      _date = z.date;
      _minutes = z.minutes;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    super.dispose();
  }

  DateTime get _dueAt => zonedToUtc(_date, _minutes, _zone);

  Future<void> _pickDate() async {
    final today = dateOnly(readNow(ref));
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 3),
      lastDate: DateTime(today.year + 5),
    );
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
    );
    if (picked != null) {
      setState(() => _minutes = picked.hour * 60 + picked.minute);
    }
  }

  String? _clean(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() => _saving = true);
    final deadline = Deadline(
      id: widget.initial?.id ?? '',
      projectId: _projectId,
      title: title,
      dueAt: _dueAt,
      tzLabel: _zone.label,
      url: _clean(_url),
      done: _done,
    );
    final repo = ref.read(deadlineRepositoryProvider);
    try {
      if (_isNew) {
        await repo.create(deadline);
      } else {
        await repo.update(deadline);
      }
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
        title: const Text('마감을 삭제할까요?'),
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
      await ref.read(deadlineRepositoryProvider).delete(widget.initial!.id);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _openUrl() async {
    var raw = _url.text.trim();
    if (raw.isEmpty) return;
    if (!raw.contains('://')) raw = 'https://$raw';
    final uri = Uri.tryParse(raw);
    final ok = uri != null && await launchUrl(uri, webOnlyWindowName: '_blank');
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('링크를 열 수 없습니다.')));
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
    final canSave = _title.text.trim().isNotEmpty && !_saving;
    final local = _dueAt.toLocal();
    final days = dDays(readNow(ref), _dueAt);

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(text, style: labelStyle),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? '새 마감' : '마감 수정'),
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
                hintText: '예: NeurIPS 투고, 카메라레디',
              ),
              onChanged: (_) => setState(() {}),
            ),
            label('프로젝트'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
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
              ],
            ),
            label('기준 시간대'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final z in deadlineZones)
                  SelectChip(
                    label: z.label,
                    selected: _zone == z,
                    onTap: () => setState(() => _zone = z),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _PickRow(
              label: '날짜',
              value: formatLongDate(_date),
              onTap: _pickDate,
            ),
            _PickRow(
              label: '시각',
              value: '${formatMinutes(_minutes)} ${_zone.label}',
              onTap: _pickTime,
            ),
            Padding(
              padding: const EdgeInsets.only(left: 80, top: 2),
              child: Text(
                '내 시간 ${formatShortDate(local)} ${formatTime(local)}'
                ' · ${dDayLabel(days)}',
                style: textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _url,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(labelText: '링크'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                if (_url.text.trim().isNotEmpty)
                  TextButton(onPressed: _openUrl, child: const Text('열기')),
              ],
            ),
            if (!_isNew) ...[
              const SizedBox(height: 16),
              CheckboxListTile(
                value: _done,
                onChanged: (v) => setState(() => _done = v ?? false),
                title: const Text('완료'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _delete,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textTertiary,
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('마감 삭제'),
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
  });

  final String label;
  final String value;
  final VoidCallback onTap;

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
