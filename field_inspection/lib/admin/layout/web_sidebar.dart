// Phase 2 — 240px fixed dark sidebar
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/colors.dart';

class WebSidebar extends StatelessWidget {
  const WebSidebar({super.key});

  @override
  Widget build(BuildContext context) {
    final currentPath = GoRouterState.of(context).uri.path;

    return Container(
      width: 240,
      color: AppColors.webSidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Logo / title ──────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.webAccent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.camera_alt,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(height: 12),
                const Text(
                  '現場紀錄',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Text(
                  '管理後台',
                  style: TextStyle(
                    color: Color(0xFF9C9690),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          // ── Section label ─────────────────────────────────────
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'MENU',
              style: TextStyle(
                color: Color(0xFF555C78),
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ),

          // ── Nav items ─────────────────────────────────────────
          _NavItem(
            icon: Icons.folder_open,
            label: '案件管理',
            path: '/admin/cases',
            currentPath: currentPath,
          ),
          _NavItem(
            icon: Icons.people_outline,
            label: '外勤帳號',
            path: '/admin/accounts',
            currentPath: currentPath,
          ),
          _NavItem(
            icon: Icons.account_tree_outlined,
            label: '缺失選單',
            path: '/admin/defects',
            currentPath: currentPath,
          ),

          const Spacer(),

          // ── Sign out ──────────────────────────────────────────
          const Divider(color: Color(0xFF2E2A26), height: 1),
          _SignOutTile(),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// ── Nav item ─────────────────────────────────────────────────────────

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String path;
  final String currentPath;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.path,
    required this.currentPath,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = currentPath.startsWith(path);
    return InkWell(
      onTap: () => context.go(path),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.webAccent.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: isActive ? AppColors.webAccent : const Color(0xFF9C9690),
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight:
                    isActive ? FontWeight.w700 : FontWeight.normal,
                color: isActive ? Colors.white : const Color(0xFF9C9690),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Sign-out tile ─────────────────────────────────────────────────────

class _SignOutTile extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {
          // Firebase not initialised — skip
        }
        if (context.mounted) context.go('/login');
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: const Row(
          children: [
            Icon(Icons.logout, size: 18, color: Color(0xFF9C9690)),
            SizedBox(width: 12),
            Text(
              '登出',
              style: TextStyle(fontSize: 14, color: Color(0xFF9C9690)),
            ),
          ],
        ),
      ),
    );
  }
}
