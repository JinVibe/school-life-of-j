import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/error_message.dart';
import '../../../core/widgets.dart';
import '../../deadlines/domain/deadline.dart';
import '../../deadlines/ui/deadline_row.dart';
import '../../home/data/home_sources.dart';
import '../../meetings/ui/meeting_row.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/ui/task_row.dart';
import '../domain/calendar_logic.dart';

/// 점 모양으로 종류를 구분한다 (색 구분 금지).
enum _Mark { meeting, task, deadline }

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _focused = dateOnly(DateTime.now());
  late DateTime _selected = _focused;

  /// table_calendar 는 UTC 날짜를 넘겨준다 → 로컬 날짜로.
  DateTime _local(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _toggle(Task task, bool done) async {
    if (isLocalTask(task)) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(taskControllerProvider.notifier).setDone(task, done);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = readNow(ref);
    final today = dateOnly(now);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('캘린더'),
        actions: [
          if (!isSameDay(_selected, today) || !isSameDay(_focused, today))
            TextButton(
              onPressed: () => setState(() {
                _focused = today;
                _selected = today;
              }),
              child: const Text('오늘'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: AsyncBody(
        value: ref.watch(homeSourcesProvider),
        data: (src) {
          // 보이는 달 앞뒤 1주까지 (달력에 걸쳐 보이는 칸).
          final events = eventsBetween(
            fromDay: DateTime(_focused.year, _focused.month, 1 - 7),
            toDay: DateTime(_focused.year, _focused.month + 1, 7),
            tasks: src.tasks,
            meetings: src.meetings,
            series: src.series,
            deadlines: src.deadlines,
          );
          final tags = {for (final p in src.projects) p.id: p.tag};

          List<_Mark> marks(DateTime day) {
            final e = events[_local(day)];
            if (e == null) return const [];
            return [
              if (e.meetings.isNotEmpty) _Mark.meeting,
              if (e.hasOpenTasks) _Mark.task,
              if (e.hasOpenDeadlines) _Mark.deadline,
            ];
          }

          final day = events[_selected] ?? DayEvents();

          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              TableCalendar<_Mark>(
                locale: 'ko_KR',
                firstDay: DateTime(today.year - 5),
                lastDay: DateTime(today.year + 5, 12, 31),
                focusedDay: _focused,
                currentDay: today,
                startingDayOfWeek: StartingDayOfWeek.monday,
                availableCalendarFormats: const {CalendarFormat.month: '월'},
                selectedDayPredicate: (d) => isSameDay(d, _selected),
                eventLoader: marks,
                onDaySelected: (selected, focused) => setState(() {
                  _selected = _local(selected);
                  _focused = _local(focused);
                }),
                onPageChanged: (focused) =>
                    setState(() => _focused = _local(focused)),
                headerStyle: HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                  titleTextStyle: textTheme.titleMedium!,
                  leftChevronIcon: const Icon(
                    Icons.chevron_left,
                    color: AppColors.textTertiary,
                  ),
                  rightChevronIcon: const Icon(
                    Icons.chevron_right,
                    color: AppColors.textTertiary,
                  ),
                ),
                daysOfWeekStyle: DaysOfWeekStyle(
                  weekdayStyle: textTheme.bodySmall!,
                  weekendStyle: textTheme.bodySmall!,
                ),
                calendarStyle: CalendarStyle(
                  outsideDaysVisible: true,
                  defaultTextStyle: textTheme.bodyMedium!,
                  weekendTextStyle: textTheme.bodyMedium!,
                  outsideTextStyle: textTheme.bodyMedium!.copyWith(
                    color: AppColors.textDisabled,
                  ),
                  todayDecoration: const BoxDecoration(),
                  todayTextStyle: textTheme.bodyMedium!.copyWith(
                    color: AppColors.point,
                    fontWeight: FontWeight.w600,
                  ),
                  selectedDecoration: const BoxDecoration(
                    color: AppColors.point,
                    shape: BoxShape.circle,
                  ),
                  selectedTextStyle: textTheme.bodyMedium!.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                calendarBuilders: CalendarBuilders(
                  markerBuilder: (context, day, events) =>
                      events.isEmpty ? null : _Markers(events),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(left: 20, right: 20, top: 4),
                child: _Legend(),
              ),
              const Divider(height: 24),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(
                  formatLongDate(_selected),
                  style: textTheme.titleSmall,
                ),
              ),
              if (day.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: CenteredMessage('일정이 없습니다.'),
                ),
              for (final o in day.meetings)
                MeetingRow(
                  key: ValueKey(o.key),
                  leading: formatTime(o.startsAt),
                  title: o.title,
                  caption: o.location?.trim().isEmpty ?? true
                      ? null
                      : o.location!.trim(),
                  tag: tags[o.projectId],
                  dimmed: !o.endsAt.isAfter(now),
                  onTap: () => openOccurrence(context, ref, o),
                ),
              for (final d in day.deadlines)
                DeadlineRow(
                  key: ValueKey(d.id),
                  deadline: d,
                  days: dDays(now, d.dueAt),
                  tag: tags[d.projectId],
                ),
              for (final t in day.tasks)
                TaskRow(
                  key: ValueKey(t.id),
                  task: t,
                  tag: tags[t.projectId],
                  onToggle: (v) => _toggle(t, v),
                  onTap: isLocalTask(t)
                      ? null
                      : () => context.push('/tasks/${t.id}'),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 날짜 칸 아래 점들: 회의 ●, 할 일 ○, 마감 ■
class _Markers extends StatelessWidget {
  const _Markers(this.marks);

  final List<_Mark> marks;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 4,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final m in marks)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: _MarkShape(m),
            ),
        ],
      ),
    );
  }
}

class _MarkShape extends StatelessWidget {
  const _MarkShape(this.mark);

  final _Mark mark;

  @override
  Widget build(BuildContext context) {
    const color = AppColors.textTertiary;
    return SizedBox(
      width: 5,
      height: 5,
      child: DecoratedBox(
        decoration: switch (mark) {
          _Mark.meeting => const BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
          _Mark.task => BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1),
          ),
          _Mark.deadline => const BoxDecoration(color: color),
        },
      ),
    );
  }
}

/// 점 모양 안내.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    Widget item(_Mark m, String label) => Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MarkShape(m),
          const SizedBox(width: 4),
          Text(label, style: style),
        ],
      ),
    );
    return Row(
      children: [
        item(_Mark.meeting, '회의'),
        item(_Mark.task, '할 일'),
        item(_Mark.deadline, '마감'),
      ],
    );
  }
}
