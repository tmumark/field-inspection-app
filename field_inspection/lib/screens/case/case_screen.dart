import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../models/case_model.dart';
import '../../models/defect_photo.dart';
import '../../providers/ar_provider.dart';
import '../../providers/case_provider.dart';
import '../../providers/defect_provider.dart';
import '../../providers/shenb_provider.dart';
import '../../providers/stair_provider.dart';
import '../../providers/upload_provider.dart';
import '../../widgets/app_theme_toggle_button.dart';
import '../../widgets/ledger_section.dart';
import '../../widgets/metric_tile.dart';
import '../../widgets/mode_badge.dart';
import '../../widgets/progress_bar.dart';

class CaseScreen extends ConsumerWidget {
  final String caseId;

  const CaseScreen({super.key, required this.caseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final casesAsync = ref.watch(casesProvider);
    final tokens = context.appTheme;

    return casesAsync.when(
      loading: () => Scaffold(
        backgroundColor: tokens.canvas,
        body: Center(child: CircularProgressIndicator(color: tokens.accent)),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: tokens.canvas,
        appBar: AppBar(actions: const [AppThemeToggleButton()]),
        body: Center(
          child: Text(
            '$e',
            style: TextStyle(color: tokens.danger, fontWeight: FontWeight.w800),
          ),
        ),
      ),
      data: (cases) {
        final caseModel = cases.where((c) => c.id == caseId).firstOrNull;
        if (caseModel == null) {
          return Scaffold(
            backgroundColor: tokens.canvas,
            appBar: AppBar(
              leading: BackButton(onPressed: () => context.go('/home')),
              actions: const [AppThemeToggleButton()],
            ),
            body: Center(
              child: Text('案件不存在', style: TextStyle(color: tokens.textMuted)),
            ),
          );
        }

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
    final tokens = context.appTheme;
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
      backgroundColor: tokens.canvas,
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
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            if (caseModel.caseNumber != null)
              Text(
                caseModel.caseNumber!,
                style: TextStyle(
                  fontSize: 11,
                  color: tokens.accent,
                  fontFamily: 'JetBrains Mono',
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: ModeBadge(mode: caseModel.mode),
          ),
          const AppThemeToggleButton(),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LedgerSection(
              title: '現場摘要',
              subtitle: '',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: MetricTile(
                          label: '缺失紀錄',
                          value: '$defectTotal',
                          icon: Icons.warning_amber_rounded,
                          accent: tokens.danger,
                          compact: true,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricTile(
                          label: '位置巡檢',
                          value: '$stairDone/$stairTotal',
                          icon: Icons.grid_view_rounded,
                          accent: tokens.accent,
                          compact: true,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricTile(
                          label: '待同步',
                          value: '$pendingUploads',
                          icon: Icons.cloud_upload_outlined,
                          accent: failedUploads > 0
                              ? tokens.danger
                              : tokens.info,
                          compact: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _CaseInfoGrid(caseModel: caseModel),
                  if (pendingUploads > 0 || failedUploads > 0) ...[
                    const SizedBox(height: 10),
                    _UploadStatusCard(
                      pending: pendingUploads,
                      failed: failedUploads,
                      onRetry: failedUploads == 0
                          ? null
                          : () => ref
                                .read(uploadQueueProvider)
                                .retryFailed(caseId),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            LedgerSection(
              title: '現場作業',
              subtitle: '',
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _PrimaryFlowCard(
                          icon: Icons.assignment_outlined,
                          title: '申報',
                          color: tokens.info,
                          progress: shenbTotal == 0
                              ? null
                              : (shenbDone / shenbTotal),
                          progressLabel: shenbTotal == 0
                              ? '0 / 0'
                              : '$shenbDone / $shenbTotal',
                          onTap: () => context.go('/case/$caseId/shenb'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PrimaryFlowCard(
                          icon: Icons.door_front_door_outlined,
                          title: 'AR',
                          color: tokens.accent,
                          progress: arSlots.isEmpty
                              ? null
                              : (arDone / arSlots.length),
                          progressLabel: arSlots.isEmpty
                              ? '0 / 0'
                              : '$arDone / ${arSlots.length}',
                          onTap: () => context.go('/case/$caseId/ar'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _PrimaryFlowCard(
                          icon: Icons.stairs_outlined,
                          title: '樓梯 / 結構',
                          color: tokens.accent,
                          progress: stairTotal == 0
                              ? null
                              : (stairDone / stairTotal),
                          progressLabel: stairTotal == 0
                              ? '0 / 0'
                              : '$stairDone / $stairTotal',
                          onTap: () => context.go('/case/$caseId/stair-setup'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PrimaryFlowCard(
                          icon: Icons.warning_amber_rounded,
                          title: '缺失登記',
                          color: tokens.danger,
                          progress: defectTotal == 0
                              ? null
                              : (defectUploaded / defectTotal),
                          progressLabel: defectTotal == 0
                              ? '0 / 0'
                              : '$defectUploaded / $defectTotal',
                          onTap: () => context.go('/case/$caseId/defect'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            LedgerSection(
              title: '管理與查看',
              subtitle: '',
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _ToolButton(
                          icon: Icons.analytics_outlined,
                          label: '現況報表',
                          meta: '總紀錄 ${defectTotal + stairDone}',
                          onTap: () => context.go('/case/$caseId/report'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ToolButton(
                          icon: Icons.upload_outlined,
                          label: '上傳 / 繳交',
                          meta: failedUploads > 0 ? '失敗 $failedUploads' : '同步',
                          onTap: () => context.go('/case/$caseId/export'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: _ToolButton(
                      icon: Icons.notes_outlined,
                      label: '結案填寫',
                      meta: caseModel.siteResult?.label ?? '未填',
                      onTap: () =>
                          context.push('/case/${caseModel.id}/notes'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            LedgerSection(
              title: '缺失概況說明',
              child: Text(
                (caseModel.notes?.trim().isNotEmpty ?? false)
                    ? caseModel.notes!.trim()
                    : '目前尚未填寫缺失概況說明。',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: (caseModel.notes?.trim().isNotEmpty ?? false)
                      ? tokens.textMuted
                      : tokens.textSubtle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CaseInfoGrid extends StatelessWidget {
  final CaseModel caseModel;

  const _CaseInfoGrid({required this.caseModel});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final items = <(String, String)>[
      if (caseModel.address?.trim().isNotEmpty ?? false)
        ('地址', caseModel.address!.trim()),
      if (caseModel.inspectionDate?.trim().isNotEmpty ?? false)
        ('巡檢日期', caseModel.inspectionDate!.trim()),
      if (caseModel.contactPerson?.trim().isNotEmpty ?? false)
        (
          '聯絡人',
          '${caseModel.contactPerson!.trim()} ${caseModel.contactPhone ?? ''}'
              .trim(),
        ),
    ];
    if (items.isEmpty) {
      return Text('尚無詳細資訊', style: TextStyle(color: tokens.textSubtle));
    }
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 72,
                child: Text(
                  items[i].$1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: tokens.textSubtle,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  items[i].$2,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: tokens.textMuted,
                  ),
                ),
              ),
            ],
          ),
          if (i != items.length - 1) ...[
            const SizedBox(height: 10),
            Divider(color: tokens.stroke, height: 1),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}

class _PrimaryFlowCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String progressLabel;
  final double? progress;
  final Color color;
  final VoidCallback onTap;

  const _PrimaryFlowCard({
    required this.icon,
    required this.title,
    required this.progressLabel,
    required this.color,
    required this.onTap,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 124,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: tokens.panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tokens.stroke),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: color.withValues(alpha: 0.35)),
                    ),
                    child: Icon(icon, size: 20, color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: tokens.text,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: tokens.textSubtle),
                ],
              ),
              const Spacer(),
              if (progress != null) ...[
                AppProgressBar(progress: progress!, color: color, height: 6),
                const SizedBox(height: 8),
              ],
              Text(
                '完成 $progressLabel',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: color,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String meta;
  final VoidCallback onTap;

  const _ToolButton({
    required this.icon,
    required this.label,
    required this.meta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: tokens.textMuted),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(color: tokens.text, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            meta,
            style: TextStyle(
              fontSize: 11,
              color: tokens.textSubtle,
              fontFamily: 'JetBrains Mono',
            ),
          ),
        ],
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
    final tokens = context.appTheme;
    final tone = failed > 0 ? tokens.danger : tokens.info;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(
            failed > 0 ? Icons.error_outline : Icons.cloud_upload_outlined,
            size: 16,
            color: tone,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              failed > 0 ? '上傳失敗 $failed 張，待同步 $pending 張' : '待同步 $pending 張',
              style: TextStyle(
                fontSize: 12,
                color: tone,
                fontFamily: 'JetBrains Mono',
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (failed > 0)
            TextButton(onPressed: onRetry, child: const Text('重試')),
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
  static const _defectSummaryMarker = '【缺失概況說明】';
  final _controller = TextEditingController();
  final _airDefenseCapacityController = TextEditingController();
  SiteResult? _siteResult;
  FilingRecommendation? _filingRecommendation;
  AirDefenseStatus? _airDefenseStatus;
  ChecklistStatus? _checklistStatus;
  FilingDrawingStatus? _filingDrawingStatus;
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    _airDefenseCapacityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final cases = ref.watch(casesProvider).valueOrNull ?? const <CaseModel>[];
    final current = cases.cast<CaseModel?>().firstWhere(
      (c) => c?.id == widget.caseId,
      orElse: () => null,
    );
    if (current == null) {
      return Scaffold(
        backgroundColor: tokens.canvas,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new),
            onPressed: () => context.pop(),
          ),
          title: const Text('備註'),
          actions: const [AppThemeToggleButton()],
        ),
        body: Center(
          child: Text('案件不存在', style: TextStyle(color: tokens.textMuted)),
        ),
      );
    }

    if (!_initialized) {
      _initialized = true;
      final defectPhotos = ref.read(defectPhotosProvider(widget.caseId));
      _controller.text = _composeClosingNotes(current.notes, defectPhotos);
      _airDefenseCapacityController.text =
          current.airDefenseCapacity?.toString() ?? '';
      _siteResult = current.siteResult;
      _filingRecommendation = current.filingRecommendation;
      _airDefenseStatus = current.airDefenseStatus;
      _checklistStatus = current.checklistStatus;
      _filingDrawingStatus = current.filingDrawingStatus;
    }

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.pop(),
        ),
        title: const Text('結案填寫'),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => _save(context, current),
            child: Text(_saving ? '儲存中…' : '儲存'),
          ),
          const AppThemeToggleButton(),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              current.name,
              style: TextStyle(
                fontSize: 13,
                color: tokens.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            _FinalQuestionSection(
              airDefenseStatus: _airDefenseStatus,
              airDefenseCapacityController: _airDefenseCapacityController,
              siteResult: _siteResult,
              filingRecommendation: _filingRecommendation,
              checklistStatus: _checklistStatus,
              filingDrawingStatus: _filingDrawingStatus,
              onAirDefenseChanged: (value) =>
                  setState(() => _airDefenseStatus = value),
              onSiteChanged: (value) => setState(() => _siteResult = value),
              onFilingChanged: (value) =>
                  setState(() => _filingRecommendation = value),
              onChecklistChanged: (value) =>
                  setState(() => _checklistStatus = value),
              onDrawingChanged: (value) =>
                  setState(() => _filingDrawingStatus = value),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TextField(
                controller: _controller,
                autofocus: true,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: TextStyle(color: tokens.text, fontSize: 15, height: 1.5),
                decoration: const InputDecoration(
                  hintText: '輸入缺失概況說明，例如有哪些缺失、各自在什麼位置…',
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
                label: Text(_saving ? '儲存中…' : '儲存結案內容'),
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
          .updateCase(
            current.copyWith(
              notes: note.isEmpty ? null : note,
              airDefenseStatus: _airDefenseStatus,
              airDefenseCapacity:
                  _airDefenseStatus == AirDefenseStatus.requiresInspection
                  ? int.tryParse(_airDefenseCapacityController.text.trim())
                  : null,
              siteResult: _siteResult,
              filingRecommendation: _filingRecommendation,
              checklistStatus: _checklistStatus,
              filingDrawingStatus: _filingDrawingStatus,
            ),
          );
      if (context.mounted) context.pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _composeClosingNotes(String? rawNotes, List<DefectPhoto> photos) {
    final summary = _buildDefectSummary(photos);
    final original = rawNotes?.trim() ?? '';
    final markerIndex = original.indexOf(_defectSummaryMarker);
    final manualPrefix = markerIndex >= 0
        ? original.substring(0, markerIndex).trimRight()
        : original;

    if (summary.isEmpty) {
      return manualPrefix.trim();
    }

    if (manualPrefix.isEmpty) {
      return summary;
    }

    return '$manualPrefix\n\n$summary';
  }

  String _buildDefectSummary(List<DefectPhoto> photos) {
    if (photos.isEmpty) return '';

    final grouped = <String, Map<String, Map<String, List<DefectPhoto>>>>{};
    for (final photo in photos) {
      final byCategory = grouped.putIfAbsent(photo.category, () {
        return <String, Map<String, List<DefectPhoto>>>{};
      });
      final bySubCategory = byCategory.putIfAbsent(photo.subCategory, () {
        return <String, List<DefectPhoto>>{};
      });
      final buildingKey = _buildingLabel(photo);
      bySubCategory.putIfAbsent(buildingKey, () => <DefectPhoto>[]).add(photo);
    }

    final lines = <String>[_defectSummaryMarker];
    final categoryKeys = grouped.keys.toList()..sort();
    for (final category in categoryKeys) {
      lines.add('- $category');
      final subCategoryMap = grouped[category]!;
      final subKeys = subCategoryMap.keys.toList()..sort();
      for (final subCategory in subKeys) {
        lines.add('- - $subCategory');
        final buildingMap = subCategoryMap[subCategory]!;
        final buildingKeys = buildingMap.keys.toList()..sort();
        for (final building in buildingKeys) {
          lines.add('- - - $building');
          final seenLocations = <String>{};
          final items = buildingMap[building]!
            ..sort((a, b) => a.index.compareTo(b.index));
          for (final photo in items) {
            final location = _formatDefectLocation(photo);
            if (!seenLocations.add(location)) continue;
            lines.add('- - - - $location');
          }
        }
      }
    }
    return lines.join('\n');
  }

  String _buildingLabel(DefectPhoto photo) {
    final building = photo.building?.trim() ?? '';
    if (building.isEmpty) return '未指定棟別';
    return building.endsWith('棟') ? building : '$building棟';
  }

  String _formatDefectLocation(DefectPhoto photo) {
    final parts = <String>[
      if (photo.stair?.trim().isNotEmpty == true) photo.stair!.trim(),
      if (photo.floor?.trim().isNotEmpty == true) photo.floor!.trim(),
      if (photo.space?.trim().isNotEmpty == true) photo.space!.trim(),
    ];
    if (parts.isEmpty) return '未標記位置';
    return parts.join(' / ');
  }
}

class _FinalQuestionSection extends StatelessWidget {
  final AirDefenseStatus? airDefenseStatus;
  final TextEditingController airDefenseCapacityController;
  final SiteResult? siteResult;
  final FilingRecommendation? filingRecommendation;
  final ChecklistStatus? checklistStatus;
  final FilingDrawingStatus? filingDrawingStatus;
  final ValueChanged<AirDefenseStatus> onAirDefenseChanged;
  final ValueChanged<SiteResult> onSiteChanged;
  final ValueChanged<FilingRecommendation> onFilingChanged;
  final ValueChanged<ChecklistStatus> onChecklistChanged;
  final ValueChanged<FilingDrawingStatus> onDrawingChanged;

  const _FinalQuestionSection({
    required this.airDefenseStatus,
    required this.airDefenseCapacityController,
    required this.siteResult,
    required this.filingRecommendation,
    required this.checklistStatus,
    required this.filingDrawingStatus,
    required this.onAirDefenseChanged,
    required this.onSiteChanged,
    required this.onFilingChanged,
    required this.onChecklistChanged,
    required this.onDrawingChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '結案欄位',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: tokens.textMuted,
          ),
        ),
        const SizedBox(height: 10),
        _QuestionRow<AirDefenseStatus>(
          label: '防空避難室',
          options: AirDefenseStatus.values,
          selected: airDefenseStatus,
          labelBuilder: (value) => value.label,
          onSelected: onAirDefenseChanged,
        ),
        if (airDefenseStatus == AirDefenseStatus.requiresInspection) ...[
          const SizedBox(height: 8),
          TextField(
            controller: airDefenseCapacityController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: '列管人數',
              hintText: '輸入人數',
            ),
          ),
          const SizedBox(height: 10),
        ],
        _QuestionRow<SiteResult>(
          label: '現場結果',
          options: SiteResult.values,
          selected: siteResult,
          labelBuilder: (value) => value.label,
          onSelected: onSiteChanged,
        ),
        const SizedBox(height: 10),
        _QuestionRow<FilingRecommendation>(
          label: '申報結果建議',
          options: FilingRecommendation.values,
          selected: filingRecommendation,
          labelBuilder: (value) => value.label,
          onSelected: onFilingChanged,
        ),
        const SizedBox(height: 10),
        _QuestionRow<ChecklistStatus>(
          label: '檢查書表',
          options: ChecklistStatus.values,
          selected: checklistStatus,
          labelBuilder: (value) => value.label,
          onSelected: onChecklistChanged,
        ),
        const SizedBox(height: 10),
        _QuestionRow<FilingDrawingStatus>(
          label: '申報圖面',
          options: FilingDrawingStatus.values,
          selected: filingDrawingStatus,
          labelBuilder: (value) => value.label,
          onSelected: onDrawingChanged,
        ),
      ],
    );
  }
}

class _QuestionRow<T> extends StatelessWidget {
  final String label;
  final List<T> options;
  final T? selected;
  final String Function(T value) labelBuilder;
  final ValueChanged<T> onSelected;

  const _QuestionRow({
    required this.label,
    required this.options,
    required this.selected,
    required this.labelBuilder,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: tokens.textSubtle,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((value) {
            final isSelected = selected == value;
            return ChoiceChip(
              label: Text(labelBuilder(value)),
              selected: isSelected,
              onSelected: (_) => onSelected(value),
            );
          }).toList(),
        ),
      ],
    );
  }
}
