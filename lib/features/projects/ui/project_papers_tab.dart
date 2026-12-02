import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/widgets.dart';
import '../../papers/data/paper_repository.dart';
import '../../papers/ui/add_paper_sheet.dart';
import '../../papers/ui/paper_row.dart';

/// 프로젝트 상세의 논문 탭: 이 프로젝트에 연결된 논문.
class ProjectPapersTab extends ConsumerWidget {
  const ProjectPapersTab({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final papers = ref.watch(allPapersProvider);
    return AsyncBody(
      value: papers,
      data: (all) {
        final mine = all.where((p) => p.projectId == projectId).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => showAddPaperSheet(context, projectId: projectId),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                child: Text(
                  '논문 추가',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.point),
                ),
              ),
            ),
            if (mine.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: CenteredMessage('연결된 논문이 없습니다.'),
              ),
            for (final p in mine) ...[
              PaperRow(paper: p),
              const Divider(indent: 20, endIndent: 20),
            ],
          ],
        );
      },
    );
  }
}
