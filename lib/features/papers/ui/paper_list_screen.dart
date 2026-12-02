import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/widgets.dart';
import '../../projects/data/project_repository.dart';
import '../data/paper_repository.dart';
import '../domain/paper_logic.dart';
import 'add_paper_sheet.dart';
import 'paper_row.dart';

class PaperListScreen extends ConsumerStatefulWidget {
  const PaperListScreen({super.key});

  @override
  ConsumerState<PaperListScreen> createState() => _PaperListScreenState();
}

class _PaperListScreenState extends ConsumerState<PaperListScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final papers = ref.watch(allPapersProvider);
    final projects = {
      for (final p in ref.watch(allProjectsProvider).value ?? const []) p.id: p,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('읽은 논문'),
        actions: [
          IconButton(
            tooltip: '논문 추가',
            icon: const Icon(Icons.add),
            onPressed: () => showAddPaperSheet(context),
          ),
        ],
      ),
      body: AsyncBody(
        value: papers,
        data: (all) {
          if (all.isEmpty) {
            return CenteredMessage(
              '아직 기록한 논문이 없습니다.',
              action: TextButton(
                onPressed: () => showAddPaperSheet(context),
                child: const Text('논문 추가'),
              ),
            );
          }
          final shown = all.where((p) => paperMatches(p, _query.text)).toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: TextField(
                  controller: _query,
                  decoration: InputDecoration(
                    hintText: '제목, 저자, 학회 검색',
                    filled: true,
                    fillColor: AppColors.fill,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: _searchBorder,
                    enabledBorder: _searchBorder,
                    focusedBorder: _searchBorder,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (shown.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: CenteredMessage('검색 결과가 없습니다.'),
                ),
              for (final p in shown) ...[
                PaperRow(
                  paper: p,
                  tag: p.projectId == null ? null : projects[p.projectId]?.tag,
                ),
                const Divider(indent: 20, endIndent: 20),
              ],
            ],
          );
        },
      ),
    );
  }
}

const _searchBorder = OutlineInputBorder(
  borderSide: BorderSide.none,
  borderRadius: BorderRadius.all(Radius.circular(8)),
);
