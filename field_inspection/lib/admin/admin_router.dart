// Phase 2 — GoRouter for web admin (ShellRoute + 3 pages)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../screens/auth/login_screen.dart';
import 'layout/admin_scaffold.dart';
import 'pages/cases_page.dart';
import 'pages/accounts_page.dart';
import 'pages/defects_page.dart';

final GoRouter adminRouter = GoRouter(
  initialLocation: '/admin/cases',
  redirect: (context, state) async {
    // Guard: Firebase may not be initialized in dev — skip auth if so
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null; // Firebase not initialized, allow all routes
    }
    final path = state.uri.path;
    final isLoginPage = path == '/login';
    if (user == null && !isLoginPage) return '/login';
    if (user != null) {
      final isAdminPath = path.startsWith('/admin');
      if (isAdminPath) {
        try {
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
          final isAdmin = userDoc.data()?['isAdmin'] == true;
          if (!isAdmin) return '/login';
        } catch (_) {
          return '/login';
        }
      }
      if (isLoginPage) return '/admin/cases';
    }
    return null;
  },
  routes: [
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    ShellRoute(
      builder: (context, state, child) => AdminScaffold(child: child),
      routes: [
        GoRoute(
          path: '/admin/cases',
          builder: (context, state) => const CasesPage(),
        ),
        GoRoute(
          path: '/admin/accounts',
          builder: (context, state) => const AccountsPage(),
        ),
        GoRoute(
          path: '/admin/defects',
          builder: (context, state) => const DefectsPage(),
        ),
      ],
    ),
  ],
  errorBuilder: (context, state) => Scaffold(
    backgroundColor: const Color(0xFFF5F4F0),
    body: Center(
      child: Text(
        '頁面不存在：${state.uri}',
        style: const TextStyle(color: Color(0xFF1A1816)),
      ),
    ),
  ),
);
