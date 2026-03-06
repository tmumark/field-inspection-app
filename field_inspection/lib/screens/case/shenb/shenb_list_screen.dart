// Phase 1 — 申報清單 Screen
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/colors.dart';
import '../../../models/shenb_slot.dart';
import '../../../providers/shenb_provider.dart';
import '../../../widgets/progress_bar.dart';

class ShenbListScreen extends ConsumerWidget {
  final String caseId;
  const ShenbListScreen({super.key, required this.caseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slots = ref.watch(shenbSlotsProvider(caseId));
    final notifier = ref.read(shenbSlotsProvider(caseId).notifier);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/$caseId'),
        ),
        title: const Text('申報',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      ),
      body: Column(
        children: [
          // Progress
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: ProgressRow(
              done: notifier.doneCount,
              total: notifier.totalCount,
              color: AppColors.green,
              height: 6,
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
              itemCount: slots.length,
              onReorder: (oldIndex, newIndex) =>
                  ref.read(shenbSlotsProvider(caseId).notifier)
                      .reorderSlots(oldIndex, newIndex),
              itemBuilder: (ctx, i) => _ShenbSlotTile(
                key: ValueKey(slots[i].index),
                slot: slots[i],
                onRename: (newName) {
                  ref
                      .read(shenbSlotsProvider(caseId).notifier)
                      .renameslot(slots[i].index, newName);
                  ref
                      .read(shenbPhotosProvider(caseId).notifier)
                      .renameSlotFilenames(
                        slotIndex: slots[i].index,
                        newSlotName: newName,
                      );
                },
                onShoot: () =>
                    context.go('/case/$caseId/shenb/${slots[i].index}'),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSlotDialog(context, ref),
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('新增項目',
            style: TextStyle(fontWeight: FontWeight.w900)),
      ),
    );
  }

  Future<void> _showAddSlotDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('新增拍攝項目',
            style: TextStyle(
                color: AppColors.text, fontWeight: FontWeight.w900)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: AppColors.text),
          decoration: const InputDecoration(
            hintText: '項目名稱',
            hintStyle: TextStyle(color: AppColors.text3),
            enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.border)),
            focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.green)),
          ),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消',
                style: TextStyle(color: AppColors.text3)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('新增',
                style: TextStyle(
                    color: AppColors.green, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    if (confirmed == true && controller.text.trim().isNotEmpty) {
      ref
          .read(shenbSlotsProvider(caseId).notifier)
          .addSlot(controller.text.trim());
    }
  }
}

class _ShenbSlotTile extends StatelessWidget {
  final ShenbSlot slot;
  final void Function(String) onRename;
  final VoidCallback onShoot;

  const _ShenbSlotTile({
    super.key,
    required this.slot,
    required this.onRename,
    required this.onShoot,
  });

  @override
  Widget build(BuildContext context) {
    final isCaptured = slot.done;
    final hasMulti = slot.hasMultiple;

    return GestureDetector(
      onTap: onShoot,
      child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasMulti
              ? AppColors.accentAlpha(0.4)
              : isCaptured
                  ? AppColors.greenAlpha(0.35)
                  : AppColors.border,
          width: isCaptured || hasMulti ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            // Sequence number
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: hasMulti
                    ? AppColors.accentAlpha(0.12)
                    : isCaptured
                        ? AppColors.greenAlpha(0.12)
                        : AppColors.surface2,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: hasMulti
                      ? AppColors.accentAlpha(0.3)
                      : isCaptured
                          ? AppColors.greenAlpha(0.3)
                          : AppColors.border,
                ),
              ),
              child: Center(
                child: Text(
                  '${slot.index}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'JetBrains Mono',
                    color: hasMulti
                        ? AppColors.accent
                        : isCaptured
                            ? AppColors.green
                            : AppColors.text3,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 11),
            // Body
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'U2_${slot.index}${slot.name}_1.JPG',
                    style: const TextStyle(
                      fontSize: 9,
                      fontFamily: 'JetBrains Mono',
                      color: AppColors.text3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    slot.name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (isCaptured || hasMulti) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (isCaptured)
                          _Tag(label: '已拍', color: AppColors.green),
                        if (hasMulti) ...[
                          const SizedBox(width: 4),
                          _Tag(label: '多 ×${slot.photoCount}', color: AppColors.accent),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
            // Actions — edit only
            GestureDetector(
              onTap: () => _showRenameDialog(context, slot.name, onRename),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.surface2,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Center(
                  child: Text('✏️', style: TextStyle(fontSize: 14)),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  void _showRenameDialog(
      BuildContext context, String current, void Function(String) onRename) {
    final ctrl = TextEditingController(text: current);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('修改名稱',
            style: TextStyle(
                color: AppColors.text, fontWeight: FontWeight.w900)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: AppColors.text),
          decoration: const InputDecoration(labelText: '項目名稱'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消', style: TextStyle(color: AppColors.text2)),
          ),
          TextButton(
            onPressed: () {
              final newName = ctrl.text.trim();
              if (newName.isNotEmpty) onRename(newName);
              Navigator.pop(context);
            },
            child: const Text('確認',
                style: TextStyle(
                    color: AppColors.accent, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final Color color;
  const _Tag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontFamily: 'JetBrains Mono',
          color: color,
        ),
      ),
    );
  }
}
