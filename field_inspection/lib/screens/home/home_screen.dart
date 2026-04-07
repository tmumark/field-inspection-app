import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../models/case_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/case_provider.dart';
import '../../widgets/app_theme_toggle_button.dart';
import '../../widgets/ledger_section.dart';
import '../../widgets/metric_tile.dart';

enum _HomeFilter { active, completed, selected }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _query = '';
  _HomeFilter _filter = _HomeFilter.active;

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
    final tokens = context.appTheme;
    final activeCases = ref.watch(activeCasesProvider);
    final completedCases = ref.watch(completedCasesProvider);
    final completedCount = completedCases.length;
    final multiSelect = ref.watch(multiSelectModeProvider);
    final selected = ref.watch(selectedCasesProvider);
    final casesAsync = ref.watch(casesProvider);
    final selectedCases = [
      ...activeCases,
      ...completedCases,
    ].where((c) => selected.contains(c.id)).toList();
    final sourceCases = switch (_filter) {
      _HomeFilter.active => activeCases,
      _HomeFilter.completed => completedCases,
      _HomeFilter.selected => selectedCases,
    };
    final shownCases = _filterCases(sourceCases);
    final groupedCases = _groupCasesByDate(
      shownCases,
      preferSubmittedAt: _filter == _HomeFilter.completed,
    );

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '案件儀表板',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: tokens.text,
              ),
            ),
            Text(
              DateFormat('yyyy.MM.dd').format(DateTime.now()),
              style: TextStyle(
                fontSize: 10,
                color: tokens.textSubtle,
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
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => _submitSelected(context, ref, selected),
              child: Text('繳交 (${selected.length})'),
            ),
          ] else ...[
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: IconButton(
                icon: Badge(
                  label: completedCount > 0
                      ? Text(
                          '$completedCount',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        )
                      : null,
                  isLabelVisible: completedCount > 0,
                  child: const Icon(Icons.archive_outlined),
                ),
                tooltip: '已完成案件',
                onPressed: () => context.push('/home/completed'),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await ref.read(authServiceProvider).signOut();
                if (context.mounted) context.go('/login');
              },
            ),
          ],
          const AppThemeToggleButton(),
        ],
      ),
      body: casesAsync.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: tokens.accent)),
        error: (e, _) => Center(
          child: Text(
            '載入失敗：$e',
            style: TextStyle(color: tokens.danger, fontWeight: FontWeight.w800),
          ),
        ),
        data: (_) => RefreshIndicator(
          color: tokens.accent,
          backgroundColor: tokens.panel,
          onRefresh: () async {
            ref.invalidate(casesProvider);
            await Future<void>.delayed(const Duration(milliseconds: 250));
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              LedgerSection(
                title: '案件總覽',
                subtitle: multiSelect ? '多選模式' : null,
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _filter = _HomeFilter.active),
                        child: _FilterMetricTile(
                          label: '進行中',
                          value: '${activeCases.length}',
                          icon: Icons.folder_open_outlined,
                          accent: tokens.accent,
                          selected: _filter == _HomeFilter.active,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _filter = _HomeFilter.completed),
                        child: _FilterMetricTile(
                          label: '已完成',
                          value: '$completedCount',
                          icon: Icons.archive_outlined,
                          accent: tokens.info,
                          selected: _filter == _HomeFilter.completed,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _filter = _HomeFilter.selected),
                        child: _FilterMetricTile(
                          label: '已選取',
                          value: '${selected.length}',
                          icon: Icons.checklist_rtl_outlined,
                          accent: tokens.warning,
                          selected: _filter == _HomeFilter.selected,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _CaseSearchBar(
                onChanged: (v) => setState(() => _query = v),
                hint: switch (_filter) {
                  _HomeFilter.active => '搜尋進行中案件…',
                  _HomeFilter.completed => '搜尋已完成案件…',
                  _HomeFilter.selected => '搜尋已選取案件…',
                },
              ),
              const SizedBox(height: 14),
              if (groupedCases.isEmpty)
                _EmptyCasesHint(
                  query: _query,
                  archived: _filter == _HomeFilter.completed,
                  title: switch (_filter) {
                    _HomeFilter.active => '進行中案件',
                    _HomeFilter.completed => '已完成案件',
                    _HomeFilter.selected => '已選取案件',
                  },
                )
              else
                for (final group in groupedCases) ...[
                  _GroupHeader(label: group.label, count: group.items.length),
                  const SizedBox(height: 8),
                  for (final item in group.items) ...[
                    _CaseCard(
                      caseModel: item,
                      isSelected: selected.contains(item.id),
                      multiSelect: multiSelect,
                      isSubmitted: _filter == _HomeFilter.completed,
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
                        ref.read(multiSelectModeProvider.notifier).state = true;
                        ref
                            .read(selectedCasesProvider.notifier)
                            .toggle(item.id);
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
            ],
          ),
        ),
      ),
      floatingActionButton: multiSelect
          ? null
          : FloatingActionButton(
              onPressed: () => context.push('/new-case'),
              backgroundColor: tokens.accent,
              foregroundColor: tokens.onAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.add, size: 26),
            ),
    );
  }

  Future<void> _submitSelected(
    BuildContext context,
    WidgetRef ref,
    Set<String> ids,
  ) async {
    final tokens = context.appTheme;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: tokens.panel,
        title: Text(
          '批次繳交',
          style: TextStyle(color: tokens.text, fontWeight: FontWeight.w900),
        ),
        content: Text(
          '確定要繳交 ${ids.length} 個案件？',
          style: TextStyle(color: tokens.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('繳交'),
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

class _FilterMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final bool selected;

  const _FilterMetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? tokens.tableCellActive : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: selected ? accent : tokens.stroke),
      ),
      child: MetricTile(
        label: label,
        value: value,
        icon: icon,
        accent: accent,
        compact: true,
      ),
    );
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
    final tokens = context.appTheme;
    final completedCases = ref.watch(completedCasesProvider);
    final shownCases = _filterCases(completedCases);
    final groups = _groupCasesByDate(shownCases, preferSubmittedAt: true);

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.pop(),
        ),
        title: const Text('已完成案件'),
        actions: const [AppThemeToggleButton()],
      ),
      body: RefreshIndicator(
        color: tokens.accent,
        backgroundColor: tokens.panel,
        onRefresh: () async {
          ref.invalidate(casesProvider);
          await Future<void>.delayed(const Duration(milliseconds: 250));
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _CaseSearchBar(
              onChanged: (v) => setState(() => _query = v),
              hint: '搜尋已完成案件…',
            ),
            const SizedBox(height: 14),
            if (groups.isEmpty)
              _EmptyCasesHint(query: _query, archived: true)
            else
              for (final group in groups) ...[
                _GroupHeader(label: group.label, count: group.items.length),
                const SizedBox(height: 8),
                for (final item in group.items) ...[
                  _CaseCard(
                    caseModel: item,
                    isSelected: false,
                    multiSelect: false,
                    isSubmitted: true,
                    onTap: () => context.go('/case/${item.id}'),
                    onLongPress: () {},
                  ),
                  const SizedBox(height: 10),
                ],
              ],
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
    final tokens = context.appTheme;
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(Icons.search, color: tokens.textSubtle),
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

class _GroupHeader extends StatelessWidget {
  final String label;
  final int count;

  const _GroupHeader({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: tokens.textMuted,
            fontFamily: 'JetBrains Mono',
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: tokens.panel,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: tokens.stroke),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: tokens.accent,
              fontFamily: 'JetBrains Mono',
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyCasesHint extends StatelessWidget {
  final String query;
  final bool archived;
  final String? title;

  const _EmptyCasesHint({
    required this.query,
    this.archived = false,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return LedgerSection(
      title: title ?? (archived ? '已完成案件' : '進行中案件'),
      child: Column(
        children: [
          Icon(
            archived ? Icons.archive_outlined : Icons.inbox_outlined,
            size: 40,
            color: tokens.textSubtle,
          ),
          const SizedBox(height: 10),
          Text(
            query.isEmpty
                ? (archived ? '暫無已完成案件' : '暫無案件')
                : '找不到符合「$query」的案件',
            style: TextStyle(
              color: tokens.textMuted,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CaseCard extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final dateRaw = isSubmitted
        ? (caseModel.submittedAt ??
              caseModel.inspectionDate ??
              caseModel.createdAt)
        : (caseModel.inspectionDate ?? caseModel.createdAt);
    final dateStr = _formatDate(dateRaw);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected ? tokens.tableCellActive : tokens.panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? tokens.accent
                  : isSubmitted
                  ? tokens.success.withValues(alpha: 0.45)
                  : tokens.stroke,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (multiSelect) ...[
                Container(
                  width: 22,
                  height: 22,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    color: isSelected ? tokens.accent : tokens.panelRaised,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isSelected ? tokens.accent : tokens.stroke,
                    ),
                  ),
                  child: isSelected
                      ? Icon(Icons.check, size: 13, color: tokens.onAccent)
                      : null,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      caseModel.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: tokens.text,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      dateStr,
                      style: TextStyle(
                        fontSize: 11,
                        color: tokens.textMuted,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                    if (caseModel.address?.trim().isNotEmpty ?? false) ...[
                      const SizedBox(height: 4),
                      Text(
                        caseModel.address!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: tokens.textMuted),
                      ),
                    ],
                    if (caseModel.siteResult != null) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _ResultBadge(
                            label: '現場',
                            value: caseModel.siteResult!.label,
                            tone: caseModel.siteResult == SiteResult.qualified
                                ? tokens.success
                                : tokens.danger,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultBadge extends StatelessWidget {
  final String label;
  final String value;
  final Color tone;

  const _ResultBadge({
    required this.label,
    required this.value,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tone.withValues(alpha: 0.32)),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: tone,
        ),
      ),
    );
  }
}

String _formatDate(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  return DateFormat('yyyy/MM/dd').format(parsed);
}
