import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/clock.dart';
import '../../../core/widgets.dart';
import '../../deadlines/data/deadline_repository.dart';
import '../../deadlines/domain/deadline.dart';
import '../../deadlines/ui/deadline_row.dart';

/// 프로젝트 상세의 마감 탭: 미완료(가까운 순) → 완료.
class ProjectDeadlinesTab extends ConsumerWidget {
  const ProjectDeadlinesTab({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = readNow(ref);
    return AsyncBody(
      value: ref.watch(allDeadlinesProvider),
      data: (all) {
        final mine = all.where((d) => d.projectId == projectId).toList()
          ..sort(compareDeadlines);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => context.push('/deadlines/new?project=$projectId'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                child: Text(
                  '마감 추가',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.point),
                ),
              ),
            ),
            if (mine.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: CenteredMessage('등록된 외부 마감이 없습니다.'),
              ),
            for (final d in mine)
              DeadlineRow(
                key: ValueKey(d.id),
                deadline: d,
                days: dDays(now, d.dueAt),
              ),
          ],
        );
      },
    );
  }
}
