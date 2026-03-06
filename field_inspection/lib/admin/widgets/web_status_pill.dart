// Phase 2 — Coloured status pill (案件狀態)
import 'package:flutter/material.dart';
import '../../core/constants/colors.dart';
import '../../models/case_model.dart';

class WebStatusPill extends StatelessWidget {
  final CaseStatus status;
  const WebStatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = switch (status) {
      CaseStatus.active    => ('進行中', AppColors.webBlue,   AppColors.webBlueBg),
      CaseStatus.submitted => ('已繳交', AppColors.webYellow, AppColors.webYellowBg),
      CaseStatus.completed => ('已完成', AppColors.webGreen,  AppColors.webGreenBg),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

/// Text-only pill (e.g. for unassigned)
class WebTextPill extends StatelessWidget {
  final String label;
  final Color fg;
  final Color bg;
  const WebTextPill({
    super.key,
    required this.label,
    required this.fg,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}
