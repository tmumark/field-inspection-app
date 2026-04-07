import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../providers/app_theme_provider.dart';

class AppHandednessToggleButton extends ConsumerWidget {
  final EdgeInsetsGeometry padding;

  const AppHandednessToggleButton({
    super.key,
    this.padding = const EdgeInsets.only(right: 8),
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handedness = ref.watch(appHandednessProvider);
    final tokens = context.appTheme;
    final isRight = handedness == AppHandedness.right;
    return Padding(
      padding: padding,
      child: IconButton(
        tooltip: isRight ? '切換左手操作模式' : '切換右手操作模式',
        style: IconButton.styleFrom(
          backgroundColor: tokens.panel,
          foregroundColor: tokens.textMuted,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: tokens.stroke),
          ),
        ),
        onPressed: () => ref.read(appHandednessProvider.notifier).toggle(),
        icon: Icon(
          isRight ? Icons.pan_tool_alt_outlined : Icons.front_hand_outlined,
          size: 18,
        ),
      ),
    );
  }
}
