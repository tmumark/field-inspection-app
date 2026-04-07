// Phase 1 — go_router configuration (CLAUDE.md §9)
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../screens/auth/login_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/home/new_case_screen.dart';
import '../screens/case/case_screen.dart';
import '../screens/case/shenb/shenb_list_screen.dart';
import '../screens/case/shenb/shenb_shoot_screen.dart';
import '../screens/case/ar/ar_list_screen.dart';
import '../screens/case/ar/ar_shoot_screen.dart';
import '../screens/case/stair/stair_setup_screen.dart';
import '../screens/case/stair/stair_check_screen.dart';
import '../screens/case/defect/defect_list_screen.dart';
import '../screens/case/defect/location_matrix_screen.dart';
import '../screens/case/defect/defect_shoot_screen.dart';
import '../screens/case/report/inspection_report_screen.dart';
import '../screens/case/export/export_screen.dart';
import '../providers/defect_provider.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/login',
  redirect: (context, state) {
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null; // Firebase not initialized, allow all routes
    }
    final isLoginPage = state.uri.path == '/login';
    if (user == null && !isLoginPage) return '/login';
    if (user != null && isLoginPage) return '/home';
    return null;
  },
  routes: [
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
    GoRoute(
      path: '/home/completed',
      builder: (context, state) => const CompletedCasesScreen(),
    ),
    GoRoute(
      path: '/new-case',
      builder: (context, state) => const NewCaseScreen(),
    ),
    GoRoute(
      path: '/case/:caseId',
      builder: (context, state) =>
          CaseScreen(caseId: state.pathParameters['caseId']!),
      routes: [
        // 申報
        GoRoute(
          path: 'shenb',
          builder: (context, state) =>
              ShenbListScreen(caseId: state.pathParameters['caseId']!),
        ),
        GoRoute(
          path: 'shenb/:slotIndex',
          builder: (context, state) => ShenbShootScreen(
            key: ValueKey(state.pathParameters['slotIndex']),
            caseId: state.pathParameters['caseId']!,
            slotIndex: int.parse(state.pathParameters['slotIndex']!),
          ),
        ),
        // AR
        GoRoute(
          path: 'ar',
          builder: (context, state) =>
              ArListScreen(caseId: state.pathParameters['caseId']!),
        ),
        GoRoute(
          path: 'ar/:slotId',
          builder: (context, state) => ArShootScreen(
            key: ValueKey(state.pathParameters['slotId']),
            caseId: state.pathParameters['caseId']!,
            slotId: state.pathParameters['slotId']!,
          ),
        ),
        // 樓梯
        GoRoute(
          path: 'stair-setup',
          builder: (context, state) =>
              StairSetupScreen(caseId: state.pathParameters['caseId']!),
        ),
        GoRoute(
          path: 'stair-check',
          builder: (context, state) =>
              StairCheckScreen(caseId: state.pathParameters['caseId']!),
        ),
        // 缺失
        GoRoute(
          path: 'defect',
          builder: (context, state) =>
              DefectListScreen(caseId: state.pathParameters['caseId']!),
        ),
        GoRoute(
          path: 'location-matrix',
          builder: (context, state) =>
              LocationMatrixScreen(caseId: state.pathParameters['caseId']!),
        ),
        GoRoute(
          path: 'defect/shoot',
          redirect: (context, state) {
            try {
              final container = ProviderScope.containerOf(
                context,
                listen: false,
              );
              final hasPendingEdit =
                  container.read(pendingEditFilenameProvider) != null;
              final hasPendingContext =
                  container.read(pendingDefectCategoryProvider) != null;
              final hasPendingLocation =
                  container.read(pendingDefectLocationProvider) != null;
              if (hasPendingEdit || hasPendingContext || hasPendingLocation) {
                return null;
              }
            } catch (_) {
              // fall through to list redirect
            }
            return '/case/${state.pathParameters['caseId']!}/defect';
          },
          builder: (context, state) =>
              DefectShootScreen(caseId: state.pathParameters['caseId']!),
        ),
        GoRoute(
          path: 'report',
          builder: (context, state) =>
              InspectionReportScreen(caseId: state.pathParameters['caseId']!),
        ),
        // 上傳 / 繳交
        GoRoute(
          path: 'export',
          builder: (context, state) =>
              ExportScreen(caseId: state.pathParameters['caseId']!),
        ),
        GoRoute(
          path: 'notes',
          builder: (context, state) =>
              CaseNotesScreen(caseId: state.pathParameters['caseId']!),
        ),
      ],
    ),
  ],
  errorBuilder: (context, state) => Scaffold(
    backgroundColor: const Color(0xFF0F1117),
    body: Center(
      child: Text(
        '頁面不存在：${state.uri}',
        style: const TextStyle(color: Colors.white70),
      ),
    ),
  ),
);
