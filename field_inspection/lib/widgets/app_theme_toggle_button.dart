import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_theme.dart';
import '../providers/app_theme_provider.dart';

class AppThemeToggleButton extends ConsumerWidget {
  final EdgeInsetsGeometry padding;

  const AppThemeToggleButton({
    super.key,
    this.padding = const EdgeInsets.only(right: 8),
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appThemeModeProvider);
    final tokens = context.appTheme;
    final isLight = mode == AppThemeMode.lightDashboard;
    return Padding(
      padding: padding,
      child: IconButton(
        tooltip: isLight ? '切換深色現場模式' : '切換奶油白儀表板模式',
        style: IconButton.styleFrom(
          backgroundColor: tokens.panel,
          foregroundColor: tokens.textMuted,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: tokens.stroke),
          ),
        ),
        onPressed: () => ref.read(appThemeModeProvider.notifier).toggle(),
        icon: Icon(
          isLight ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
          size: 18,
        ),
      ),
    );
  }
}
