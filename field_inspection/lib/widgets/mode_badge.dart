// Phase 1 — Mode badge widget
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../models/case_model.dart';

class ModeBadge extends StatelessWidget {
  final CaseMode mode;
  final bool small;

  const ModeBadge({super.key, required this.mode, this.small = false});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final isPublic = mode == CaseMode.public;
    final label = isPublic ? '公共安全' : '簡易';
    final color = isPublic ? tokens.warning : tokens.info;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 6 : 8,
        vertical: small ? 1 : 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: small ? 9 : 11,
          fontWeight: FontWeight.w900,
          color: color,
          fontFamily: 'JetBrains Mono',
        ),
      ),
    );
  }
}
