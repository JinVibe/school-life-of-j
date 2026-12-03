import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../deadlines/domain/deadline.dart';
import '../../meetings/domain/meeting.dart';
import '../../meetings/ui/meeting_row.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task.dart';
import '../domain/focus_cards.dart';

/// 홈 맨 위 상황 카드 하나.
class FocusCardView extends ConsumerWidget {
  const FocusCardView({super.key, required this.card});

  final FocusCard card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (card) {
      final MeetingPrepCard c => _MeetingPrep(card: c),
      final DeadlineFocusCard c => _DeadlineFocus(card: c),
      final PlanTodayCard c => _PlanToday(card: c),
      final WrapUpCard c => _WrapUp(card: c),
    };
  }
}

/// 여러 할 일의 마감일을 한 번에 옮기고, 스낵바로 되돌릴 수 있게 한다.
Future<void> _moveTasks(
  BuildContext context,
  WidgetRef ref,
  List<Task> tasks,
  DateTime due,
  String doneMessage,
) async {
  final controller = ref.read(taskControllerProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  final originals = [
    for (final t in tasks)
      if (!isLocalTask(t)) t,
  ];
  try {
    await Future.wait([
      for (final t in originals) controller.update(t.withDueDate(due)),
    ]);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(doneMessage),
          action: SnackBarAction(
            label: '실행 취소',
            onPressed: () {
              for (final t in originals) {
                controller.update(t).ignore();
              }
            },
          ),
        ),
      );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.label,
    required this.title,
    this.lines = const [],
    this.actions = const [],
    this.onTap,
  });

  final String label;
  final String title;
  final List<Widget> lines;
  final List<Widget> actions;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Material(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(fontSize: 16),
                ),
                if (lines.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ...lines,
                ],
                if (actions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(spacing: 4, children: actions),
                  )
                else
                  const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 카드 안 보조 한 줄.
class _Line extends StatelessWidget {
  const _Line(this.text, {this.highlight = false, this.trailing});

  final String text;
  final bool highlight;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium?.copyWith(
                color: highlight ? AppColors.point : AppColors.textSecondary,
                fontWeight: highlight ? FontWeight.w600 : null,
              ),
            ),
          ),
          if (trailing != null) Text(trailing!, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.label, this.onPressed);

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 40),
      ),
      child: Text(label),
    );
  }
}

/// 할 일 제목 몇 개 + "외 n개".
List<Widget> _taskLines(List<Task> tasks, {int max = 3}) => [
  for (final t in tasks.take(max)) _Line('· ${t.title}'),
  if (tasks.length > max) _Line('외 ${tasks.length - max}개'),
];

class _MeetingPrep extends ConsumerWidget {
  const _MeetingPrep({required this.card});

  final MeetingPrepCard card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = card.meeting;
    final prev = card.previous;
    final label = card.minutesUntil > 0
        ? '회의 준비 · ${card.minutesUntil}분 뒤'
        : '진행 중인 회의';
    return _Card(
      label: label,
      title: '${formatTime(o.startsAt)} ${o.title}',
      onTap: () => openOccurrence(context, ref, o),
      lines: [
        if (prev != null)
          _Line(
            '지난 회의 ${formatShortDate(prev.startsAt)} · '
            '${notesPreview(prev.notes) ?? '회의록 없음'}',
          ),
        if (card.openFromPrevious.isNotEmpty) ...[
          _Line(
            '지난 회의에서 나온 할 일 ${card.openFromPrevious.length}개 남음',
            highlight: true,
          ),
          ..._taskLines(card.openFromPrevious),
        ],
      ],
      actions: [
        _Action('회의록 열기', () => openOccurrence(context, ref, o)),
        if (prev != null)
          _Action(
            '지난 회의록',
            () => context.push('/meetings/${prev.id}', extra: prev),
          ),
      ],
    );
  }
}

class _DeadlineFocus extends ConsumerWidget {
  const _DeadlineFocus({required this.card});

  final DeadlineFocusCard card;

  Future<void> _createMilestones(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(taskControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final missing = card.missing;
    try {
      await Future.wait([
        for (final m in missing)
          controller.create(
            Task(
              id: '',
              title: milestoneTaskTitle(card.deadline, m.label),
              projectId: card.deadline.projectId,
              dueDate: m.date,
            ),
          ),
      ]);
      messenger.showSnackBar(
        SnackBar(content: Text('체크포인트 ${missing.length}개를 할 일로 만들었습니다.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = card.deadline;
    final local = d.dueAt.toLocal();
    final missing = card.missing;
    return _Card(
      label: '마감 집중 · ${dDayLabel(card.days)}',
      title: d.title,
      onTap: () => context.push('/deadlines/${d.id}'),
      lines: [
        _Line(
          '${formatShortDate(local)} ${formatTime(local)} 마감 (${d.tzLabel})',
        ),
        if (card.milestones.isNotEmpty) ...[
          const SizedBox(height: 6),
          for (final (i, m) in card.milestones.indexed)
            _Line(
              '${formatShortDate(m.date)}  ${m.label}',
              // 가장 가까운 체크포인트가 지금 단계
              highlight: i == 0,
              trailing: m.created ? '할 일 있음' : null,
            ),
        ],
        if (card.projectTasks.isNotEmpty) ...[
          const SizedBox(height: 6),
          ..._taskLines(card.projectTasks),
        ],
      ],
      actions: [
        if (missing.isNotEmpty)
          _Action(
            '체크포인트 ${missing.length}개 할 일로 만들기',
            () => _createMilestones(context, ref),
          ),
      ],
    );
  }
}

class _PlanToday extends ConsumerWidget {
  const _PlanToday({required this.card});

  final PlanTodayCard card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = dateOnly(readNow(ref));
    final parts = [
      if (card.meetingCount > 0) '회의 ${card.meetingCount}',
      if (card.taskCount > 0) '할 일 ${card.taskCount}',
    ];
    final carry = card.carryOver;
    return _Card(
      label: '오늘 계획',
      title: parts.isEmpty ? '오늘 잡힌 일정이 없습니다' : '오늘 ${parts.join(' · ')}',
      lines: [
        if (carry.isNotEmpty) ...[
          _Line('어제까지 못 끝낸 일 ${carry.length}개', highlight: true),
          ..._taskLines(carry),
        ],
      ],
      actions: [
        if (carry.isNotEmpty)
          _Action(
            '모두 오늘로 옮기기',
            () => _moveTasks(
              context,
              ref,
              carry,
              today,
              '${carry.length}개를 오늘로 옮겼습니다.',
            ),
          ),
      ],
    );
  }
}

class _WrapUp extends ConsumerWidget {
  const _WrapUp({required this.card});

  final WrapUpCard card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = dateOnly(readNow(ref));
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final friday = upcomingFriday(tomorrow);
    final remaining = card.remaining;
    return _Card(
      label: '하루 마무리',
      title: '오늘 남은 일 ${remaining.length}개',
      lines: _taskLines(remaining),
      actions: [
        _Action(
          '내일로 미루기',
          () => _moveTasks(
            context,
            ref,
            remaining,
            tomorrow,
            '${remaining.length}개를 내일로 옮겼습니다.',
          ),
        ),
        if (friday.date != tomorrow)
          _Action(
            friday.nextWeek ? '다음 주 금요일로' : '금요일로',
            () => _moveTasks(
              context,
              ref,
              remaining,
              friday.date,
              '${remaining.length}개를 ${formatShortDate(friday.date)}로 옮겼습니다.',
            ),
          ),
      ],
    );
  }
}
