import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class LineFilterChip extends StatelessWidget {
  final String label;
  final String? value;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final IconData? icon;

  const LineFilterChip({
    super.key,
    required this.label,
    this.value,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final strokeColor = selected ? tokens.accent : tokens.stroke;
    final background = selected ? tokens.tableCellActive : tokens.panel;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: strokeColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected ? tokens.accent : tokens.textMuted,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? tokens.text : tokens.textMuted,
              ),
            ),
            if (value != null && value!.trim().isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: selected ? tokens.panel : tokens.panelRaised,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: strokeColor),
                ),
                child: Text(
                  value!,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: selected ? tokens.accent : tokens.textSubtle,
                    fontFamily: 'JetBrains Mono',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
