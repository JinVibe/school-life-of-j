import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/widgets.dart';
import '../../meetings/data/meeting_repository.dart';
import '../../meetings/ui/meeting_row.dart';
import '../../projects/data/project_repository.dart';
import '../../projects/domain/project.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/ui/task_row.dart';
import '../domain/home_builder.dart';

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
    final tasks = ref.watch(tasksProvider);
    final meetingData = ref.watch(meetingDataProvider);
    final projects = {
      for (final p in ref.watch(allProjectsProvider).value ?? const <Project>[])
        p.id: p,
    };

    return Scaffold(
      appBar: AppBar(title: Text(formatLongDate(dateOnly(now)))),
      body: AsyncBody(
        value: tasks,
        data: (list) => AsyncBody(
          value: meetingData,
          data: (md) {
            final input = [for (final t in list) _fading[t.id] ?? t];
            final home = buildHome(
              now: now,
              tasks: input,
              meetings: md.meetings,
              series: md.series,
            );
            if (home.isEmpty) {
              return const CenteredMessage('예정된 할 일이 없습니다.');
            }

            Widget row(Task t, {String? caption, bool alert = false}) =>
                TaskRow(
                  key: ValueKey(t.id),
                  task: t,
                  checked: _fading.containsKey(t.id) ? true : null,
                  tag: t.projectId == null ? null : projects[t.projectId]?.tag,
                  caption: caption,
                  captionIsAlert: alert,
                  onToggle: (v) => _toggle(t, v),
                  onTap: isLocalTask(t)
                      ? null
                      : () => context.push('/tasks/${t.id}'),
                );

            return ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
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
                      tag: o.projectId == null
                          ? null
                          : projects[o.projectId]?.tag,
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
              ],
            );
          },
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
