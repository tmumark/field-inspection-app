// Phase 2 — 480px slide-in case detail panel
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/colors.dart';
import '../../models/case_model.dart';
import '../providers/admin_providers.dart';
import 'web_status_pill.dart';

class CaseDetailPanel extends ConsumerWidget {
  const CaseDetailPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedId = ref.watch(selectedCaseIdProvider);
    final selectedCase = ref.watch(selectedCaseProvider);
    final isOpen = selectedId != null;

    return Stack(
      children: [
        // Semi-transparent backdrop
        if (isOpen)
          GestureDetector(
            onTap: () => ref.read(selectedCaseIdProvider.notifier).state = null,
            child: Container(color: Colors.black.withValues(alpha: 0.3)),
          ),

        // Slide-in panel
        AnimatedPositioned(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOut,
          top: 0,
          bottom: 0,
          right: isOpen ? 0 : -500,
          width: 480,
          child: Material(
            elevation: 8,
            color: AppColors.webSurface,
            child: selectedCase == null
                ? const SizedBox.shrink()
                : _PanelContent(caseModel: selectedCase),
          ),
        ),
      ],
    );
  }
}

// ── Panel content ─────────────────────────────────────────────────────

class _PanelContent extends ConsumerWidget {
  final CaseModel caseModel;
  const _PanelContent({required this.caseModel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Container(
          padding: const EdgeInsets.fromLTRB(24, 20, 16, 20),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.webBorder)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      caseModel.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: AppColors.webText,
                      ),
                    ),
                    if (caseModel.caseNumber != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          caseModel.caseNumber!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.webText3,
                            fontFamily: 'JetBrains Mono',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              WebStatusPill(status: caseModel.status),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.close,
                    color: AppColors.webText3, size: 20),
                onPressed: () =>
                    ref.read(selectedCaseIdProvider.notifier).state = null,
              ),
            ],
          ),
        ),

        // Scrollable body
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── 案件資訊 ──────────────────────────────────────
                _SectionHeader(label: '案件資訊'),
                const SizedBox(height: 12),
                _InfoGrid(caseModel: caseModel),
                const SizedBox(height: 24),

                // ── 拍攝進度 ──────────────────────────────────────
                _SectionHeader(label: '拍攝進度'),
                const SizedBox(height: 12),
                _ProgressRow(
                    label: '申報', value: 0.0, color: AppColors.webGreen),
                const SizedBox(height: 8),
                _ProgressRow(
                    label: 'AR (0/4)', value: 0.0, color: AppColors.webBlue),
                const SizedBox(height: 8),
                _ProgressRow(
                    label: '樓梯', value: 0.0, color: AppColors.webYellow),
                const SizedBox(height: 8),
                _ProgressRow(
                    label: '缺失', value: 0.0, color: AppColors.webRed),
                const SizedBox(height: 24),

                // ── 操作 ──────────────────────────────────────────
                _SectionHeader(label: '操作'),
                const SizedBox(height: 12),
                _ActionButtons(caseModel: caseModel),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.webText3,
        letterSpacing: 0.5,
      ),
    );
  }
}

class _InfoGrid extends StatelessWidget {
  final CaseModel caseModel;
  const _InfoGrid({required this.caseModel});

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('模式', caseModel.modeLabel),
      ('狀態', caseModel.status.name),
      ('建立日期', _fmt(caseModel.createdAt)),
      if (caseModel.inspectionDate != null)
        ('檢查日期', caseModel.inspectionDate!),
      if (caseModel.address != null) ('地址', caseModel.address!),
      if (caseModel.contactPerson != null)
        ('聯絡人', caseModel.contactPerson!),
      if (caseModel.contactPhone != null)
        ('聯絡電話', caseModel.contactPhone!),
    ];

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.webBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: rows.asMap().entries.map((entry) {
          final isLast = entry.key == rows.length - 1;
          final (k, v) = entry.value;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              border: isLast
                  ? null
                  : const Border(
                      bottom: BorderSide(color: AppColors.webBorder)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 80,
                  child: Text(k,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.webText3)),
                ),
                Expanded(
                  child: Text(v,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.webText)),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  String _fmt(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.year}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }
}

class _ProgressRow extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _ProgressRow(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(label,
              style:
                  const TextStyle(fontSize: 12, color: AppColors.webText2)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: value,
              backgroundColor: AppColors.webBorder,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 6,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${(value * 100).toInt()}%',
          style: const TextStyle(
              fontSize: 11,
              color: AppColors.webText3,
              fontFamily: 'JetBrains Mono'),
        ),
      ],
    );
  }
}

class _ActionButtons extends ConsumerWidget {
  final CaseModel caseModel;
  const _ActionButtons({required this.caseModel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (caseModel.status == CaseStatus.submitted)
          ElevatedButton.icon(
            onPressed: () async {
              await ref
                  .read(adminServiceProvider)
                  .completeCase(caseModel.id);
              ref.read(selectedCaseIdProvider.notifier).state = null;
            },
            icon: const Icon(Icons.check_circle_outline, size: 16),
            label: const Text('標記完成'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.webGreen,
              foregroundColor: Colors.white,
            ),
          ),
        OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('編輯案件'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.webText,
            side: const BorderSide(color: AppColors.webBorder),
          ),
        ),
      ],
    );
  }
}
