// Phase 1 — Reusable bottom sheet base widget (CLAUDE.md §13)
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/constants/colors.dart';

/// 標準 bottom sheet，帶 handle bar 和滑入動畫
class BottomSheetBase extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final double? maxHeight;
  final Color? borderTopColor;

  const BottomSheetBase({
    super.key,
    required this.child,
    this.padding,
    this.maxHeight,
    this.borderTopColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: maxHeight ?? MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(
            color: borderTopColor ?? AppColors.border,
            width: 1,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: padding ?? const EdgeInsets.fromLTRB(20, 8, 20, 44),
              child: child,
            ),
          ),
        ],
      ),
    ).animate().slideY(
          begin: 1,
          end: 0,
          duration: 300.ms,
          curve: const Cubic(0.25, 0.8, 0.25, 1),
        );
  }

  /// Show this sheet as a modal bottom sheet
  static Future<T?> show<T>({
    required BuildContext context,
    required Widget child,
    bool isDismissible = true,
    Color? borderTopColor,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      isDismissible: isDismissible,
      backgroundColor: Colors.transparent,
      builder: (_) => BottomSheetBase(
        borderTopColor: borderTopColor,
        child: child,
      ),
    );
  }
}
