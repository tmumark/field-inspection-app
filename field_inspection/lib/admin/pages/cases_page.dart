// Phase 2 — Cases admin page
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/colors.dart';
import '../../models/case_model.dart';
import '../providers/admin_providers.dart';
import '../widgets/case_detail_panel.dart';
import '../widgets/excel_import_dialog.dart';
import '../widgets/web_stat_card.dart';
import '../widgets/web_status_pill.dart';

class CasesPage extends ConsumerWidget {
  const CasesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);

    return Stack(
      children: [
        // Main content
        SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Page header ─────────────────────────────────────
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '案件管理',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: AppColors.webText,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          '查看所有外勤人員的案件狀態與進度',
                          style: TextStyle(
                              fontSize: 13, color: AppColors.webText3),
                        ),
                      ],
                    ),
                  ),
                  // Import button
                  OutlinedButton.icon(
                    onPressed: () => showDialog(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => const ExcelImportDialog(),
                    ),
                    icon: const Icon(Icons.upload_file, size: 16),
                    label: const Text('批次匯入'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.webText,
                      side: const BorderSide(color: AppColors.webBorder),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // New case button
                  ElevatedButton.icon(
                    onPressed: () => _showNewCaseDialog(context, ref),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('新增案件'),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // ── Stats row ───────────────────────────────────────
              IntrinsicHeight(
                child: Row(
                  children: [
                    WebStatCard(
                      label: '進行中',
                      value: '${stats.active}',
                      icon: Icons.sync,
                      color: AppColors.webBlue,
                      bgColor: AppColors.webBlueBg,
                    ),
                    const SizedBox(width: 12),
                    WebStatCard(
                      label: '已完成',
                      value: '${stats.completed}',
                      icon: Icons.check_circle_outline,
                      color: AppColors.webGreen,
                      bgColor: AppColors.webGreenBg,
                    ),
                    const SizedBox(width: 12),
                    WebStatCard(
                      label: '待指派',
                      value: '${stats.unassigned}',
                      icon: Icons.person_add_disabled,
                      color: AppColors.webYellow,
                      bgColor: AppColors.webYellowBg,
                    ),
                    const SizedBox(width: 12),
                    WebStatCard(
                      label: '案件總數',
                      value: '${stats.total}',
                      icon: Icons.folder_copy_outlined,
                      color: AppColors.webAccent,
                      bgColor: AppColors.webAccent.withValues(alpha: 0.1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Filter bar ──────────────────────────────────────
              const _FilterBar(),
              const SizedBox(height: 16),

              // ── Table ───────────────────────────────────────────
              const _CasesTable(),
            ],
          ),
        ),

        // Slide-in detail panel (overlay)
        const CaseDetailPanel(),
      ],
    );
  }

  void _showNewCaseDialog(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController();
    final dateCtrl = TextEditingController();
    CaseMode mode = CaseMode.simple;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: AppColors.webSurface,
          title: const Text('新增案件',
              style: TextStyle(
                  fontWeight: FontWeight.w900, color: AppColors.webText)),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '案件名稱 *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: dateCtrl,
                  decoration:
                      const InputDecoration(labelText: '檢查日期（YYYY-MM-DD）'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<CaseMode>(
                  initialValue: mode,
                  items: const [
                    DropdownMenuItem(
                        value: CaseMode.simple, child: Text('簡易')),
                    DropdownMenuItem(
                        value: CaseMode.public, child: Text('公共安全')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlgState(() => mode = v);
                  },
                  decoration: const InputDecoration(labelText: '案件模式'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final newCase = CaseModel(
                  id: '',
                  name: name,
                  inspectionDate: dateCtrl.text.trim().isNotEmpty
                      ? dateCtrl.text.trim()
                      : null,
                  mode: mode,
                  assignedTo: '',
                  status: CaseStatus.active,
                  createdAt: DateTime.now().toIso8601String(),
                );
                await ref.read(adminServiceProvider).createCase(newCase);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('新增'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Filter bar ────────────────────────────────────────────────────────

class _FilterBar extends ConsumerWidget {
  const _FilterBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(activeUsersProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.webSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.webBorder),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
          // Search
          SizedBox(
            width: 200,
            child: TextField(
              decoration: const InputDecoration(
                hintText: '搜尋案號或案名…',
                prefixIcon:
                    Icon(Icons.search, size: 18, color: AppColors.webText3),
                isDense: true,
              ),
              onChanged: (v) =>
                  ref.read(caseSearchQueryProvider.notifier).state = v,
            ),
          ),
          const SizedBox(width: 12),

          // Status filter
          DropdownButton<String?>(
            value: ref.watch(caseStatusFilterProvider),
            hint: const Text('全部狀態',
                style: TextStyle(fontSize: 13, color: AppColors.webText2)),
            items: [
              const DropdownMenuItem<String?>(
                  value: null, child: Text('全部狀態')),
              ...CaseStatus.values.map((s) => DropdownMenuItem(
                    value: s.name,
                    child: Text(_statusLabel(s)),
                  )),
            ],
            onChanged: (v) =>
                ref.read(caseStatusFilterProvider.notifier).state = v,
          ),
          const SizedBox(width: 12),

          // Assignee filter
          DropdownButton<String?>(
            value: ref.watch(caseAssigneeFilterProvider),
            hint: const Text('全部人員',
                style: TextStyle(fontSize: 13, color: AppColors.webText2)),
            items: [
              const DropdownMenuItem<String?>(
                  value: null, child: Text('全部人員')),
              ...users.map((u) => DropdownMenuItem(
                    value: u.uid,
                    child: Text(u.displayName),
                  )),
            ],
            onChanged: (v) =>
                ref.read(caseAssigneeFilterProvider.notifier).state = v,
          ),
          const SizedBox(width: 8),

          // Clear filters
          TextButton.icon(
            onPressed: () {
              ref.read(caseSearchQueryProvider.notifier).state = '';
              ref.read(caseStatusFilterProvider.notifier).state = null;
              ref.read(caseAssigneeFilterProvider.notifier).state = null;
            },
            icon: const Icon(Icons.clear_all, size: 16),
            label: const Text('清除'),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.webText3),
          ),
        ],
        ),
      ),
    );
  }

  String _statusLabel(CaseStatus s) => switch (s) {
        CaseStatus.active => '進行中',
        CaseStatus.submitted => '已繳交',
        CaseStatus.completed => '已完成',
      };
}

// ── Cases table ───────────────────────────────────────────────────────

class _CasesTable extends ConsumerWidget {
  const _CasesTable();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final casesAsync = ref.watch(allCasesAdminProvider);
    final filtered = ref.watch(filteredCasesProvider);
    final users = ref.watch(allUsersProvider).valueOrNull ?? [];

    return casesAsync.when(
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
      data: (_) {
        if (filtered.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(48),
            alignment: Alignment.center,
            child: const Text('沒有符合條件的案件',
                style: TextStyle(color: AppColors.webText3)),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: AppColors.webSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.webBorder),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor:
                    WidgetStateProperty.all(AppColors.webBg),
                headingTextStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.webText3),
                dataTextStyle: const TextStyle(
                    fontSize: 13, color: AppColors.webText),
                columnSpacing: 24,
                rows: filtered.map((c) {
                  final assigneeName = users
                      .where((u) => u.uid == c.assignedTo)
                      .map((u) => u.displayName)
                      .firstOrNull;

                  return DataRow(
                    onSelectChanged: (_) => ref
                        .read(selectedCaseIdProvider.notifier)
                        .state = c.id,
                    cells: [
                      DataCell(Text(
                        c.caseNumber ?? '—',
                        style: const TextStyle(
                            fontFamily: 'JetBrains Mono',
                            fontSize: 12,
                            color: AppColors.webText3),
                      )),
                      DataCell(
                        SizedBox(
                          width: 180,
                          child: Text(
                            c.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      DataCell(Text(
                        c.inspectionDate ?? c.createdAt.substring(0, 10),
                      )),
                      DataCell(Text(
                        assigneeName ?? '（未指派）',
                        style: TextStyle(
                          color: assigneeName != null
                              ? AppColors.webText
                              : AppColors.webText3,
                        ),
                      )),
                      DataCell(WebStatusPill(status: c.status)),
                    ],
                  );
                }).toList(),
                columns: const [
                  DataColumn(label: Text('案號')),
                  DataColumn(label: Text('案件名稱')),
                  DataColumn(label: Text('檢查日期')),
                  DataColumn(label: Text('指派人員')),
                  DataColumn(label: Text('狀態')),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
