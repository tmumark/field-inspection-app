// Phase 1 — Case Screen (4-tile overview)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/colors.dart';
import '../../models/case_model.dart';
import '../../providers/ar_provider.dart';
import '../../providers/case_provider.dart';
import '../../providers/defect_provider.dart';
import '../../providers/shenb_provider.dart';
import '../../providers/stair_provider.dart';
import '../../providers/upload_provider.dart';
import '../../widgets/mode_badge.dart';
import '../../widgets/progress_bar.dart';

class CaseScreen extends ConsumerWidget {
  final String caseId;

  const CaseScreen({super.key, required this.caseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final casesAsync = ref.watch(casesProvider);

    return casesAsync.when(
      loading: () => const Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(child: CircularProgressIndicator(color: AppColors.accent)),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(
          child: Text('$e', style: const TextStyle(color: AppColors.red)),
        ),
      ),
      data: (cases) {
        final caseModel = cases.where((c) => c.id == caseId).firstOrNull;
        if (caseModel == null) {
          return Scaffold(
            backgroundColor: AppColors.bg,
            appBar: AppBar(
              leading: BackButton(onPressed: () => context.go('/home')),
            ),
            body: const Center(
              child: Text('案件不存在', style: TextStyle(color: AppColors.text2)),
            ),
          );
        }

        // Init slots after build completes (must not modify provider during build)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref
              .read(shenbSlotsProvider(caseId).notifier)
              .initSlots(caseModel.mode);
        });

        return _CaseContent(caseModel: caseModel, caseId: caseId);
      },
    );
  }
}

class _CaseContent extends ConsumerWidget {
  final CaseModel caseModel;
  final String caseId;

  const _CaseContent({required this.caseModel, required this.caseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shenbSlots = ref.watch(shenbSlotsProvider(caseId));
    final shenbDone = shenbSlots.where((s) => s.done).length;
    final shenbTotal = shenbSlots.length;
    final arSlots = ref.watch(arSlotsProvider(caseId));
    final arDone = arSlots.where((s) => s.done).length;
    final stairs = ref.watch(stairsProvider(caseId));
    final stairDone = stairs.fold<int>(0, (sum, s) => sum + s.doneCount);
    final stairTotal = stairs.fold<int>(0, (sum, s) => sum + s.totalFloors);
    final defectPhotos = ref.watch(defectPhotosProvider(caseId));
    final defectTotal = defectPhotos.length;
    final defectUploaded = defectPhotos.where((p) => p.isUploaded).length;
    final pendingUploads = ref.watch(pendingUploadsForCaseProvider(caseId));
    final failedUploads = ref.watch(failedUploadsForCaseProvider(caseId));

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/home'),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              caseModel.name,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: AppColors.text,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            if (caseModel.caseNumber != null)
              Text(
                caseModel.caseNumber!,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.accent,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ModeBadge(mode: caseModel.mode),
          ),
        ],
      ),
      body: Stack(
        children: [
          const _CaseAtmosphereBackground(),
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CaseInfoCard(caseModel: caseModel),
                const SizedBox(height: 12),
                if (pendingUploads > 0 || failedUploads > 0) ...[
                  _UploadStatusCard(
                    pending: pendingUploads,
                    failed: failedUploads,
                    onRetry: failedUploads == 0
                        ? null
                        : () =>
                              ref.read(uploadQueueProvider).retryFailed(caseId),
                  ),
                ],
                const SizedBox(height: 20),
                const Text(
                  '拍攝類別',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text3,
                    fontFamily: 'JetBrains Mono',
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.06,
                  children: [
                    _CategoryTile(
                      icon: '📋',
                      name: '申報',
                      done: shenbDone,
                      total: shenbTotal,
                      subtitle: '依序拍攝項目',
                      color: AppColors.green,
                      onTap: () => context.go('/case/$caseId/shenb'),
                    ),
                    _CategoryTile(
                      icon: '🚪',
                      name: 'AR',
                      done: arDone,
                      total: 4,
                      subtitle: '固定 4 張',
                      color: AppColors.purple,
                      onTap: () => context.go('/case/$caseId/ar'),
                    ),
                    _CategoryTile(
                      icon: '🪜',
                      name: '樓梯',
                      done: stairDone,
                      total: stairTotal,
                      subtitle: 'inline 面板拍攝',
                      color: AppColors.accent,
                      onTap: () => context.go('/case/$caseId/stair-setup'),
                    ),
                    _CategoryTile(
                      icon: '⚠️',
                      name: '缺失',
                      done: defectUploaded,
                      total: defectTotal,
                      subtitle: '已拍 $defectTotal 張',
                      color: AppColors.red,
                      emptyLabel: '尚未拍攝',
                      onTap: () => context.go('/case/$caseId/defect'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _NotesEditorRow(caseModel: caseModel),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => context.go('/case/$caseId/export'),
                    icon: const Icon(Icons.upload_outlined),
                    label: const Text(
                      '上傳 / 繳交',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.accent,
                      side: const BorderSide(color: AppColors.accent),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CaseInfoCard extends StatelessWidget {
  final CaseModel caseModel;
  const _CaseInfoCard({required this.caseModel});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (caseModel.address != null)
            _InfoRow(Icons.location_on_outlined, caseModel.address!),
          if (caseModel.inspectionDate != null)
            _InfoRow(Icons.calendar_today_outlined, caseModel.inspectionDate!),
          if (caseModel.contactPerson != null)
            _InfoRow(
              Icons.person_outline,
              '${caseModel.contactPerson} ${caseModel.contactPhone ?? ''}',
            ),
          if (caseModel.address == null &&
              caseModel.inspectionDate == null &&
              caseModel.contactPerson == null)
            const Text(
              '尚無詳細資訊',
              style: TextStyle(color: AppColors.text3, fontSize: 13),
            ),
        ],
      ),
    );
  }
}

class _NotesEditorRow extends ConsumerWidget {
  final CaseModel caseModel;

  const _NotesEditorRow({required this.caseModel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = caseModel.notes?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.notes_outlined, size: 14, color: AppColors.text3),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              note.isEmpty ? '尚未填寫備註' : note,
              style: TextStyle(
                fontSize: 13,
                color: note.isEmpty ? AppColors.text3 : AppColors.text2,
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: () => context.push('/case/${caseModel.id}/notes'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.accent,
              side: BorderSide(color: AppColors.accent.withValues(alpha: 0.5)),
              minimumSize: const Size(0, 28),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              '備註',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class CaseNotesScreen extends ConsumerStatefulWidget {
  final String caseId;

  const CaseNotesScreen({super.key, required this.caseId});

  @override
  ConsumerState<CaseNotesScreen> createState() => _CaseNotesScreenState();
}

class _CaseNotesScreenState extends ConsumerState<CaseNotesScreen> {
  final _controller = TextEditingController();
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cases = ref.watch(casesProvider).valueOrNull ?? const <CaseModel>[];
    final current = cases.cast<CaseModel?>().firstWhere(
      (c) => c?.id == widget.caseId,
      orElse: () => null,
    );
    if (current == null) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new),
            onPressed: () => context.pop(),
          ),
          title: const Text('備註'),
        ),
        body: const Center(
          child: Text('案件不存在', style: TextStyle(color: AppColors.text2)),
        ),
      );
    }

    if (!_initialized) {
      _initialized = true;
      _controller.text = current.notes ?? '';
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          '備註事項',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => _save(context, current),
            child: Text(
              _saving ? '儲存中…' : '儲存',
              style: TextStyle(
                color: _saving ? AppColors.text3 : AppColors.accent,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              current.name,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.text2,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: TextField(
                controller: _controller,
                autofocus: true,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 15,
                  height: 1.5,
                ),
                decoration: const InputDecoration(
                  hintText: '輸入備註事項…',
                  alignLabelWithHint: true,
                  contentPadding: EdgeInsets.fromLTRB(14, 14, 14, 14),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : () => _save(context, current),
                icon: const Icon(Icons.check),
                label: Text(
                  _saving ? '儲存中…' : '儲存備註',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save(BuildContext context, CaseModel current) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final note = _controller.text.trim();
      await ref
          .read(firestoreServiceProvider)
          .updateCase(current.copyWith(notes: note.isEmpty ? null : note));
      if (context.mounted) context.pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoRow(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: AppColors.text3),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, color: AppColors.text2),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final String icon;
  final String name;
  final int done;
  final int total;
  final String subtitle;
  final Color color;
  final String emptyLabel;
  final VoidCallback onTap;

  const _CategoryTile({
    required this.icon,
    required this.name,
    required this.done,
    required this.total,
    required this.subtitle,
    required this.color,
    this.emptyLabel = '尚未設定',
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isComplete = total > 0 && done == total;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isComplete ? color.withValues(alpha: 0.08) : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: color.withValues(alpha: isComplete ? 0.6 : 0.3),
            width: isComplete ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(icon, style: const TextStyle(fontSize: 26)),
                const Spacer(),
                if (isComplete)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '✓',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: color,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              name,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 10, color: AppColors.text3),
            ),
            const SizedBox(height: 6),
            if (total > 0)
              ProgressRow(done: done, total: total, color: color, height: 4)
            else
              Text(
                emptyLabel,
                style: TextStyle(fontSize: 11, color: AppColors.text3),
              ),
          ],
        ),
      ),
    );
  }
}

class _UploadStatusCard extends StatelessWidget {
  final int pending;
  final int failed;
  final VoidCallback? onRetry;

  const _UploadStatusCard({
    required this.pending,
    required this.failed,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: failed > 0
              ? AppColors.red.withValues(alpha: 0.35)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            failed > 0 ? Icons.error_outline : Icons.cloud_upload_outlined,
            size: 16,
            color: failed > 0 ? AppColors.red : AppColors.accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              failed > 0 ? '上傳失敗 $failed 張，待傳 $pending 張' : '待上傳 $pending 張',
              style: TextStyle(
                fontSize: 12,
                color: failed > 0 ? AppColors.red : AppColors.text2,
                fontFamily: 'JetBrains Mono',
              ),
            ),
          ),
          if (failed > 0)
            TextButton(
              onPressed: onRetry,
              child: const Text(
                '重試',
                style: TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CaseAtmosphereBackground extends StatelessWidget {
  const _CaseAtmosphereBackground();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.95, -0.9),
            radius: 1.05,
            colors: [Color(0x1A3A2300), Colors.transparent],
          ),
        ),
      ),
    );
  }
}
