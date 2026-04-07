import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class SegmentedModeOption<T> {
  final T value;
  final String label;
  final String? counter;

  const SegmentedModeOption({
    required this.value,
    required this.label,
    this.counter,
  });
}

class SegmentedModeBar<T> extends StatelessWidget {
  final T value;
  final List<SegmentedModeOption<T>> options;
  final ValueChanged<T> onChanged;

  const SegmentedModeBar({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: tokens.panelRaised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.stroke),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _SegmentButton<T>(
                  option: option,
                  selected: option.value == value,
                  onTap: () => onChanged(option.value),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SegmentButton<T> extends StatelessWidget {
  final SegmentedModeOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? tokens.panel : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? tokens.accent : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                option.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? tokens.text : tokens.textMuted,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
            if (option.counter != null) ...[
              const SizedBox(width: 6),
              Text(
                option.counter!,
                style: TextStyle(
                  color: selected ? tokens.accent : tokens.textSubtle,
                  fontWeight: FontWeight.w800,
                  fontSize: 10,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
