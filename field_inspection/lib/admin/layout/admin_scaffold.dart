// Phase 2 — AdminScaffold: sidebar + topbar + content
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/colors.dart';
import 'web_sidebar.dart';

class AdminScaffold extends StatelessWidget {
  final Widget child;
  const AdminScaffold({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.webBg,
      body: Row(
        children: [
          // 240px fixed dark sidebar
          const WebSidebar(),
          // Main content area
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 56px topbar
                _AdminTopBar(),
                // Page content
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Top bar ───────────────────────────────────────────────────────────

class _AdminTopBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    final title = _titleForPath(path);

    return Container(
      height: 56,
      decoration: const BoxDecoration(
        color: AppColors.webSurface,
        border: Border(
          bottom: BorderSide(color: AppColors.webBorder),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.webText,
            ),
          ),
          const Spacer(),
          // User avatar
          _UserAvatar(),
        ],
      ),
    );
  }

  String _titleForPath(String path) {
    if (path.startsWith('/admin/cases')) return '案件管理';
    if (path.startsWith('/admin/accounts')) return '外勤帳號管理';
    if (path.startsWith('/admin/defects')) return '缺失選單管理';
    return '管理後台';
  }
}

class _UserAvatar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: AppColors.webAccent.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.person_outline,
        size: 18,
        color: AppColors.webAccent,
      ),
    );
  }
}
