// Phase 2 — 3-step Excel import dialog
// No dart:io imports (web compatible)
import 'package:excel/excel.dart' hide Border, BorderStyle;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/colors.dart';
import '../../models/case_model.dart';
import '../providers/admin_providers.dart';

class ExcelImportDialog extends ConsumerStatefulWidget {
  const ExcelImportDialog({super.key});

  @override
  ConsumerState<ExcelImportDialog> createState() => _ExcelImportDialogState();
}

class _ExcelImportDialogState extends ConsumerState<ExcelImportDialog> {
  int _step = 0; // 0=pick, 1=preview, 2=confirm
  String? _assignedUid;
  CaseMode _caseMode = CaseMode.simple;
  bool _importing = false;
  int? _importedCount;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.webSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: SizedBox(
        width: 680,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Header(step: _step),
            const Divider(height: 1, color: AppColors.webBorder),
            Flexible(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    return switch (_step) {
      0 => _StepPick(onPicked: _onFilesParsed),
      1 => _StepPreview(
          assignedUid: _assignedUid,
          caseMode: _caseMode,
          onUidChanged: (v) => setState(() => _assignedUid = v),
          onModeChanged: (v) => setState(() => _caseMode = v),
          onBack: () => setState(() => _step = 0),
          onNext: () => setState(() => _step = 2),
        ),
      2 => _StepConfirm(
          assignedUid: _assignedUid,
          caseMode: _caseMode,
          importing: _importing,
          importedCount: _importedCount,
          onBack: () => setState(() => _step = 1),
          onConfirm: _doImport,
          onClose: () => Navigator.pop(context),
        ),
      _ => const SizedBox.shrink(),
    };
  }

  void _onFilesParsed(List<ImportRow> rows, String fileName) {
    ref.read(importPreviewProvider.notifier).setPreview(rows, fileName);
    setState(() => _step = 1);
  }

  Future<void> _doImport() async {
    final rows = ref.read(importPreviewProvider).rows;
    final validRows = rows.where((r) => !r.hasError).toList();
    if (validRows.isEmpty || _assignedUid == null) return;

    setState(() => _importing = true);

    final cases = validRows.map((r) {
      GpsCoord? gps;
      if (r.gpsLat != null && r.gpsLng != null) {
        gps = GpsCoord(lat: r.gpsLat!, lng: r.gpsLng!);
      }
      return CaseModel(
        id: '',
        name: r.name,
        address: r.address,
        gps: gps,
        contactPerson: r.contactPerson,
        contactPhone: r.contactPhone,
        inspectionDate: r.date,
        mode: _caseMode,
        assignedTo: _assignedUid!,
        status: CaseStatus.active,
        createdAt: DateTime.now().toIso8601String(),
        order: r.order,
      );
    }).toList();

    try {
      final count = await ref.read(adminServiceProvider).batchImportCases(cases);
      setState(() {
        _importing = false;
        _importedCount = count;
      });
    } catch (e) {
      setState(() => _importing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('匯入失敗：$e')),
        );
      }
    }
  }
}

// ── Header ────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  final int step;
  const _Header({required this.step});

  @override
  Widget build(BuildContext context) {
    const steps = ['選擇檔案', '預覽 & 指派', '確認匯入'];
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          const Text(
            '批次匯入案件',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: AppColors.webText,
            ),
          ),
          const Spacer(),
          // Step indicator
          ...List.generate(steps.length, (i) {
            final active = i == step;
            final done = i < step;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (i > 0)
                  Container(
                    width: 24,
                    height: 1,
                    color: done ? AppColors.webAccent : AppColors.webBorder,
                  ),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.webAccent
                        : done
                            ? AppColors.webAccent.withValues(alpha: 0.2)
                            : AppColors.webBorder,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: done
                        ? const Icon(Icons.check, size: 12, color: AppColors.webAccent)
                        : Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : AppColors.webText3,
                            ),
                          ),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(width: 16),
          IconButton(
            icon: const Icon(Icons.close,
                size: 20, color: AppColors.webText3),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}

// ── Step 1: Pick file ─────────────────────────────────────────────────

class _StepPick extends ConsumerWidget {
  final void Function(List<ImportRow>, String) onPicked;
  const _StepPick({required this.onPicked});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isParsing = ref.watch(importPreviewProvider).isParsing;

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              border: Border.all(
                  color: AppColors.webBorder, style: BorderStyle.solid),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                const Icon(Icons.upload_file,
                    size: 48, color: AppColors.webText3),
                const SizedBox(height: 12),
                const Text(
                  '點擊選擇 Excel 檔案',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.webText),
                ),
                const SizedBox(height: 4),
                const Text(
                  '支援 .xlsx 格式\n欄位：日期 | 順序 | 案名 | 地址 | GPS經度 | GPS緯度 | 聯絡人 | 電話',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 12, color: AppColors.webText3, height: 1.6),
                ),
                const SizedBox(height: 20),
                if (isParsing)
                  const CircularProgressIndicator(
                      color: AppColors.webAccent)
                else
                  ElevatedButton.icon(
                    onPressed: () => _pickFile(context, ref),
                    icon: const Icon(Icons.folder_open, size: 18),
                    label: const Text('選擇檔案'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickFile(BuildContext context, WidgetRef ref) async {
    ref.read(importPreviewProvider.notifier).setParsing(true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) {
        ref.read(importPreviewProvider.notifier).setParsing(false);
        return;
      }
      final file = result.files.first;
      final bytes = file.bytes;
      if (bytes == null) {
        ref.read(importPreviewProvider.notifier).setParsing(false);
        return;
      }

      final rows = _parseExcel(bytes);
      onPicked(rows, file.name);
    } catch (e) {
      ref.read(importPreviewProvider.notifier).setParsing(false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('解析失敗：$e')),
        );
      }
    }
  }

  List<ImportRow> _parseExcel(List<int> bytes) {
    final excel = Excel.decodeBytes(bytes);
    final sheet = excel.tables.values.first;
    final rows = <ImportRow>[];

    // Skip header row (row 0)
    for (int i = 1; i < sheet.maxRows; i++) {
      final row = sheet.row(i);
      if (row.isEmpty) continue;

      String cellVal(int col) {
        if (col >= row.length) return '';
        final v = row[col]?.value;
        if (v == null) return '';
        return v.toString().trim();
      }

      final name = cellVal(2);
      if (name.isEmpty) continue; // case name required

      double? parseLng() {
        try {
          return double.parse(cellVal(4));
        } catch (_) {
          return null;
        }
      }

      double? parseLat() {
        try {
          return double.parse(cellVal(5));
        } catch (_) {
          return null;
        }
      }

      int? parseOrder() {
        try {
          return int.parse(cellVal(1));
        } catch (_) {
          return null;
        }
      }

      rows.add(ImportRow(
        date: cellVal(0).isNotEmpty ? cellVal(0) : null,
        order: parseOrder(),
        name: name,
        address: cellVal(3).isNotEmpty ? cellVal(3) : null,
        gpsLng: parseLng(),
        gpsLat: parseLat(),
        contactPerson: cellVal(6).isNotEmpty ? cellVal(6) : null,
        contactPhone: cellVal(7).isNotEmpty ? cellVal(7) : null,
      ));
    }
    return rows;
  }
}

// ── Step 2: Preview & assign ──────────────────────────────────────────

class _StepPreview extends ConsumerWidget {
  final String? assignedUid;
  final CaseMode caseMode;
  final ValueChanged<String?> onUidChanged;
  final ValueChanged<CaseMode> onModeChanged;
  final VoidCallback onBack;
  final VoidCallback onNext;

  const _StepPreview({
    required this.assignedUid,
    required this.caseMode,
    required this.onUidChanged,
    required this.onModeChanged,
    required this.onBack,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(importPreviewProvider);
    final users = ref.watch(activeUsersProvider);
    final rows = preview.rows;
    final validCount = rows.where((r) => !r.hasError).length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Assign bar
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Row(
            children: [
              const Text('指派給：',
                  style: TextStyle(
                      fontSize: 13, color: AppColors.webText2)),
              const SizedBox(width: 12),
              SizedBox(
                width: 200,
                child: DropdownButtonFormField<String>(
                  initialValue: assignedUid,
                  hint: const Text('選擇外勤人員'),
                  items: users
                      .map((u) => DropdownMenuItem(
                            value: u.uid,
                            child: Text(u.displayName),
                          ))
                      .toList(),
                  onChanged: onUidChanged,
                  decoration: const InputDecoration(isDense: true),
                ),
              ),
              const SizedBox(width: 24),
              const Text('案件模式：',
                  style: TextStyle(
                      fontSize: 13, color: AppColors.webText2)),
              const SizedBox(width: 12),
              DropdownButton<CaseMode>(
                value: caseMode,
                items: const [
                  DropdownMenuItem(
                      value: CaseMode.simple, child: Text('簡易')),
                  DropdownMenuItem(
                      value: CaseMode.public, child: Text('公共安全')),
                ],
                onChanged: (v) {
                  if (v != null) onModeChanged(v);
                },
              ),
              const Spacer(),
              Text(
                '共 ${rows.length} 筆  有效 $validCount 筆',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.webText3),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Table
        SizedBox(
          height: 320,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Table(
              columnWidths: const {
                0: FixedColumnWidth(80),
                1: FixedColumnWidth(40),
                2: FlexColumnWidth(2),
                3: FlexColumnWidth(2),
                4: FixedColumnWidth(80),
              },
              children: [
                // Header
                TableRow(
                  decoration: const BoxDecoration(
                    border: Border(
                        bottom: BorderSide(color: AppColors.webBorder)),
                  ),
                  children: ['日期', '順序', '案名', '地址', '狀態']
                      .map((h) => Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 8, horizontal: 4),
                            child: Text(h,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.webText3)),
                          ))
                      .toList(),
                ),
                // Data rows
                ...rows.map((r) => TableRow(
                      decoration: BoxDecoration(
                        color: r.hasError
                            ? AppColors.webRedBg
                            : Colors.transparent,
                        border: const Border(
                            bottom: BorderSide(
                                color: AppColors.webBorder)),
                      ),
                      children: [
                        _cell(r.date ?? '—'),
                        _cell(r.order?.toString() ?? '—'),
                        _cell(r.name),
                        _cell(r.address ?? '—'),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 6, horizontal: 4),
                          child: r.hasError
                              ? const Icon(Icons.error_outline,
                                  size: 16, color: AppColors.webRed)
                              : const Icon(Icons.check_circle_outline,
                                  size: 16, color: AppColors.webGreen),
                        ),
                      ],
                    )),
              ],
            ),
          ),
        ),

        // Buttons
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: onBack,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.webText,
                  side: const BorderSide(color: AppColors.webBorder),
                ),
                child: const Text('上一步'),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed:
                    (validCount > 0 && assignedUid != null) ? onNext : null,
                child: Text('下一步（$validCount 筆）'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cell(String text) => Padding(
        padding:
            const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Text(text,
            style: const TextStyle(
                fontSize: 12, color: AppColors.webText)),
      );
}

// ── Step 3: Confirm ───────────────────────────────────────────────────

class _StepConfirm extends ConsumerWidget {
  final String? assignedUid;
  final CaseMode caseMode;
  final bool importing;
  final int? importedCount;
  final VoidCallback onBack;
  final VoidCallback onConfirm;
  final VoidCallback onClose;

  const _StepConfirm({
    required this.assignedUid,
    required this.caseMode,
    required this.importing,
    required this.importedCount,
    required this.onBack,
    required this.onConfirm,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(importPreviewProvider).rows;
    final validCount = rows.where((r) => !r.hasError).length;
    final users = ref.watch(activeUsersProvider);
    final assignee = users
        .where((u) => u.uid == assignedUid)
        .map((u) => u.displayName)
        .firstOrNull;

    if (importedCount != null) {
      // Success state
      return Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle,
                size: 64, color: AppColors.webGreen),
            const SizedBox(height: 16),
            Text(
              '成功匯入 $importedCount 筆案件',
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.webText),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
                onPressed: onClose, child: const Text('關閉')),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '確認匯入以下資訊：',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.webText),
          ),
          const SizedBox(height: 16),
          _ConfirmRow(label: '匯入筆數', value: '$validCount 筆'),
          _ConfirmRow(
              label: '指派外勤', value: assignee ?? '（未選擇）'),
          _ConfirmRow(
              label: '案件模式',
              value: caseMode == CaseMode.simple ? '簡易' : '公共安全'),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: importing ? null : onBack,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.webText,
                  side: const BorderSide(color: AppColors.webBorder),
                ),
                child: const Text('上一步'),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: importing ? null : onConfirm,
                child: importing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white),
                      )
                    : const Text('確認匯入'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConfirmRow extends StatelessWidget {
  final String label;
  final String value;
  const _ConfirmRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.webText2)),
          ),
          Text(value,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.webText)),
        ],
      ),
    );
  }
}
