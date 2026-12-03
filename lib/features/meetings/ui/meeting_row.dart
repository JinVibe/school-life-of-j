import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/error_message.dart';
import '../../home/domain/meeting_schedule.dart';
import '../data/meeting_repository.dart';

/// 일정 한 줄: (왼쪽 시각/D-day) / 제목 + 보조 문구 / 오른쪽 회색 프로젝트 태그.
/// 회의와 외부 마감이 함께 쓴다.
class MeetingRow extends StatelessWidget {
  const MeetingRow({
    super.key,
    required this.title,
    this.leading,
    this.caption,
    this.tag,
    this.dimmed = false,
    this.cancelled = false,
    this.alert = false,
    this.onTap,
  });

  final String title;

  /// 홈의 "14:00" 처럼 제목 왼쪽에 두는 짧은 글자.
  final String? leading;
  final String? caption;
  final String? tag;

  /// 이미 끝난 회의.
  final bool dimmed;
  final bool cancelled;

  /// 지난 마감처럼 왼쪽 글자를 빨간색으로 (연체 표시에만).
  final bool alert;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final faded = dimmed || cancelled;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leading != null)
              SizedBox(
                width: 56,
                child: Text(
                  leading!,
                  style: textTheme.bodyLarge?.copyWith(
                    color: faded
                        ? AppColors.textDisabled
                        : alert
                        ? AppColors.overdue
                        : AppColors.point,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.bodyLarge?.copyWith(
                      color: faded ? AppColors.textTertiary : AppColors.text,
                      decoration: cancelled ? TextDecoration.lineThrough : null,
                      decorationColor: AppColors.textTertiary,
                    ),
                  ),
                  if (caption != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        caption!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (tag != null) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    tag!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

final _opening = <String>{};

/// 회의 상세 열기. 아직 행이 없는 반복 회차는 이때 meetings 행을 만든다.
Future<void> openOccurrence(
  BuildContext context,
  WidgetRef ref,
  MeetingOccurrence occ,
) async {
  final existing = occ.meeting;
  if (existing != null) {
    context.push('/meetings/${existing.id}', extra: existing);
    return;
  }
  // 두 번 눌러도 한 번만 만든다.
  if (!_opening.add(occ.key)) return;
  try {
    final m = await ref
        .read(meetingRepositoryProvider)
        .materialize(occ.series!, occ.startsAt);
    if (context.mounted) context.push('/meetings/${m.id}', extra: m);
  } catch (e) {
    if (context.mounted) showErrorSnackBar(context, e);
  } finally {
    _opening.remove(occ.key);
  }
}
