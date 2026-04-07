import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'admin/admin_router.dart';
import 'core/constants/colors.dart';
import 'core/theme/app_theme.dart';
import 'core/router.dart';
import 'core/services/upload_queue.dart';
import 'firebase_options.dart';
import 'providers/app_theme_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (!kIsWeb) {
    // 鎖定直向（手機限定）
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    // 設定狀態列樣式
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );

    // 初始化上傳佇列（手機限定）
    UploadQueue.instance.init();
  }

  runApp(const ProviderScope(child: FieldInspectionApp()));
}

class FieldInspectionApp extends ConsumerWidget {
  const FieldInspectionApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appThemeMode = ref.watch(appThemeModeProvider);
    return MaterialApp.router(
      title: kIsWeb ? '現場紀錄 管理後台' : '現場紀錄',
      debugShowCheckedModeBanner: false,
      theme: kIsWeb ? buildWebTheme() : buildMobileTheme(appThemeMode),
      routerConfig: kIsWeb ? adminRouter : appRouter,
    );
  }
}
