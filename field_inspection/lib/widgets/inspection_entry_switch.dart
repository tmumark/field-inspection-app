import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

enum InspectionEntryMode { defect, matrix }

class InspectionEntrySwitch extends StatelessWidget {
  final InspectionEntryMode current;
  final VoidCallback? onDefectTap;
  final VoidCallback? onMatrixTap;

  const InspectionEntrySwitch({
    super.key,
    required this.current,
    this.onDefectTap,
    this.onMatrixTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Row(
      mainAxisSize: MainAxisSize.max,
      children: [
        Expanded(
          child: _EntryTab(
            label: '缺失登記',
            selected: current == InspectionEntryMode.defect,
            onTap: onDefectTap,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            '/',
            style: TextStyle(
              color: tokens.textSubtle,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: _EntryTab(
            label: '位置巡檢',
            selected: current == InspectionEntryMode.matrix,
            onTap: onMatrixTap,
          ),
        ),
      ],
    );
  }
}

class _EntryTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _EntryTab({
    required this.label,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Text(
          label,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? tokens.text : tokens.textMuted,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
