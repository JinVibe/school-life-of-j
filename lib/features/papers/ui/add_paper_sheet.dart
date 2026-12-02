import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/error_message.dart';
import '../data/paper_repository.dart';

/// 제목만 받아 논문을 만들고, 바로 상세로 이동한다.
Future<void> showAddPaperSheet(BuildContext context, {String? projectId}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _AddPaperSheet(projectId: projectId),
  );
}

class _AddPaperSheet extends ConsumerStatefulWidget {
  const _AddPaperSheet({this.projectId});

  final String? projectId;

  @override
  ConsumerState<_AddPaperSheet> createState() => _AddPaperSheetState();
}

class _AddPaperSheetState extends ConsumerState<_AddPaperSheet> {
  final _title = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() => _saving = true);
    final router = GoRouter.of(context);
    try {
      final id = await ref
          .read(paperRepositoryProvider)
          .create(title: title, projectId: widget.projectId);
      if (!mounted) return;
      Navigator.of(context).pop();
      router.push('/papers/$id');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _title,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    hintText: '논문 제목',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                  style: Theme.of(context).textTheme.bodyLarge,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _save(),
                ),
              ),
              TextButton(
                onPressed: _title.text.trim().isEmpty || _saving ? null : _save,
                child: const Text('추가'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
