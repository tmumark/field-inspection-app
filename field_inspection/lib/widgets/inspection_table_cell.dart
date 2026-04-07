import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

enum InspectionCellState { idle, done, issue, active, disabled }

class InspectionTableCell extends StatelessWidget {
  final String label;
  final int photoCount;
  final InspectionCellState state;
  final VoidCallback? onTap;

  const InspectionTableCell({
    super.key,
    required this.label,
    this.photoCount = 0,
    this.state = InspectionCellState.idle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final palette = switch (state) {
      InspectionCellState.done => (tokens.tableCellDone, tokens.success),
      InspectionCellState.issue => (tokens.tableCellIssue, tokens.danger),
      InspectionCellState.active => (tokens.tableCellActive, tokens.accent),
      InspectionCellState.disabled => (tokens.panelRaised, tokens.textSubtle),
      InspectionCellState.idle => (tokens.tableCellIdle, tokens.strokeStrong),
    };
    return InkWell(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxHeight < 92;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 10,
              vertical: compact ? 8 : 10,
            ),
            decoration: BoxDecoration(
              color: palette.$1,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.$2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: compact ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 11 : 12,
                      fontWeight: FontWeight.w800,
                      color: tokens.text,
                      height: 1.15,
                    ),
                  ),
                ),
                SizedBox(height: compact ? 4 : 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _stateLabel(state),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 9 : 10,
                          fontWeight: FontWeight.w800,
                          color: palette.$2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$photoCount',
                      style: TextStyle(
                        fontSize: compact ? 10 : 11,
                        fontWeight: FontWeight.w900,
                        color: palette.$2,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _stateLabel(InspectionCellState state) {
    switch (state) {
      case InspectionCellState.done:
        return '已檢';
      case InspectionCellState.issue:
        return '有缺失';
      case InspectionCellState.active:
        return '目前格';
      case InspectionCellState.disabled:
        return '不可用';
      case InspectionCellState.idle:
        return '未檢';
    }
  }
}
