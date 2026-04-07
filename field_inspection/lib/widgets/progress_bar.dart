// Phase 1 — Progress bar widget
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class AppProgressBar extends StatelessWidget {
  final double progress; // 0.0 ~ 1.0
  final Color? color;
  final double height;
  final String? label;

  const AppProgressBar({
    super.key,
    required this.progress,
    this.color,
    this.height = 4,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final barColor = color ?? tokens.success;
    final clamped = progress.clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(label!, style: TextStyle(fontSize: 11, color: tokens.textMuted)),
          const SizedBox(height: 4),
        ],
        ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: Stack(
            children: [
              Container(height: height, color: tokens.panelRaised),
              AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 400),
                widthFactor: clamped,
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: barColor,
                    borderRadius: BorderRadius.circular(height / 2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 進度文字 + 進度條的組合
class ProgressRow extends StatelessWidget {
  final int done;
  final int total;
  final Color? color;
  final double height;

  const ProgressRow({
    super.key,
    required this.done,
    required this.total,
    this.color,
    this.height = 6,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final progress = total == 0 ? 0.0 : done / total;
    final barColor = color ?? tokens.success;

    return Row(
      children: [
        Expanded(
          child: AppProgressBar(
            progress: progress,
            color: barColor,
            height: height,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '$done/$total',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: barColor,
            fontFamily: 'JetBrains Mono',
          ),
        ),
      ],
    );
  }
}
