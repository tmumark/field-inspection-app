import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/inspection_record_provider.dart';
import '../../../widgets/app_theme_toggle_button.dart';
import '../../../widgets/ledger_section.dart';
import '../../../widgets/metric_tile.dart';
import '../../../widgets/progress_bar.dart';

class InspectionReportScreen extends ConsumerWidget {
  final String caseId;

  const InspectionReportScreen({super.key, required this.caseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.appTheme;
    final distribution = ref.watch(inspectionDistributionProvider(caseId));

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/$caseId'),
        ),
        title: const Text('現況報表'),
        actions: const [AppThemeToggleButton()],
      ),
      body: distribution.hasAnyData
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LedgerSection(
                    title: '摘要儀表板',
                    subtitle: '把同一批現況紀錄，從缺失與位置兩個角度快速閱讀。',
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        MetricTile(
                          label: '總紀錄',
                          value: '${distribution.totalRecords}',
                          icon: Icons.layers_outlined,
                          accent: tokens.accent,
                          compact: true,
                        ),
                        MetricTile(
                          label: '缺失紀錄',
                          value: '${distribution.defectRecords}',
                          icon: Icons.warning_amber_rounded,
                          accent: tokens.danger,
                          compact: true,
                        ),
                        MetricTile(
                          label: '先看位置',
                          value: '${distribution.locationFirstRecords}',
                          icon: Icons.grid_view_rounded,
                          accent: tokens.info,
                          compact: true,
                        ),
                        MetricTile(
                          label: '先看缺失',
                          value: '${distribution.defectFirstRecords}',
                          icon: Icons.manage_search_rounded,
                          accent: tokens.warning,
                          compact: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  LedgerSection(
                    title: '位置骨架覆蓋',
                    subtitle: '這裡看的是整棟建築的檢查骨架，而不是只有拍到缺失的地方。',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '已完成 ${distribution.stairFloorDone} / ${distribution.stairFloorTotal} 個樓梯樓層，來自 ${distribution.stairCount} 支樓梯。',
                          style: TextStyle(
                            fontSize: 13,
                            color: tokens.textMuted,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ProgressRow(
                          done: distribution.stairFloorDone,
                          total: distribution.stairFloorTotal,
                          color: tokens.accent,
                        ),
                      ],
                    ),
                  ),
                  if (distribution.observationRecords > 0) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: tokens.tableCellActive,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: tokens.accent),
                      ),
                      child: Text(
                        '位置先行的樓梯照片目前會先統計成現況紀錄，讓你先從分布上看整體樣態。',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: tokens.textMuted,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  _BucketLedger(
                    title: '缺失分布',
                    emptyLabel: '目前還沒有缺失紀錄',
                    buckets: distribution.byCategory,
                    accent: tokens.danger,
                    subtitleBuilder: (bucket) =>
                        '${bucket.uniqueLocations} 個位置 · 現況 ${bucket.observationCount}',
                  ),
                  const SizedBox(height: 14),
                  _BucketLedger(
                    title: '位置分布',
                    emptyLabel: '目前還沒有位置紀錄',
                    buckets: distribution.byLocation,
                    accent: tokens.accent,
                    subtitleBuilder: (bucket) =>
                        '缺失 ${bucket.defectCount} · 現況 ${bucket.observationCount}',
                  ),
                  const SizedBox(height: 14),
                  _BucketLedger(
                    title: '棟別分布',
                    emptyLabel: '目前還沒有棟別資料',
                    buckets: distribution.byBuilding,
                    accent: tokens.info,
                    subtitleBuilder: (bucket) =>
                        '${bucket.uniqueLocations} 個位置 · 缺失 ${bucket.defectCount}',
                  ),
                ],
              ),
            )
          : const _EmptyReportState(),
    );
  }
}

class _BucketLedger extends StatelessWidget {
  final String title;
  final String emptyLabel;
  final List<InspectionBucket> buckets;
  final Color accent;
  final String Function(InspectionBucket bucket) subtitleBuilder;

  const _BucketLedger({
    required this.title,
    required this.emptyLabel,
    required this.buckets,
    required this.accent,
    required this.subtitleBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return LedgerSection(
      title: title,
      child: buckets.isEmpty
          ? Text(emptyLabel, style: TextStyle(color: tokens.textSubtle))
          : Column(
              children: [
                for (var i = 0; i < buckets.length; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 52,
                        child: Text(
                          '${buckets[i].total}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: accent,
                            fontFamily: 'JetBrains Mono',
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              buckets[i].label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: tokens.text,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              subtitleBuilder(buckets[i]),
                              style: TextStyle(
                                fontSize: 12,
                                color: tokens.textMuted,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (i != buckets.length - 1) ...[
                    const SizedBox(height: 10),
                    Divider(color: tokens.stroke, height: 1),
                    const SizedBox(height: 10),
                  ],
                ],
              ],
            ),
    );
  }
}

class _EmptyReportState extends StatelessWidget {
  const _EmptyReportState();

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: tokens.panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: tokens.stroke),
              ),
              child: Icon(
                Icons.analytics_outlined,
                size: 32,
                color: tokens.accent,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '還沒有現況紀錄',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: tokens.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '等缺失標記或位置巡檢開始累積後，這裡就會自動整理出整棟建築的缺失樣態分布。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: tokens.textMuted,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
