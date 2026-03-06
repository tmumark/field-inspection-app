// Phase 2 — Defects tree admin page
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/colors.dart';
import '../providers/admin_providers.dart';
import '../widgets/defect_tree_widget.dart';

class DefectsPage extends ConsumerStatefulWidget {
  const DefectsPage({super.key});

  @override
  ConsumerState<DefectsPage> createState() => _DefectsPageState();
}

class _DefectsPageState extends ConsumerState<DefectsPage> {
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    // Seed once on first render (no-op if data exists)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_seeded) {
        _seeded = true;
        ref.read(adminServiceProvider).seedDefectTreeIfEmpty().catchError((_) {
          // Firebase not initialised — ignore
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final treeAsync = ref.watch(defectTreeProvider);
    final nodeCount = treeAsync.valueOrNull
            ?.expand((n) => [n, ...n.children.expand((c) => [c, ...c.children])])
            .length ??
        0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Page header ────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '缺失選單管理',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.webText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'H2 類 · 共 $nodeCount 個節點',
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.webText3),
                    ),
                  ],
                ),
              ),
              // Add L1 FAB
              ElevatedButton.icon(
                onPressed: () => _showAddL1Dialog(context),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('新增類別'),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // ── Usage hint ─────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.webBlueBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: AppColors.webBlue.withValues(alpha: 0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline,
                    size: 16, color: AppColors.webBlue),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '雙擊節點名稱可以直接重新命名　·　點擊 ＋ 新增子項目　·　點擊刪除圖示移除節點',
                    style: TextStyle(fontSize: 12, color: AppColors.webBlue),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Tree ───────────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              color: AppColors.webSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.webBorder),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: const DefectTreeWidget(),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddL1Dialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.webSurface,
        title: const Text('新增L1類別',
            style: TextStyle(
                fontWeight: FontWeight.w900, color: AppColors.webText)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: '類別名稱'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;

              final roots = ref.read(defectTreeProvider).valueOrNull ?? [];
              final order = roots.isEmpty ? 1 : roots.last.order + 1;

              await ref.read(adminServiceProvider).addDefectNode(
                    name: name,
                    order: order,
                  );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('新增'),
          ),
        ],
      ),
    );
  }
}
