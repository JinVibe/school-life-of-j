import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/select_chip.dart';
import '../../../core/widgets.dart';
import '../../projects/data/project_repository.dart';
import '../data/paper_repository.dart';
import '../domain/paper.dart';

/// 논문 상세. 모든 칸이 자동 저장된다.
class PaperDetailScreen extends ConsumerWidget {
  const PaperDetailScreen({super.key, required this.paperId});

  final String paperId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paper = ref.watch(paperByIdProvider(paperId));
    // 같은 key 라 스트림이 갱신돼도 입력 중인 내용은 유지된다.
    return Scaffold(
      body: AsyncBody(
        value: paper,
        data: (p) => p == null
            ? const CenteredMessage('논문을 찾을 수 없습니다.')
            : _PaperEditor(key: ValueKey(p.id), initial: p),
      ),
    );
  }
}

enum _SaveState { saved, dirty, saving, failed }

class _PaperEditor extends ConsumerStatefulWidget {
  const _PaperEditor({super.key, required this.initial});

  final Paper initial;

  @override
  ConsumerState<_PaperEditor> createState() => _PaperEditorState();
}

class _PaperEditorState extends ConsumerState<_PaperEditor> {
  static const _debounce = Duration(milliseconds: 800);

  late final PaperRepository _repo = ref.read(paperRepositoryProvider);

  late final _title = TextEditingController(text: widget.initial.title);
  late final _authors = TextEditingController(text: widget.initial.authors);
  late final _year = TextEditingController(
    text: widget.initial.year?.toString(),
  );
  late final _venue = TextEditingController(text: widget.initial.venue);
  late final _url = TextEditingController(text: widget.initial.url);
  late final _problem = TextEditingController(text: widget.initial.problem);
  late final _method = TextEditingController(text: widget.initial.method);
  late final _result = TextEditingController(text: widget.initial.result);
  late final _thoughts = TextEditingController(text: widget.initial.myThoughts);

  late PaperStatus _status = widget.initial.status;
  late DateTime? _readOn = widget.initial.readOn;
  late String? _projectId = widget.initial.projectId;

  Timer? _timer;
  var _saveState = _SaveState.saved;
  var _deleted = false;

  List<TextEditingController> get _controllers => [
    _title,
    _authors,
    _year,
    _venue,
    _url,
    _problem,
    _method,
    _result,
    _thoughts,
  ];

  @override
  void dispose() {
    _timer?.cancel();
    // 화면을 나갈 때 저장 안 된 내용이 있으면 마지막으로 저장.
    final unsaved =
        _saveState == _SaveState.dirty || _saveState == _SaveState.failed;
    if (unsaved && !_deleted) {
      final paper = _current();
      if (paper != null) _repo.update(paper).ignore();
    }
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  String? _clean(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }

  /// 지금 입력값으로 만든 논문. 제목이 비어 있으면 저장하지 않는다(null).
  Paper? _current() {
    final title = _title.text.trim();
    if (title.isEmpty) return null;
    return Paper(
      id: widget.initial.id,
      title: title,
      projectId: _projectId,
      authors: _clean(_authors),
      year: int.tryParse(_year.text.trim()),
      venue: _clean(_venue),
      url: _clean(_url),
      status: _status,
      readOn: _readOn,
      // 요약은 줄바꿈/공백을 그대로 보존하고, 완전히 빈 칸만 null.
      problem: _problem.text.trim().isEmpty ? null : _problem.text,
      method: _method.text.trim().isEmpty ? null : _method.text,
      result: _result.text.trim().isEmpty ? null : _result.text,
      myThoughts: _thoughts.text.trim().isEmpty ? null : _thoughts.text,
      createdAt: widget.initial.createdAt,
    );
  }

  void _changed() {
    setState(() => _saveState = _SaveState.dirty);
    _timer?.cancel();
    _timer = Timer(_debounce, _save);
  }

  Future<void> _save() async {
    final paper = _current();
    if (paper == null || !mounted) return;
    setState(() => _saveState = _SaveState.saving);
    try {
      await _repo.update(paper);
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

  void _setStatus(PaperStatus s) {
    final today = readNow(ref);
    final next = Paper(
      id: '',
      title: '',
      status: _status,
      readOn: _readOn,
    ).withStatus(s, today: today);
    _status = next.status;
    _readOn = next.readOn;
    _changed();
  }

  Future<void> _pickReadOn() async {
    final today = dateOnly(readNow(ref));
    final picked = await showDatePicker(
      context: context,
      initialDate: _readOn ?? today,
      firstDate: DateTime(today.year - 20),
      lastDate: today,
    );
    if (picked == null) return;
    _readOn = dateOnly(picked);
    _changed();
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

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('논문을 삭제할까요?'),
        content: const Text('작성한 요약도 함께 삭제됩니다.'),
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
      await _repo.delete(widget.initial.id);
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
    final projects = (ref.watch(allProjectsProvider).value ?? const [])
        .where((p) => !p.archived || p.id == _projectId)
        .toList();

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
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 48),
          children: [
            TextField(
              controller: _title,
              onChanged: (_) => _changed(),
              minLines: 1,
              maxLines: 4,
              style: textTheme.titleLarge,
              decoration: const InputDecoration(
                hintText: '제목',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
            _Field(label: '저자', controller: _authors, onChanged: _changed),
            Row(
              children: [
                SizedBox(
                  width: 96,
                  child: _Field(
                    label: '연도',
                    controller: _year,
                    onChanged: _changed,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _Field(
                    label: '학회/저널',
                    controller: _venue,
                    onChanged: _changed,
                  ),
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: _Field(
                    label: '링크',
                    controller: _url,
                    onChanged: _changed,
                    keyboardType: TextInputType.url,
                  ),
                ),
                if (_url.text.trim().isNotEmpty)
                  TextButton(onPressed: _openUrl, child: const Text('열기')),
              ],
            ),
            const SizedBox(height: 20),
            Text('상태', style: textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in PaperStatus.values)
                  SelectChip(
                    label: s.label,
                    selected: s == _status,
                    onTap: () => _setStatus(s),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('읽은 날짜', style: textTheme.bodySmall),
                const SizedBox(width: 16),
                InkWell(
                  onTap: _pickReadOn,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      _readOn == null ? '선택' : formatShortDate(_readOn!),
                      style: textTheme.bodyMedium?.copyWith(
                        color: _readOn == null
                            ? AppColors.textDisabled
                            : AppColors.text,
                      ),
                    ),
                  ),
                ),
                if (_readOn != null)
                  TextButton(
                    onPressed: () {
                      _readOn = null;
                      _changed();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textTertiary,
                    ),
                    child: const Text('지우기'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('프로젝트', style: textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SelectChip(
                  label: '없음',
                  selected: _projectId == null,
                  onTap: () {
                    _projectId = null;
                    _changed();
                  },
                ),
                for (final p in projects)
                  SelectChip(
                    label: p.tag,
                    selected: _projectId == p.id,
                    onTap: () {
                      _projectId = p.id;
                      _changed();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 28),
            const Divider(),
            _SummaryField(
              label: '문제',
              hint: '어떤 문제를 풀려고 하는가',
              controller: _problem,
              onChanged: _changed,
            ),
            const Divider(),
            _SummaryField(
              label: '방법',
              hint: '어떻게 풀었는가',
              controller: _method,
              onChanged: _changed,
            ),
            const Divider(),
            _SummaryField(
              label: '결과',
              hint: '무엇을 보였는가',
              controller: _result,
              onChanged: _changed,
            ),
            const Divider(),
            _SummaryField(
              label: '내 생각',
              hint: '내 연구와의 관계, 의문점, 써먹을 점',
              controller: _thoughts,
              onChanged: _changed,
            ),
          ],
        ),
      ),
    );
  }
}

/// 작은 라벨 + 한 줄 입력.
class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    required this.onChanged,
    this.keyboardType,
    this.inputFormatters,
  });

  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(labelText: label),
    );
  }
}

/// 요약 한 칸: 라벨 + 테두리 없는 멀티라인 입력.
class _SummaryField extends StatelessWidget {
  const _SummaryField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.titleSmall?.copyWith(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
          TextField(
            controller: controller,
            onChanged: (_) => onChanged(),
            minLines: 2,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            style: textTheme.bodyMedium?.copyWith(height: 1.6),
            decoration: InputDecoration(
              hintText: hint,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.only(top: 6),
            ),
          ),
        ],
      ),
    );
  }
}
