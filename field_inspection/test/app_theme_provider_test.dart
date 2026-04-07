import 'package:field_inspection/core/theme/app_theme.dart';
import 'package:field_inspection/providers/app_theme_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('app theme defaults to light dashboard and persists toggle', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(appThemeModeProvider), AppThemeMode.lightDashboard);

    await container.read(appThemeModeProvider.notifier).toggle();
    expect(container.read(appThemeModeProvider), AppThemeMode.darkField);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('mobile_app_theme_mode_v1'), 'darkField');
  });

  test('app theme hydrates persisted mode', () async {
    SharedPreferences.setMockInitialValues({
      'mobile_app_theme_mode_v1': 'darkField',
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);

    for (var i = 0; i < 10; i++) {
      if (container.read(appThemeModeProvider) == AppThemeMode.darkField) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    expect(container.read(appThemeModeProvider), AppThemeMode.darkField);
  });
}
