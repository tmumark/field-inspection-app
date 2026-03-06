// Phase 1 — Home Screen (case list) (CLAUDE.md §10.1)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/colors.dart';
import '../../core/constants/slots.dart';
import '../../models/case_model.dart';
import '../../providers/ar_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/case_provider.dart';
import '../../providers/defect_provider.dart';
import '../../providers/shenb_provider.dart';
import '../../providers/stair_provider.dart';
import '../../providers/upload_provider.dart';
import '../../widgets/mode_badge.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _query = '';

  List<CaseModel> _filterCases(List<CaseModel> input) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return input;
    return input.where((c) {
      final name = c.name.toLowerCase();
      final number = (c.caseNumber ?? '').toLowerCase();
      final address = (c.address ?? '').toLowerCase();
      return name.contains(q) || number.contains(q) || address.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final activeCases = ref.watch(activeCasesProvider);
    final submittedCases = ref.watch(submittedCasesProvider);
    final shownActive = _filterCases(activeCases);
    final shownSubmitted = _filterCases(submittedCases);
    final multiSelect = ref.watch(multiSelectModeProvider);
    final selected = ref.watch(selectedCasesProvider);
    final casesAsync = ref.watch(casesProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: const TextSpan(
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: AppColors.text,
                ),
                children: [
                  TextSpan(text: '現場'),
                  TextSpan(
                    text: '紀錄',
                    style: TextStyle(color: AppColors.accent),
                  ),
                ],
              ),
            ),
            Text(
              DateFormat('yyyy.MM.dd').format(DateTime.now()),
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.text3,
                fontFamily: 'JetBrains Mono',
              ),
            ),
          ],
        ),
        actions: [
          if (multiSelect) ...[
            TextButton(
              onPressed: () {
                ref.read(multiSelectModeProvider.notifier).state = false;
                ref.read(selectedCasesProvider.notifier).clearAll();
              },
              child: const Text('取消', style: TextStyle(color: AppColors.text2)),
            ),
            TextButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => _submitSelected(context, ref, selected),
              child: Text(
                '繳交 (${selected.length})',
                style: TextStyle(
                  color: selected.isEmpty ? AppColors.text3 : AppColors.accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ] else
            IconButton(
              icon: const Icon(Icons.logout, color: AppColors.text2),
              onPressed: () async {
                await ref.read(authServiceProvider).signOut();
                if (context.mounted) context.go('/login');
              },
            ),
        ],
      ),
      body: casesAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.accent),
        ),
        error: (e, _) => Center(
          child: Text('載入失敗：$e', style: const TextStyle(color: AppColors.red)),
        ),
        data: (_) => RefreshIndicator(
          color: AppColors.accent,
          backgroundColor: AppColors.surface,
          onRefresh: () async {
            ref.invalidate(casesProvider);
            await Future<void>.delayed(const Duration(milliseconds: 250));
          },
          child: Stack(
            children: [
              const _AtmosphereBackground(),
              CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: TextField(
                          onChanged: (v) => setState(() => _query = v),
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 14,
                          ),
                          decoration: const InputDecoration(
                            hintText: '搜尋案件…',
                            prefixIcon: Icon(
                              Icons.search,
                              size: 18,
                              color: AppColors.text3,
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (shownActive.isNotEmpty) ...[
                    _SectionHeader(
                      title: '進行中',
                      count: shownActive.length,
                      color: AppColors.accent,
                    ),
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (ctx, i) => _CaseCard(
                          caseModel: shownActive[i],
                          isSelected: selected.contains(shownActive[i].id),
                          multiSelect: multiSelect,
                          onTap: () {
                            if (multiSelect) {
                              ref
                                  .read(selectedCasesProvider.notifier)
                                  .toggle(shownActive[i].id);
                            } else {
                              context.go('/case/${shownActive[i].id}');
                            }
                          },
                          onLongPress: () {
                            ref.read(multiSelectModeProvider.notifier).state =
                                true;
                            ref
                                .read(selectedCasesProvider.notifier)
                                .toggle(shownActive[i].id);
                          },
                        ),
                        childCount: shownActive.length,
                      ),
                    ),
                  ],
                  if (shownSubmitted.isNotEmpty) ...[
                    _SectionHeader(
                      title: '已繳交',
                      count: shownSubmitted.length,
                      color: AppColors.green,
                    ),
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (ctx, i) => _CaseCard(
                          caseModel: shownSubmitted[i],
                          isSelected: selected.contains(shownSubmitted[i].id),
                          multiSelect: multiSelect,
                          isSubmitted: true,
                          onTap: () =>
                              context.go('/case/${shownSubmitted[i].id}'),
                          onLongPress: () {},
                        ),
                        childCount: shownSubmitted.length,
                      ),
                    ),
                  ],
                  if (shownActive.isEmpty && shownSubmitted.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(40),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.inbox_outlined,
                              size: 48,
                              color: AppColors.text3,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _query.isEmpty ? '暫無案件' : '找不到符合「$_query」的案件',
                              style: const TextStyle(
                                color: AppColors.text2,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _query.isEmpty ? '按右下角 + 新增案件' : '可試試案號、案名或地址關鍵字',
                              style: const TextStyle(
                                color: AppColors.text3,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: multiSelect
          ? null
          : FloatingActionButton(
              onPressed: () => context.push('/new-case'),
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.add, size: 28, weight: 900),
            ),
    );
  }

  Future<void> _submitSelected(
    BuildContext context,
    WidgetRef ref,
    Set<String> ids,
  ) async {
    // Confirm
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          '批次繳交',
          style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w900),
        ),
        content: Text(
          '確定要繳交 ${ids.length} 個案件？',
          style: const TextStyle(color: AppColors.text2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消', style: TextStyle(color: AppColors.text2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              '繳交',
              style: TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !context.mounted) return;

    final firestoreService = ref.read(firestoreServiceProvider);
    for (final id in ids) {
      await firestoreService.submitCase(id);
    }
    ref.read(multiSelectModeProvider.notifier).state = false;
    ref.read(selectedCasesProvider.notifier).clearAll();
  }
}

class _AtmosphereBackground extends StatelessWidget {
  const _AtmosphereBackground();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.85, -0.95),
            radius: 1.1,
            colors: [Color(0x221A1D3A), Colors.transparent],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  final Color color;

  const _SectionHeader({
    required this.title,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 16,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
                fontFamily: 'JetBrains Mono',
                letterSpacing: 0.1,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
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
      ),
    );
  }
}

class _CaseCard extends ConsumerWidget {
  final CaseModel caseModel;
  final bool isSelected;
  final bool multiSelect;
  final bool isSubmitted;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _CaseCard({
    required this.caseModel,
    required this.isSelected,
    required this.multiSelect,
    this.isSubmitted = false,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateStr = caseModel.inspectionDate != null
        ? _formatDate(caseModel.inspectionDate!)
        : _formatDate(caseModel.createdAt);
    final shenbSlots = ref.watch(shenbSlotsProvider(caseModel.id));
    final shenbDone = shenbSlots.where((s) => s.done).length;
    final shenbTotal = shenbSlots.isNotEmpty
        ? shenbSlots.length
        : (caseModel.mode == CaseMode.simple
              ? kSlotsSimple.length
              : kSlotsPublic.length);
    final arSlots = ref.watch(arSlotsProvider(caseModel.id));
    final arDone = arSlots.where((s) => s.done).length;
    final stairs = ref.watch(stairsProvider(caseModel.id));
    final stairDone = stairs.fold<int>(0, (sum, s) => sum + s.doneCount);
    final stairTotal = stairs.fold<int>(0, (sum, s) => sum + s.totalFloors);
    final defectCount = ref.watch(defectPhotosProvider(caseModel.id)).length;
    final pendingUploads = ref.watch(
      pendingUploadsForCaseProvider(caseModel.id),
    );
    final failedUploads = ref.watch(failedUploadsForCaseProvider(caseModel.id));

    // Check if local photos have been cleared (submitted cases only)
    final localCleared = isSubmitted
        ? (ref.watch(localPhotosClearedProvider(caseModel.id)).valueOrNull ??
              false)
        : false;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accentAlpha(0.08) : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.accent
                : isSubmitted
                ? AppColors.greenAlpha(0.3)
                : AppColors.border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              if (multiSelect) ...[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.accent : AppColors.surface2,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: isSelected ? AppColors.accent : AppColors.border,
                    ),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, size: 14, color: Colors.black)
                      : null,
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (caseModel.caseNumber != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentAlpha(0.12),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: AppColors.accentAlpha(0.25),
                              ),
                            ),
                            child: Text(
                              caseModel.caseNumber!,
                              style: const TextStyle(
                                fontSize: 10,
                                fontFamily: 'JetBrains Mono',
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            caseModel.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ModeBadge(mode: caseModel.mode, small: true),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        _MiniTag(
                          label: '申報 $shenbDone/$shenbTotal',
                          color: AppColors.blue,
                          highlighted:
                              shenbTotal > 0 && shenbDone == shenbTotal,
                        ),
                        _MiniTag(
                          label: 'AR $arDone/4',
                          color: AppColors.purple,
                          highlighted: arDone == 4,
                        ),
                        _MiniTag(
                          label: stairTotal == 0
                              ? '樓梯 未設'
                              : '樓梯 $stairDone/$stairTotal',
                          color: AppColors.accent,
                          highlighted:
                              stairTotal > 0 && stairDone == stairTotal,
                        ),
                        _MiniTag(
                          label: '缺失 $defectCount',
                          color: AppColors.red,
                          highlighted: defectCount > 0,
                        ),
                        if (pendingUploads > 0)
                          _MiniTag(
                            label: '待傳 $pendingUploads',
                            color: AppColors.text2,
                            highlighted: true,
                          ),
                        if (failedUploads > 0)
                          _MiniTag(
                            label: '失敗 $failedUploads',
                            color: AppColors.red,
                            highlighted: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (caseModel.address != null) ...[
                          const Icon(
                            Icons.location_on_outlined,
                            size: 11,
                            color: AppColors.text3,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              caseModel.address!,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.text3,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 10,
                          color: AppColors.text3,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          dateStr,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.text3,
                            fontFamily: 'JetBrains Mono',
                          ),
                        ),
                        const Spacer(),
                        // "從雲端載入" badge for submitted + locally cleared
                        if (localCleared) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.blue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppColors.blue.withValues(alpha: 0.35),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.cloud_download_outlined,
                                  size: 9,
                                  color: AppColors.blue,
                                ),
                                SizedBox(width: 3),
                                Text(
                                  '從雲端載入',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: AppColors.blue,
                                    fontFamily: 'JetBrains Mono',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        _StatusPill(status: caseModel.status),
                      ],
                    ),
                  ],
                ),
              ),
              if (!multiSelect)
                const Icon(
                  Icons.chevron_right,
                  color: AppColors.text3,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso);
      return DateFormat('yyyy/MM/dd').format(dt);
    } catch (_) {
      return iso;
    }
  }
}

class _StatusPill extends StatelessWidget {
  final CaseStatus status;
  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      CaseStatus.active => ('進行中', AppColors.accent),
      CaseStatus.submitted => ('已繳交', AppColors.green),
      CaseStatus.completed => ('已完成', AppColors.text2),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String label;
  final Color color;
  final bool highlighted;

  const _MiniTag({
    required this.label,
    required this.color,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: highlighted ? color.withValues(alpha: 0.13) : AppColors.surface2,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: highlighted ? color.withValues(alpha: 0.3) : AppColors.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontFamily: 'JetBrains Mono',
          color: highlighted ? color : AppColors.text2,
        ),
      ),
    );
  }
}
