// Phase 1 — Export / 繳交 Screen (CLAUDE.md §10.6)
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/colors.dart';
import '../../../core/services/upload_queue.dart';
import '../../../providers/ar_provider.dart';
import '../../../providers/case_provider.dart';
import '../../../providers/defect_provider.dart';
import '../../../providers/shenb_provider.dart';
import '../../../providers/stair_provider.dart';
import '../../../providers/upload_provider.dart';

class ExportScreen extends ConsumerWidget {
  final String caseId;
  const ExportScreen({super.key, required this.caseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shenbNotifier = ref.watch(shenbSlotsProvider(caseId).notifier);
    final arNotifier = ref.watch(arSlotsProvider(caseId).notifier);
    final stairsNotifier = ref.watch(stairsProvider(caseId).notifier);
    final defectNotifier = ref.watch(defectPhotosProvider(caseId).notifier);

    final hasPending = ref.watch(hasPendingForCaseProvider(caseId));
    final pendingCount = ref.watch(pendingUploadsForCaseProvider(caseId));
    final failedCount = ref.watch(failedUploadsForCaseProvider(caseId));
    final hasAnyCapture = shenbNotifier.doneCount > 0 ||
        arNotifier.doneCount > 0 ||
        stairsNotifier.doneFloors > 0 ||
        defectNotifier.totalCount > 0;
    final canSubmit = hasAnyCapture && !hasPending && failedCount == 0;

    final sections = [
      _Section('申報', shenbNotifier.doneCount, shenbNotifier.totalCount,
          AppColors.green),
      _Section('AR', arNotifier.doneCount, 4, AppColors.purple),
      _Section('樓梯', stairsNotifier.doneFloors, stairsNotifier.totalFloors,
          AppColors.accent),
      _Section('缺失（已上傳）', defectNotifier.uploadedCount,
          defectNotifier.totalCount, AppColors.red),
    ];

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/$caseId'),
        ),
        title: const Text('上傳 / 繳交',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Upload status card ────────────────────────────────
            _UploadStatusCard(
              hasPending: hasPending,
              pendingCount: pendingCount,
              failedCount: failedCount,
              onRetry: failedCount > 0
                  ? () =>
                      ref.read(uploadQueueProvider).retryFailed(caseId)
                  : null,
            ),
            const SizedBox(height: 20),

            // ── Shoot progress breakdown ──────────────────────────
            const Text(
              '拍攝進度',
              style: TextStyle(
                  fontSize: 13,
                  color: AppColors.text3,
                  fontFamily: 'JetBrains Mono'),
            ),
            const SizedBox(height: 10),
            ...sections.map((s) => _SectionRow(section: s)),
            const Spacer(),

            // ── Submit button ─────────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: canSubmit
                    ? () => _submit(context, ref)
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      canSubmit ? AppColors.accent : AppColors.surface2,
                  disabledBackgroundColor: AppColors.surface2,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(
                  hasPending
                      ? '等待上傳完成…（$pendingCount 張）'
                      : failedCount > 0
                          ? '有 $failedCount 張上傳失敗，請重試'
                          : hasAnyCapture
                              ? '✓ 繳交案件'
                              : '尚無拍攝資料',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: canSubmit ? Colors.black : AppColors.text3,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    // 1 ── Confirm submission
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('確認繳交',
            style:
                TextStyle(color: AppColors.text, fontWeight: FontWeight.w900)),
        content: const Text(
          '繳交後案件將移至「已繳交」區，兩個月內仍可補拍。\n\n確定繳交？',
          style: TextStyle(color: AppColors.text2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child:
                const Text('取消', style: TextStyle(color: AppColors.text2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('繳交',
                style: TextStyle(
                    color: AppColors.accent, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );

    if (confirm != true || !context.mounted) return;

    // 2 ── Mark case as submitted in Firestore
    await ref.read(firestoreServiceProvider).submitCase(caseId);

    // 3 ── Ask about clearing local photos
    if (!context.mounted) return;
    final clearLocal = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('清除本機照片',
            style:
                TextStyle(color: AppColors.text, fontWeight: FontWeight.w900)),
        content: const Text(
          '是否清除本機照片以釋放儲存空間？\n（照片已安全備份至雲端）',
          style: TextStyle(color: AppColors.text2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child:
                const Text('保留', style: TextStyle(color: AppColors.text2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('清除',
                style: TextStyle(
                    color: AppColors.red, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );

    if (clearLocal == true) {
      await _clearLocalPhotos(ref);
    }

    if (context.mounted) context.go('/home');
  }

  Future<void> _clearLocalPhotos(WidgetRef ref) async {
    // Delete defect photo files from local storage
    final defectPhotos = ref.read(defectPhotosProvider(caseId));
    for (final photo in defectPhotos) {
      try {
        final f = File(photo.uri);
        if (f.existsSync()) await f.delete();
      } catch (_) {
        // best-effort deletion
      }
    }
    // Persist the "cleared" flag so HomeScreen can show the cloud-load banner
    await UploadQueue.markLocalCleared(caseId);
  }
}

// ── Upload status card ─────────────────────────────────────────────

class _UploadStatusCard extends StatelessWidget {
  final bool hasPending;
  final int pendingCount;
  final int failedCount;
  final VoidCallback? onRetry;

  const _UploadStatusCard({
    required this.hasPending,
    required this.pendingCount,
    required this.failedCount,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData icon;
    final String message;

    if (failedCount > 0) {
      color = AppColors.red;
      icon = Icons.cloud_off;
      message = '$failedCount 張照片上傳失敗';
    } else if (hasPending) {
      color = AppColors.accent;
      icon = Icons.cloud_upload;
      message = '上傳中…$pendingCount 張待傳';
    } else {
      color = AppColors.green;
      icon = Icons.cloud_done;
      message = '所有照片已上傳';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
          if (hasPending && failedCount == 0)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.accent,
              ),
            ),
          if (failedCount > 0 && onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.red,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
              ),
              child: const Text('重試',
                  style: TextStyle(fontWeight: FontWeight.w900)),
            ),
        ],
      ),
    );
  }
}

// ── Progress section row ───────────────────────────────────────────

class _Section {
  final String name;
  final int done;
  final int total;
  final Color color;
  const _Section(this.name, this.done, this.total, this.color);
}

class _SectionRow extends StatelessWidget {
  final _Section section;
  const _SectionRow({required this.section});

  @override
  Widget build(BuildContext context) {
    final isComplete =
        section.total > 0 && section.done >= section.total;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              section.name,
              style: const TextStyle(fontSize: 13, color: AppColors.text2),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: section.total == 0
                    ? 0
                    : section.done / section.total,
                backgroundColor: AppColors.surface2,
                valueColor: AlwaysStoppedAnimation<Color>(section.color),
                minHeight: 6,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            section.total == 0 ? '—' : '${section.done}/${section.total}',
            style: TextStyle(
              fontSize: 12,
              fontFamily: 'JetBrains Mono',
              color: isComplete ? section.color : AppColors.text3,
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            isComplete
                ? Icons.check_circle
                : Icons.radio_button_unchecked,
            size: 14,
            color: isComplete ? section.color : AppColors.text3,
          ),
        ],
      ),
    );
  }
}
