import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class TopFunctionDock extends StatelessWidget {
  final String label;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const TopFunctionDock({
    super.key,
    required this.label,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(12, 10, 12, 10),
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      decoration: BoxDecoration(
        color: tokens.panel,
        border: Border(
          top: BorderSide(color: tokens.stroke),
          bottom: BorderSide(color: tokens.stroke),
        ),
      ),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: tokens.textSubtle,
                  fontFamily: 'JetBrains Mono',
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
              const Spacer(),
              trailing ?? const SizedBox.shrink(),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class BottomActionDock extends StatelessWidget {
  final String label;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const BottomActionDock({
    super.key,
    required this.label,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 14),
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      decoration: BoxDecoration(
        color: tokens.canvas,
        border: Border(top: BorderSide(color: tokens.stroke)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: tokens.isLight ? 0.06 : 0.18),
            blurRadius: tokens.isLight ? 8 : 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: padding,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: tokens.textSubtle,
                fontFamily: 'JetBrains Mono',
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}
