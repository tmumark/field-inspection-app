import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class ActionRail extends StatelessWidget {
  final Widget primary;
  final List<Widget> secondary;
  final double spacing;

  const ActionRail({
    super.key,
    required this.primary,
    this.secondary = const [],
    this.spacing = 8,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tokens.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.stroke),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (secondary.isNotEmpty) ...[
            Row(
              children: [
                for (var i = 0; i < secondary.length; i++) ...[
                  Expanded(child: secondary[i]),
                  if (i != secondary.length - 1) SizedBox(width: spacing),
                ],
              ],
            ),
            SizedBox(height: spacing),
          ],
          SizedBox(width: double.infinity, child: primary),
        ],
      ),
    );
  }
}
