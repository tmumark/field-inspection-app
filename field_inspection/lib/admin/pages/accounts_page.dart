// Phase 2 — Accounts admin page
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/colors.dart';
import '../../models/field_user.dart';
import '../providers/admin_providers.dart';

class AccountsPage extends ConsumerWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(allUsersProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Page header ──────────────────────────────────────────
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '外勤帳號管理',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.webText,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '管理外勤人員帳號，新增或停用帳號',
                      style:
                          TextStyle(fontSize: 13, color: AppColors.webText3),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _showNewAccountDialog(context, ref),
                icon: const Icon(Icons.person_add, size: 16),
                label: const Text('新增人員'),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // ── Staff card grid ──────────────────────────────────────
          usersAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(color: AppColors.webAccent),
              ),
            ),
            error: (e, _) => Center(
              child: Text('載入失敗：$e',
                  style: const TextStyle(color: AppColors.webRed)),
            ),
            data: (users) {
              if (users.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(48),
                    child: Text('尚無外勤人員帳號',
                        style: TextStyle(color: AppColors.webText3)),
                  ),
                );
              }
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: users
                    .map((u) => _StaffCard(user: u))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showNewAccountDialog(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final pwCtrl = TextEditingController();
    bool creating = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: AppColors.webSurface,
          title: const Text(
            '新增外勤人員',
            style: TextStyle(
                fontWeight: FontWeight.w900, color: AppColors.webText),
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '姓名 *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: '電子信箱 *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pwCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: '初始密碼 *'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: creating ? null : () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: creating
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final email = emailCtrl.text.trim();
                      final pw = pwCtrl.text;
                      if (name.isEmpty || email.isEmpty || pw.isEmpty) return;

                      setDlgState(() => creating = true);
                      try {
                        await ref.read(adminServiceProvider).createFieldUser(
                              displayName: name,
                              email: email,
                              password: pw,
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        setDlgState(() => creating = false);
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('建立失敗：$e')),
                          );
                        }
                      }
                    },
              child: creating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('建立帳號'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Staff card ────────────────────────────────────────────────────────

class _StaffCard extends ConsumerWidget {
  final FieldUser user;
  const _StaffCard({required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Parse avatar hex color
    Color avatarColor = AppColors.webAccent;
    try {
      final hex = user.resolvedAvatarColor.replaceAll('#', '');
      avatarColor = Color(int.parse('FF$hex', radix: 16));
    } catch (_) {}

    return Container(
      width: 300,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.webSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: user.isActive ? AppColors.webBorder : AppColors.webBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar + name row
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: avatarColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    user.initials,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: avatarColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.webText,
                      ),
                    ),
                    Text(
                      user.email,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.webText3),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // Status tag
              _StatusTag(isActive: user.isActive),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.webBorder),
          const SizedBox(height: 12),

          // Created date
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined,
                  size: 13, color: AppColors.webText3),
              const SizedBox(width: 6),
              Text(
                '建立於 ${_fmtDate(user.createdAt)}',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.webText3),
              ),
              const Spacer(),
              // Enable / Disable button
              InkWell(
                onTap: () async {
                  if (user.isActive) {
                    final confirm = await _confirmDisable(context);
                    if (confirm != true) return;
                    await ref
                        .read(adminServiceProvider)
                        .disableUser(user.uid);
                  } else {
                    await ref
                        .read(adminServiceProvider)
                        .enableUser(user.uid);
                  }
                },
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 6, vertical: 3),
                  child: Text(
                    user.isActive ? '停用' : '啟用',
                    style: TextStyle(
                      fontSize: 12,
                      color: user.isActive
                          ? AppColors.webRed
                          : AppColors.webGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirmDisable(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.webSurface,
        title: const Text('確認停用',
            style: TextStyle(
                fontWeight: FontWeight.w900, color: AppColors.webText)),
        content: Text('確定要停用「${user.displayName}」的帳號嗎？停用後該帳號將無法登入。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.webRed,
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('停用'),
          ),
        ],
      ),
    );
  }

  String _fmtDate(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.year}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }
}

class _StatusTag extends StatelessWidget {
  final bool isActive;
  const _StatusTag({required this.isActive});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isActive ? AppColors.webGreenBg : AppColors.webBorder,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isActive ? '啟用中' : '已停用',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: isActive ? AppColors.webGreen : AppColors.webText3,
        ),
      ),
    );
  }
}
