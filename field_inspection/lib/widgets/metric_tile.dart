import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String? caption;
  final IconData? icon;
  final Color? accent;
  final bool compact;

  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.icon,
    this.accent,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final tone = accent ?? tokens.accent;
    return Container(
      padding: EdgeInsets.fromLTRB(compact ? 0 : 2, 0, 0, 0),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: tone, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (icon != null)
                Icon(icon, size: 16, color: tone)
              else
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: tone,
                    shape: BoxShape.circle,
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.2,
                    fontWeight: FontWeight.w800,
                    color: tokens.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: compact ? 18 : 24,
              height: 1,
              fontWeight: FontWeight.w900,
              color: tokens.text,
            ),
          ),
          if (caption != null && !compact) ...[
            const SizedBox(height: 6),
            Text(
              caption!,
              style: TextStyle(fontSize: 11, color: tokens.textSubtle),
            ),
          ],
        ],
      ),
    );
  }
}
