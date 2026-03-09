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
    final completedCases = ref.watch(completedCasesProvider);
    final shownActive = _filterCases(activeCases);
    final completedCount = completedCases.length;
    final activeGroups = _groupCasesByDate(shownActive);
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
          ] else ...[
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.inventory_2_outlined,
                    color: AppColors.text2,
                  ),
                  tooltip: '已完成案件',
                  onPressed: () => context.push('/home/completed'),
                ),
                if (completedCount > 0)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.text2,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$completedCount',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: Colors.black,
                          fontFamily: 'JetBrains Mono',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.logout, color: AppColors.text2),
              onPressed: () async {
                await ref.read(authServiceProvider).signOut();
                if (context.mounted) context.go('/login');
              },
            ),
          ],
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
                      child: _CaseSearchBar(
                        onChanged: (v) => setState(() => _query = v),
                        hint: '搜尋進行中案件…',
                      ),
                    ),
                  ),
                  if (activeGroups.isNotEmpty) ...[
                    _SectionHeader(
                      title: '進行中',
                      count: shownActive.length,
                      color: AppColors.accent,
                    ),
                    for (final group in activeGroups) ...[
                      _DateGroupHeader(
                        label: group.label,
                        count: group.items.length,
                        color: AppColors.accent,
                      ),
                      SliverList(
                        delegate: SliverChildBuilderDelegate((ctx, i) {
                          final item = group.items[i];
                          return _CaseCard(
                            caseModel: item,
                            isSelected: selected.contains(item.id),
                            multiSelect: multiSelect,
                            onTap: () {
                              if (multiSelect) {
                                ref
                                    .read(selectedCasesProvider.notifier)
                                    .toggle(item.id);
                              } else {
                                context.go('/case/${item.id}');
                              }
                            },
                            onLongPress: () {
                              ref.read(multiSelectModeProvider.notifier).state =
                                  true;
                              ref
                                  .read(selectedCasesProvider.notifier)
                                  .toggle(item.id);
                            },
                          );
                        }, childCount: group.items.length),
                      ),
                    ],
                  ],
                  if (shownActive.isEmpty)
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

class CompletedCasesScreen extends ConsumerStatefulWidget {
  const CompletedCasesScreen({super.key});

  @override
  ConsumerState<CompletedCasesScreen> createState() =>
      _CompletedCasesScreenState();
}

class _CompletedCasesScreenState extends ConsumerState<CompletedCasesScreen> {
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
    final completedCases = ref.watch(completedCasesProvider);
    final shownCases = _filterCases(completedCases);
    final groups = _groupCasesByDate(shownCases, preferSubmittedAt: true);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          '已完成案件',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.text2,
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
                    child: _CaseSearchBar(
                      onChanged: (v) => setState(() => _query = v),
                      hint: '搜尋已完成案件…',
                    ),
                  ),
                ),
                if (groups.isNotEmpty) ...[
                  _SectionHeader(
                    title: '已完成',
                    count: shownCases.length,
                    color: AppColors.text2,
                  ),
                  for (final group in groups) ...[
                    _DateGroupHeader(
                      label: group.label,
                      count: group.items.length,
                      color: AppColors.text2,
                    ),
                    SliverList(
                      delegate: SliverChildBuilderDelegate((ctx, i) {
                        final item = group.items[i];
                        return _CaseCard(
                          caseModel: item,
                          isSelected: false,
                          multiSelect: false,
                          isSubmitted: true,
                          mutedStyle: true,
                          onTap: () => context.go('/case/${item.id}'),
                          onLongPress: () {},
                        );
                      }, childCount: group.items.length),
                    ),
                  ],
                ],
                if (shownCases.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.archive_outlined,
                            size: 48,
                            color: AppColors.text3,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _query.isEmpty ? '暫無已完成案件' : '找不到符合「$_query」的案件',
                            style: const TextStyle(
                              color: AppColors.text2,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CaseSearchBar extends StatelessWidget {
  final ValueChanged<String> onChanged;
  final String hint;

  const _CaseSearchBar({required this.onChanged, required this.hint});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        onChanged: onChanged,
        style: const TextStyle(color: AppColors.text, fontSize: 14),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: const Icon(
            Icons.search,
            size: 18,
            color: AppColors.text3,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }
}

class _CaseDateGroup {
  final String label;
  final List<CaseModel> items;

  const _CaseDateGroup({required this.label, required this.items});
}

List<_CaseDateGroup> _groupCasesByDate(
  List<CaseModel> input, {
  bool preferSubmittedAt = false,
}) {
  final sorted = [...input]
    ..sort((a, b) {
      final dateCmp = _resolveCaseDate(
        b,
        preferSubmittedAt: preferSubmittedAt,
      ).compareTo(_resolveCaseDate(a, preferSubmittedAt: preferSubmittedAt));
      if (dateCmp != 0) return dateCmp;
      return (a.order ?? 0).compareTo(b.order ?? 0);
    });

  final map = <String, List<CaseModel>>{};
  for (final c in sorted) {
    final date = _resolveCaseDate(c, preferSubmittedAt: preferSubmittedAt);
    final key = DateFormat('yyyy/MM/dd').format(date);
    map.putIfAbsent(key, () => <CaseModel>[]).add(c);
  }
  return map.entries
      .map((e) => _CaseDateGroup(label: e.key, items: e.value))
      .toList();
}

DateTime _resolveCaseDate(CaseModel c, {bool preferSubmittedAt = false}) {
  final raw = preferSubmittedAt
      ? (c.submittedAt ?? c.inspectionDate ?? c.createdAt)
      : (c.inspectionDate ?? c.createdAt);
  return DateTime.tryParse(raw) ?? DateTime.fromMillisecondsSinceEpoch(0);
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

class _DateGroupHeader extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _DateGroupHeader({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: color,
                fontFamily: 'JetBrains Mono',
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.25)),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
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
  final bool mutedStyle;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _CaseCard({
    required this.caseModel,
    required this.isSelected,
    required this.multiSelect,
    this.isSubmitted = false,
    this.mutedStyle = false,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateRaw = mutedStyle
        ? (caseModel.submittedAt ??
              caseModel.inspectionDate ??
              caseModel.createdAt)
        : (caseModel.inspectionDate ?? caseModel.createdAt);
    final dateStr = _formatDate(dateRaw);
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
    final caseNumberColor = mutedStyle ? AppColors.text2 : AppColors.accent;
    final nameColor = mutedStyle ? AppColors.text2 : AppColors.text;
    final subTextColor = mutedStyle ? AppColors.text2 : AppColors.text3;
    final cardColor = isSelected
        ? AppColors.accentAlpha(0.08)
        : mutedStyle
        ? AppColors.surface2.withValues(alpha: 0.55)
        : AppColors.surface;
    final borderColor = isSelected
        ? AppColors.accent
        : mutedStyle
        ? AppColors.text3.withValues(alpha: 0.45)
        : isSubmitted
        ? AppColors.greenAlpha(0.3)
        : AppColors.border;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: isSelected ? 1.5 : 1),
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
                              color: caseNumberColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: caseNumberColor.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Text(
                              caseModel.caseNumber!,
                              style: TextStyle(
                                fontSize: 10,
                                fontFamily: 'JetBrains Mono',
                                color: caseNumberColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            caseModel.name,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: nameColor,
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
                          color: mutedStyle ? AppColors.text2 : AppColors.blue,
                          highlighted: mutedStyle
                              ? false
                              : (shenbTotal > 0 && shenbDone == shenbTotal),
                        ),
                        _MiniTag(
                          label: 'AR $arDone/4',
                          color: mutedStyle
                              ? AppColors.text2
                              : AppColors.purple,
                          highlighted: mutedStyle ? false : arDone == 4,
                        ),
                        _MiniTag(
                          label: stairTotal == 0
                              ? '樓梯 未設'
                              : '樓梯 $stairDone/$stairTotal',
                          color: mutedStyle
                              ? AppColors.text2
                              : AppColors.accent,
                          highlighted: mutedStyle
                              ? false
                              : (stairTotal > 0 && stairDone == stairTotal),
                        ),
                        _MiniTag(
                          label: '缺失 $defectCount',
                          color: mutedStyle ? AppColors.text2 : AppColors.red,
                          highlighted: mutedStyle ? false : defectCount > 0,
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
                          Icon(
                            Icons.location_on_outlined,
                            size: 11,
                            color: subTextColor,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              caseModel.address!,
                              style: TextStyle(
                                fontSize: 11,
                                color: subTextColor,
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
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 10,
                          color: subTextColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          dateStr,
                          style: TextStyle(
                            fontSize: 11,
                            color: subTextColor,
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
                              color:
                                  (mutedStyle
                                          ? AppColors.text2
                                          : AppColors.blue)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color:
                                    (mutedStyle
                                            ? AppColors.text2
                                            : AppColors.blue)
                                        .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.cloud_download_outlined,
                                  size: 9,
                                  color: mutedStyle
                                      ? AppColors.text2
                                      : AppColors.blue,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '從雲端載入',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: mutedStyle
                                        ? AppColors.text2
                                        : AppColors.blue,
                                    fontFamily: 'JetBrains Mono',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        _StatusPill(
                          status: caseModel.status,
                          labelOverride: mutedStyle ? '已完成' : null,
                          colorOverride: mutedStyle ? AppColors.text2 : null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!multiSelect)
                Icon(
                  Icons.chevron_right,
                  color: mutedStyle ? AppColors.text2 : AppColors.text3,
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
  final String? labelOverride;
  final Color? colorOverride;

  const _StatusPill({
    required this.status,
    this.labelOverride,
    this.colorOverride,
  });

  @override
  Widget build(BuildContext context) {
    final (defaultLabel, defaultColor) = switch (status) {
      CaseStatus.active => ('進行中', AppColors.accent),
      CaseStatus.submitted => ('已繳交', AppColors.green),
      CaseStatus.completed => ('已完成', AppColors.text2),
    };
    final label = labelOverride ?? defaultLabel;
    final color = colorOverride ?? defaultColor;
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
