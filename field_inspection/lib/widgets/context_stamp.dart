import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class ContextStamp extends StatelessWidget {
  final String label;
  final String value;
  final bool locked;
  final IconData? icon;

  const ContextStamp({
    super.key,
    required this.label,
    required this.value,
    this.locked = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: locked ? tokens.tableCellActive : tokens.panelRaised,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: locked ? tokens.accent : tokens.stroke),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 15,
              color: locked ? tokens.accent : tokens.textMuted,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                    color: tokens.textSubtle,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: tokens.text,
                  ),
                ),
              ],
            ),
          ),
          if (locked)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Icon(Icons.lock_outline, size: 14, color: tokens.accent),
            ),
        ],
      ),
    );
  }
}
