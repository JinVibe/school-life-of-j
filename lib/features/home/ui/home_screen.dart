import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/widgets.dart';
import '../../deadlines/ui/deadline_row.dart';
import '../../meetings/ui/meeting_row.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/ui/task_row.dart';
import '../data/home_sources.dart';
import '../domain/focus_cards.dart';
import '../domain/home_builder.dart';
import 'focus_card_view.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// 방금 완료한 할 일: 1초 동안 취소선으로 제자리에 남겨 둔다 (완료 전 모습).
  final _fading = <String, Task>{};
  final _timers = <String, Timer>{};

  @override
  void dispose() {
    for (final t in _timers.values) {
      t.cancel();
    }
    super.dispose();
  }

  void _stopFading(String id) {
    _timers.remove(id)?.cancel();
    if (_fading.remove(id) != null && mounted) setState(() {});
  }

  Future<void> _toggle(Task task, bool done) async {
    if (isLocalTask(task)) return;
    final controller = ref.read(taskControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);

    if (!done) {
      // 사라지기 전에 다시 누르면 완료 취소.
      _stopFading(task.id);
      _undo(task.id, messenger);
      return;
    }

    setState(() => _fading[task.id] = task);
    _timers[task.id]?.cancel();
    _timers[task.id] = Timer(
      const Duration(seconds: 1),
      () => _stopFading(task.id),
    );

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('완료했습니다.'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: '실행 취소',
            onPressed: () {
              _stopFading(task.id);
              _undo(task.id, messenger);
            },
          ),
        ),
      );

    try {
      await controller.setDone(task, true);
    } catch (e) {
      _stopFading(task.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  Future<void> _undo(String id, ScaffoldMessengerState messenger) async {
    final current = ref
        .read(tasksProvider)
        .value
        ?.where((t) => t.id == id)
        .firstOrNull;
    if (current == null || !current.isDone) return;
    try {
      await ref.read(taskControllerProvider.notifier).setDone(current, false);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = readNow(ref);
    final sources = ref.watch(homeSourcesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(formatLongDate(dateOnly(now)))),
      body: AsyncBody(
        value: sources,
        data: (src) {
          final projects = {for (final p in src.projects) p.id: p};
          String? tagOf(String? projectId) =>
              projectId == null ? null : projects[projectId]?.tag;

          final tasks = [for (final t in src.tasks) _fading[t.id] ?? t];
          final focus = buildFocusCards(
            now: now,
            tasks: tasks,
            meetings: src.meetings,
            series: src.series,
            deadlines: src.deadlines,
          );
          final home = buildHome(
            now: now,
            tasks: tasks,
            meetings: src.meetings,
            series: src.series,
            deadlines: src.deadlines,
            requirements: src.requirements,
            linkedAcceptedCounts: src.linkedAcceptedCountsByRequirement,
          );
          if (home.isEmpty && focus.isEmpty) {
            return const CenteredMessage('예정된 할 일이 없습니다.');
          }

          Widget row(Task t, {String? caption, bool alert = false}) => TaskRow(
            key: ValueKey(t.id),
            task: t,
            checked: _fading.containsKey(t.id) ? true : null,
            tag: tagOf(t.projectId),
            caption: caption,
            captionIsAlert: alert,
            onToggle: (v) => _toggle(t, v),
            onTap: isLocalTask(t) ? null : () => context.push('/tasks/${t.id}'),
          );

          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              // 지금 상황에 맞춰 바뀌는 카드 (회의 준비, 마감 집중, 아침/저녁)
              for (final c in focus) FocusCardView(card: c),
              if (home.overdue.isNotEmpty) ...[
                const SectionHeader('지난 일'),
                for (final o in home.overdue)
                  row(o.task, caption: '${o.daysOverdue}일 지남', alert: true),
              ],
              if (home.todayMeetings.isNotEmpty ||
                  home.todayTasks.isNotEmpty) ...[
                const SectionHeader('오늘'),
                for (final o in home.todayMeetings)
                  MeetingRow(
                    key: ValueKey(o.key),
                    leading: formatTime(o.startsAt),
                    title: o.title,
                    caption: o.location?.trim().isEmpty ?? true
                        ? null
                        : o.location!.trim(),
                    tag: tagOf(o.projectId),
                    dimmed: !o.endsAt.isAfter(now),
                    onTap: () => openOccurrence(context, ref, o),
                  ),
                for (final t in home.todayTasks) row(t),
              ],
              if (home.thisWeek.isNotEmpty) ...[
                const SectionHeader('이번 주'),
                for (final g in home.thisWeek) ...[
                  _DayHeader(formatShortDate(g.date)),
                  for (final t in g.tasks) row(t),
                ],
              ],
              if (home.upcomingDeadlines.isNotEmpty) ...[
                const SectionHeader('다가오는 마감'),
                for (final d in home.upcomingDeadlines)
                  DeadlineRow(
                    key: ValueKey(d.deadline.id),
                    deadline: d.deadline,
                    days: d.days,
                    tag: tagOf(d.deadline.projectId),
                  ),
              ],
              if (home.requirements.isNotEmpty) ...[
                const SectionHeader('졸업요건'),
                _RequirementSummary(home.requirementSummary),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// 졸업요건 한 줄 요약. 탭하면 졸업요건 탭으로.
class _RequirementSummary extends StatelessWidget {
  const _RequirementSummary(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.go('/requirements'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
            ),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AppColors.textDisabled,
            ),
          ],
        ),
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 2),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
      ),
    );
  }
}
