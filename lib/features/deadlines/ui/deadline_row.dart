import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/date_utils.dart';
import '../../meetings/ui/meeting_row.dart';
import '../domain/deadline.dart';

/// "12.11 (금) 20:59 · AoE 12.10 (목) 23:59"
/// 로컬 시각을 먼저, 다른 표준시로 입력했으면 원래 표기를 덧붙인다.
String deadlineWhen(Deadline d) {
  final local = d.dueAt.toLocal();
  final head = '${formatShortDate(local)} ${formatTime(local)}';
  final zone = zoneByLabel(d.tzLabel);
  if (zone == null || d.tzLabel == 'KST') return head;
  final z = utcToZoned(d.dueAt, zone);
  final zt = DateTime(
    z.date.year,
    z.date.month,
    z.date.day,
    z.minutes ~/ 60,
    z.minutes % 60,
  );
  return '$head · ${d.tzLabel} ${formatShortDate(zt)} ${formatTime(zt)}';
}

/// 외부 마감 한 줄: D-day / 제목 + 시각 / 프로젝트 태그.
class DeadlineRow extends StatelessWidget {
  const DeadlineRow({
    super.key,
    required this.deadline,
    required this.days,
    this.tag,
  });

  final Deadline deadline;
  final int days;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final passed = !deadline.done && days < 0;
    return MeetingRow(
      leading: deadline.done ? '완료' : dDayLabel(days),
      title: deadline.title,
      caption: deadlineWhen(deadline),
      tag: tag,
      dimmed: deadline.done,
      alert: passed,
      onTap: () => context.push('/deadlines/${deadline.id}'),
    );
  }
}
