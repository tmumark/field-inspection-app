// Phase 1 — 申報清單 Screen
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/colors.dart';
import '../../../core/utils/file_naming.dart';
import '../../../models/shenb_slot.dart';
import '../../../providers/shenb_provider.dart';
import '../../../widgets/progress_bar.dart';

class ShenbListScreen extends ConsumerWidget {
  final String caseId;
  const ShenbListScreen({super.key, required this.caseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allSlots = ref.watch(shenbSlotsProvider(caseId));
    final slots = allSlots.where((s) => !s.archived).toList();
    final notifier = ref.read(shenbSlotsProvider(caseId).notifier);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/$caseId'),
        ),
        title: const Text(
          '申報',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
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
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
              itemCount: slots.length,
              onReorder: (oldIndex, newIndex) =>
                  _reorderSlots(ref, oldIndex, newIndex),
              itemBuilder: (ctx, i) {
                final slot = slots[i];
                return Dismissible(
                  key: ValueKey('shenb-slot-${slot.index}'),
                  direction: DismissDirection.endToStart,
                  confirmDismiss: (_) => _handleSwipeAction(context, ref, slot),
                  background: const SizedBox.shrink(),
                  secondaryBackground: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: AppColors.redAlpha(0.25),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.redAlpha(0.6)),
                    ),
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 18),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.delete_outline, color: AppColors.red),
                        SizedBox(width: 6),
                        Text(
                          '刪除',
                          style: TextStyle(
                            color: AppColors.red,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  child: _ShenbSlotTile(
                    slot: slot,
                    dragHandle: ReorderableDragStartListener(
                      index: i,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: AppColors.surface2,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Icon(
                          Icons.drag_indicator_rounded,
                          size: 18,
                          color: AppColors.text3,
                        ),
                      ),
                    ),
                    onRename: (newName) {
                      ref
                          .read(shenbSlotsProvider(caseId).notifier)
                          .renameslot(slot.index, newName);
                      ref
                          .read(shenbPhotosProvider(caseId).notifier)
                          .renameSlotFilenames(
                            slotIndex: slot.index,
                            newSlotName: newName,
                          );
                    },
                    onShoot: () =>
                        context.go('/case/$caseId/shenb/${slot.index}'),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSlotDialog(context, ref),
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text(
          '新增項目',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
    );
  }

  void _reorderSlots(WidgetRef ref, int oldIndex, int newIndex) {
    final all = [...ref.read(shenbSlotsProvider(caseId))];
    final current = all.where((s) => !s.archived).toList();
    if (newIndex > oldIndex) newIndex--;
    final moved = current.removeAt(oldIndex);
    current.insert(newIndex, moved);
    final archived = all.where((s) => s.archived).toList();
    _rebuildSlotsAndPhotos(ref, [...current, ...archived]);
  }

  void _deleteSlot(WidgetRef ref, int slotIndex) {
    final current = ref.read(shenbSlotsProvider(caseId));
    final next = current.where((s) => s.index != slotIndex).toList();
    _rebuildSlotsAndPhotos(ref, next);
  }

  void _archiveSlot(WidgetRef ref, int slotIndex) {
    final current = ref.read(shenbSlotsProvider(caseId));
    final updated = [
      for (final s in current)
        if (s.index == slotIndex) s.copyWith(archived: true) else s,
    ];
    final active = updated.where((s) => !s.archived).toList();
    final archived = updated.where((s) => s.archived).toList();
    _rebuildSlotsAndPhotos(ref, [...active, ...archived]);
  }

  void _rebuildSlotsAndPhotos(WidgetRef ref, List<ShenbSlot> orderedOldSlots) {
    final oldPhotos = ref.read(shenbPhotosProvider(caseId));
    final newSlots = <ShenbSlot>[];
    final newPhotos = <int, List<ShenbPhotoRecord>>{};

    for (var i = 0; i < orderedOldSlots.length; i++) {
      final oldSlot = orderedOldSlots[i];
      final newIndex = i + 1;
      final photos = oldPhotos[oldSlot.index] ?? const <ShenbPhotoRecord>[];
      final baseFilename = buildShenbFilename(newIndex, oldSlot.name);
      final rebuiltPhotos = photos.asMap().entries.map((entry) {
        final photoNumber = entry.key + 1;
        final capturedAt = DateTime.tryParse(entry.value.takenAt);
        final filename = photoNumber == 1
            ? baseFilename
            : buildShenbMultiFilename(
                baseFilename,
                oldSlot.name,
                photoNumber - 1,
                capturedAt: capturedAt,
              );
        return ShenbPhotoRecord(
          localPath: entry.value.localPath,
          filename: filename,
          takenAt: entry.value.takenAt,
        );
      }).toList();

      if (rebuiltPhotos.isNotEmpty) {
        newPhotos[newIndex] = rebuiltPhotos;
      }
      newSlots.add(
        oldSlot.copyWith(
          index: newIndex,
          photoCount: rebuiltPhotos.length,
          done: rebuiltPhotos.isNotEmpty,
          archived: oldSlot.archived,
        ),
      );
    }

    ref.read(shenbSlotsProvider(caseId).notifier).replaceSlots(newSlots);
    ref.read(shenbPhotosProvider(caseId).notifier).replaceAll(newPhotos);
  }

  Future<bool> _handleSwipeAction(
    BuildContext context,
    WidgetRef ref,
    ShenbSlot slot,
  ) async {
    final hasPhotos = slot.photoCount > 0;
    final result = await showDialog<_SwipeAction>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          hasPhotos ? '封存項目' : '刪除項目',
          style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w900),
        ),
        content: Text(
          hasPhotos
              ? '「${slot.name}」已有照片，將改為封存（不會刪除照片）。'
              : '確定刪除「${slot.name}」？\n此項目的照片也會一起刪除。',
          style: const TextStyle(color: AppColors.text2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消', style: TextStyle(color: AppColors.text3)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(
              ctx,
              hasPhotos ? _SwipeAction.archive : _SwipeAction.delete,
            ),
            child: Text(
              hasPhotos ? '封存' : '刪除',
              style: const TextStyle(
                color: AppColors.red,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
    if (result == _SwipeAction.archive) {
      _archiveSlot(ref, slot.index);
    } else if (result == _SwipeAction.delete) {
      _deleteSlot(ref, slot.index);
    }
    return false;
  }

  Future<void> _showAddSlotDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: 'EV');
    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          '新增拍攝項目',
          style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w900),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: AppColors.text),
          decoration: const InputDecoration(
            hintText: '項目名稱',
            hintStyle: TextStyle(color: AppColors.text3),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.border),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.green),
            ),
          ),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消', style: TextStyle(color: AppColors.text3)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              '新增',
              style: TextStyle(
                color: AppColors.green,
                fontWeight: FontWeight.w900,
              ),
            ),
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

enum _SwipeAction { archive, delete }

class _ShenbSlotTile extends StatelessWidget {
  final ShenbSlot slot;
  final Widget dragHandle;
  final void Function(String) onRename;
  final VoidCallback onShoot;

  const _ShenbSlotTile({
    required this.slot,
    required this.dragHandle,
    required this.onRename,
    required this.onShoot,
  });

  @override
  Widget build(BuildContext context) {
    final isCaptured = slot.done;
    final multiCount = slot.photoCount > 1 ? slot.photoCount - 1 : 0;
    final hasMulti = multiCount > 0;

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
                      slot.primaryFilename,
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
                            _Tag(
                              label: '多 ×$multiCount',
                              color: AppColors.accent,
                            ),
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
              const SizedBox(width: 6),
              dragHandle,
            ],
          ),
        ),
      ),
    );
  }

  void _showRenameDialog(
    BuildContext context,
    String current,
    void Function(String) onRename,
  ) {
    final ctrl = TextEditingController(text: current);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          '修改名稱',
          style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w900),
        ),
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
            child: const Text(
              '確認',
              style: TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w900,
              ),
            ),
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
