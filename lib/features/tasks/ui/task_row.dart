import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../domain/task.dart';

/// 체크박스 / 제목(+보조 문구) / 오른쪽 회색 프로젝트 태그.
class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.task,
    required this.onToggle,
    this.onTap,
    this.tag,
    this.caption,
    this.captionIsAlert = false,
    this.checked,
  });

  final Task task;
  final ValueChanged<bool>? onToggle;
  final VoidCallback? onTap;
  final String? tag;
  final String? caption;

  /// 연체 표시일 때만 true (빨간 텍스트).
  final bool captionIsAlert;

  /// 화면에서 잠시 다르게 보여줄 때 (완료 후 사라지기 전 1초 등).
  final bool? checked;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isChecked = checked ?? task.isDone;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 20, 4),
        child: Row(
          children: [
            _CheckButton(
              checked: isChecked,
              onTap: onToggle == null ? null : () => onToggle!(!isChecked),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: textTheme.bodyLarge?.copyWith(
                        color: isChecked
                            ? AppColors.textDisabled
                            : AppColors.text,
                        decoration: isChecked
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: AppColors.textDisabled,
                      ),
                    ),
                    if (caption != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          caption!,
                          style: textTheme.bodySmall?.copyWith(
                            color: captionIsAlert && !isChecked
                                ? AppColors.overdue
                                : AppColors.textTertiary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (tag != null) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  tag!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CheckButton extends StatelessWidget {
  const _CheckButton({required this.checked, required this.onTap});

  final bool checked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: checked,
      button: true,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: checked ? AppColors.point : Colors.transparent,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: checked ? AppColors.point : AppColors.textDisabled,
                  width: 1.5,
                ),
              ),
              child: checked
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
