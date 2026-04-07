import 'package:field_inspection/core/theme/app_theme.dart';
import 'package:field_inspection/providers/app_theme_provider.dart';
import 'package:field_inspection/widgets/app_theme_toggle_button.dart';
import 'package:field_inspection/widgets/context_stamp.dart';
import 'package:field_inspection/widgets/inspection_table_cell.dart';
import 'package:field_inspection/widgets/line_filter_chip.dart';
import 'package:field_inspection/widgets/metric_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpThemedWidget(
    WidgetTester tester,
    Widget child, {
    AppThemeMode mode = AppThemeMode.lightDashboard,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildMobileTheme(mode),
        home: Scaffold(body: Center(child: child)),
      ),
    );
  }

  testWidgets('theme toggle button flips theme mode', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: _ThemeToggleHarness()));

    expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

    await tester.tap(find.byType(AppThemeToggleButton));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
  });

  testWidgets('design widgets render in light dashboard theme', (tester) async {
    await pumpThemedWidget(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          MetricTile(label: '總數', value: '18', caption: '摘要'),
          SizedBox(height: 8),
          LineFilterChip(label: 'A棟', value: '4', selected: true),
          SizedBox(height: 8),
          ContextStamp(label: '目前位置', value: 'A棟 / A梯 / 3F', locked: true),
          SizedBox(height: 8),
          SizedBox(
            width: 140,
            height: 80,
            child: InspectionTableCell(
              label: '3F',
              photoCount: 2,
              state: InspectionCellState.issue,
            ),
          ),
        ],
      ),
    );

    expect(find.text('總數'), findsOneWidget);
    expect(find.text('A棟'), findsOneWidget);
    expect(find.text('目前位置'), findsOneWidget);
    expect(find.text('有缺失'), findsOneWidget);
  });
}

class _ThemeToggleHarness extends ConsumerWidget {
  const _ThemeToggleHarness();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appThemeModeProvider);
    return MaterialApp(
      theme: buildMobileTheme(mode),
      home: const Scaffold(body: Center(child: AppThemeToggleButton())),
    );
  }
}
