import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/date_utils.dart';
import '../../../core/widgets.dart';
import '../../home/domain/meeting_schedule.dart';
import '../../meetings/data/meeting_repository.dart';
import '../../meetings/domain/meeting.dart';
import '../../meetings/ui/meeting_row.dart';

/// 프로젝트 상세의 회의 탭: 반복 회의 규칙 / 다음 회의 / 지난 회의 타임라인.
class ProjectMeetingsTab extends ConsumerWidget {
  const ProjectMeetingsTab({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = readNow(ref);
    final textTheme = Theme.of(context).textTheme;

    return AsyncBody(
      value: ref.watch(meetingDataProvider),
      data: (data) {
        final series = data.series
            .where((s) => s.projectId == projectId)
            .toList();
        final meetings = data.meetings
            .where((m) => m.projectId == projectId)
            .toList();

        // 다음 회의 + 앞으로 잡혀 있다가 취소된 회차(되돌릴 수 있게).
        final upcoming = [
          ...upcomingMeetings(now: now, meetings: meetings, series: series),
          for (final m in meetings)
            if (m.cancelled && m.endsAt.isAfter(now))
              MeetingOccurrence.fromMeeting(m),
        ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
        final past = pastMeetings(now: now, meetings: meetings);

        String when(DateTime t) => '${formatShortDate(t)} ${formatTime(t)}';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => context.push('/meetings/new?project=$projectId'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                child: Text(
                  '회의 추가',
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.point),
                ),
              ),
            ),
            if (series.isEmpty && upcoming.isEmpty && past.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: CenteredMessage('아직 회의가 없습니다.'),
              ),
            if (upcoming.isNotEmpty) ...[
              const SectionHeader('다음 회의', padding: _headerPadding),
              for (final o in upcoming)
                MeetingRow(
                  key: ValueKey(o.key),
                  title: o.title,
                  caption: [
                    when(o.startsAt),
                    if (o.cancelled) '취소됨',
                    if (o.location?.trim().isNotEmpty ?? false)
                      o.location!.trim(),
                  ].join(' · '),
                  cancelled: o.cancelled,
                  onTap: () => openOccurrence(context, ref, o),
                ),
            ],
            if (series.isNotEmpty) ...[
              const SectionHeader('반복 회의', padding: _headerPadding),
              for (final s in series)
                MeetingRow(
                  key: ValueKey('series-${s.id}'),
                  title: s.title,
                  caption: _seriesCaption(s, now),
                  dimmed: _seriesEnded(s, now),
                  onTap: () => context.push('/meetings/series/${s.id}'),
                ),
            ],
            if (past.isNotEmpty) ...[
              const SectionHeader('지난 회의', padding: _headerPadding),
              for (final m in past)
                MeetingRow(
                  key: ValueKey(m.id),
                  title: m.title,
                  caption: [
                    formatShortDate(m.startsAt),
                    notesPreview(m.notes) ?? '회의록 없음',
                  ].join(' · '),
                  onTap: () => context.push('/meetings/${m.id}', extra: m),
                ),
            ],
          ],
        );
      },
    );
  }
}

const _headerPadding = EdgeInsets.fromLTRB(20, 16, 20, 4);

bool _seriesEnded(MeetingSeries s, DateTime now) =>
    !s.active || (s.endsOn != null && s.endsOn!.isBefore(dateOnly(now)));

String _seriesCaption(MeetingSeries s, DateTime now) => [
  s.ruleLabel,
  if (_seriesEnded(s, now))
    '종료됨'
  else if (s.endsOn != null)
    '${formatShortDate(s.endsOn!)}까지',
  if (s.location?.trim().isNotEmpty ?? false) s.location!.trim(),
].join(' · ');
