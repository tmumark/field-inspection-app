import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/defects.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/defect_photo.dart';
import '../../../providers/defect_provider.dart';
import '../../../providers/stair_provider.dart';
import '../../../widgets/app_theme_toggle_button.dart';
import '../../../widgets/control_dock.dart';
import '../../../widgets/inspection_entry_switch.dart';
import '../../../widgets/line_filter_chip.dart';

class DefectListScreen extends ConsumerStatefulWidget {
  final String caseId;
  const DefectListScreen({super.key, required this.caseId});

  @override
  ConsumerState<DefectListScreen> createState() => _DefectListScreenState();
}

class _DefectListScreenState extends ConsumerState<DefectListScreen> {
  bool _showOnlyUntagged = false;
  String _activeBuilding = '';

  @override
  void initState() {
    super.initState();
    final defectBuilding = ref.read(
      currentDefectBuildingProvider(widget.caseId),
    );
    final stairBuilding = ref.read(currentStairBuildingProvider(widget.caseId));
    final initial = defectBuilding.trim().isNotEmpty
        ? defectBuilding.trim()
        : stairBuilding.trim();
    _activeBuilding = _normalizedBuilding(initial);
  }

  String _normalizedBuilding(String value) {
    final normalized = value.trim();
    if (normalized == '全部' || normalized == '不分棟') return '';
    return normalized;
  }

  void _shootWithContext(String category, String subCategory) {
    ref
        .read(currentDefectBuildingProvider(widget.caseId).notifier)
        .setBuilding(_activeBuilding);
    if (_activeBuilding.isNotEmpty) {
      ref
          .read(defectBuildingTabsProvider(widget.caseId).notifier)
          .addBuilding(_activeBuilding);
    }
    for (final c in kDefectCategories) {
      if (c.name == category) {
        ref.read(activeDefectCategoryIdProvider.notifier).state = c.id;
        break;
      }
    }
    ref.read(pendingDefectCategoryProvider.notifier).state = category;
    ref.read(pendingDefectSubCategoryProvider.notifier).state = subCategory;
    context.go('/case/${widget.caseId}/defect/shoot');
  }

  void _shootActive() {
    final activeId =
        ref.read(activeDefectCategoryIdProvider) ?? kDefectCategories.first.id;
    final cat = kDefectCategories.firstWhere(
      (c) => c.id == activeId,
      orElse: () => kDefectCategories.first,
    );
    _shootWithContext(cat.name, cat.subCategories.first);
  }

  void _openEditMode(DefectPhoto photo) {
    ref.read(pendingDefectCategoryProvider.notifier).state = photo.category;
    ref.read(pendingDefectSubCategoryProvider.notifier).state =
        photo.subCategory;
    ref.read(pendingEditFilenameProvider.notifier).state = photo.filename;
    context.go('/case/${widget.caseId}/defect/shoot');
  }

  bool _isUntagged(DefectPhoto p) {
    final noBuilding = p.building == null || p.building!.trim().isEmpty;
    final noStair = p.stair == null || p.stair!.trim().isEmpty;
    final noFloor = p.floor == null || p.floor!.trim().isEmpty;
    final noSpace = p.space == null || p.space!.trim().isEmpty;
    return noBuilding && noStair && noFloor && noSpace;
  }

  String _buildingValue(String? building) => building?.trim() ?? '';

  bool _matchesBuilding(DefectPhoto photo, String building) {
    final value = _buildingValue(photo.building);
    if (building.isEmpty) return true;
    return value == building;
  }

  Future<void> _addBuilding() async {
    final controller = TextEditingController();
    final tokens = context.appTheme;
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('新增棟別'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '例如 A棟、B棟'),
          onSubmitted: (input) => Navigator.pop(dialogContext, input.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('取消', style: TextStyle(color: tokens.textMuted)),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('新增'),
          ),
        ],
      ),
    );
    controller.dispose();
    final building = value?.trim() ?? '';
    if (building.isEmpty) return;
    ref
        .read(defectBuildingTabsProvider(widget.caseId).notifier)
        .addBuilding(building);
    setState(() => _activeBuilding = building);
  }

  void _openStructureSetup() {
    context.push('/case/${widget.caseId}/stair-setup');
  }

  void _openMatrixMode() {
    ref
        .read(currentStairBuildingProvider(widget.caseId).notifier)
        .setBuilding(_activeBuilding);
    context.go('/case/${widget.caseId}/location-matrix');
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final photos = ref.watch(defectPhotosProvider(widget.caseId));
    final savedBuildingTabs = ref.watch(
      defectBuildingTabsProvider(widget.caseId),
    );
    final activeCatId =
        ref.watch(activeDefectCategoryIdProvider) ?? kDefectCategories.first.id;

    final allBuildingTabs = <String>{
      ...savedBuildingTabs.map((e) => e.trim()).where((e) => e.isNotEmpty),
      ...photos
          .map((p) => _buildingValue(p.building))
          .where((e) => e.isNotEmpty),
    }.toList()..sort();

    if (_activeBuilding.isNotEmpty &&
        !allBuildingTabs.contains(_activeBuilding)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _activeBuilding = '');
      });
    }

    final scopedPhotos = photos
        .where((p) => _matchesBuilding(p, _activeBuilding))
        .toList();
    final shownPhotos = _showOnlyUntagged
        ? scopedPhotos.where(_isUntagged).toList()
        : scopedPhotos;
    final untaggedCount = scopedPhotos.where(_isUntagged).length;

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/${widget.caseId}'),
        ),
        title: InspectionEntrySwitch(
          current: InspectionEntryMode.defect,
          onMatrixTap: _openMatrixMode,
        ),
        actions: const [AppThemeToggleButton()],
      ),
      bottomNavigationBar: BottomActionDock(
        label: '操作',
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.go('/case/${widget.caseId}'),
                icon: const Icon(Icons.arrow_back_outlined, size: 16),
                label: const Text('返回'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showCatalogPicker(context),
                icon: const Icon(Icons.photo_library_outlined, size: 16),
                label: const Text('相簿'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _shootActive,
                icon: const Icon(Icons.camera_alt_outlined, size: 16),
                label: const Text('拍攝'),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: tokens.panel,
              border: Border(
                top: BorderSide(color: tokens.stroke),
                bottom: BorderSide(color: tokens.stroke),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '共 ${shownPhotos.length} 筆',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: tokens.accent,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                    const Spacer(),
                    if (_showOnlyUntagged)
                      Text(
                        '未標記中',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: tokens.textMuted,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      ...allBuildingTabs.map(
                        (building) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: LineFilterChip(
                            label: building,
                            value:
                                '${photos.where((p) => _buildingValue(p.building) == building).length}',
                            selected: _activeBuilding == building,
                            onTap: () => setState(() {
                              _activeBuilding = _activeBuilding == building
                                  ? ''
                                  : building;
                            }),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: LineFilterChip(
                          label: '未標記',
                          value: '$untaggedCount',
                          selected: _showOnlyUntagged,
                          onTap: () => setState(() {
                            _showOnlyUntagged = !_showOnlyUntagged;
                          }),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _addBuilding,
                        icon: const Icon(Icons.add, size: 14),
                        label: const Text('新增棟別'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _openStructureSetup,
                        icon: const Icon(Icons.account_tree_outlined, size: 14),
                        label: const Text('樓梯結構'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: shownPhotos.isEmpty && photos.isEmpty
                ? _EmptyDefectState(onShoot: _shootActive)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                    children: [
                      for (final category in kDefectCategories)
                        _DefectLedgerSection(
                          category: category,
                          photos: shownPhotos
                              .where((p) => p.category == category.name)
                              .toList(),
                          isActive: activeCatId == category.id,
                          onSelect: () =>
                              ref
                                  .read(activeDefectCategoryIdProvider.notifier)
                                  .state = category
                                  .id,
                          onAddPhoto: (sub) =>
                              _shootWithContext(category.name, sub),
                          onPhotoTap: _openEditMode,
                          isUntagged: _isUntagged,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCatalogPicker(BuildContext context) async {
    final picked = await showModalBottomSheet<(String, String)>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _AddFromCatalogSheet(categories: kDefectCategories),
    );
    if (picked == null || !mounted) return;
    _shootWithContext(picked.$1, picked.$2);
  }
}

class _EmptyDefectState extends StatelessWidget {
  final VoidCallback onShoot;

  const _EmptyDefectState({required this.onShoot});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '尚未建立缺失紀錄',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: tokens.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '先拍第一張照片。',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: tokens.textMuted),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: onShoot,
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('開始拍攝'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DefectLedgerSection extends StatelessWidget {
  final DefectCategory category;
  final List<DefectPhoto> photos;
  final bool isActive;
  final bool Function(DefectPhoto photo) isUntagged;
  final VoidCallback onSelect;
  final ValueChanged<String> onAddPhoto;
  final ValueChanged<DefectPhoto> onPhotoTap;

  const _DefectLedgerSection({
    required this.category,
    required this.photos,
    required this.isActive,
    required this.isUntagged,
    required this.onSelect,
    required this.onAddPhoto,
    required this.onPhotoTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final untagged = photos.where(isUntagged).length;
    final accentColor = _categoryAccent(category.id, tokens);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onSelect,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 26,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      category.name,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: tokens.text,
                      ),
                    ),
                  ),
                  if (photos.isNotEmpty || untagged > 0)
                    Text(
                      '${photos.length}${untagged > 0 ? ' · 未標記 $untagged' : ''}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: tokens.textMuted,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                  const SizedBox(width: 8),
                  Icon(
                    isActive ? Icons.remove : Icons.add,
                    size: 18,
                    color: tokens.textMuted,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          if (isActive) ...[
            if (photos.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => onAddPhoto(category.subCategories.first),
                      icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                      label: const Text('新增照片'),
                    ),
                  ],
                ),
              )
            else
              Column(
                children: [
                  for (final subCategory in category.subCategories) ...[
                    _SubCategoryPhotoRow(
                      title: subCategory,
                      photos: photos
                          .where((photo) => photo.subCategory == subCategory)
                          .toList(),
                      color: accentColor,
                      onAddPhoto: () => onAddPhoto(subCategory),
                      onPhotoTap: onPhotoTap,
                    ),
                    if (subCategory != category.subCategories.last)
                      Divider(height: 1, color: tokens.stroke),
                  ],
                ],
              ),
          ],
        ],
      ),
    );
  }
}

Color _categoryAccent(String categoryId, AppThemeTokens tokens) {
  switch (categoryId) {
    case 'plan':
      return tokens.accent;
    case 'exit':
      return tokens.info;
    case 'stair':
      return const Color(0xFF2E8B57);
    case 'fire_door':
      return tokens.warning;
    case 'safe_stair':
      return tokens.danger;
    default:
      return tokens.accent;
  }
}

class _SubCategoryPhotoRow extends StatelessWidget {
  final String title;
  final List<DefectPhoto> photos;
  final Color color;
  final VoidCallback onAddPhoto;
  final ValueChanged<DefectPhoto> onPhotoTap;

  const _SubCategoryPhotoRow({
    required this.title,
    required this.photos,
    required this.color,
    required this.onAddPhoto,
    required this.onPhotoTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final recent = [...photos]..sort((a, b) => b.index.compareTo(a.index));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3,
                height: 16,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: tokens.text,
                  ),
                ),
              ),
              Text(
                '${recent.length}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: tokens.textMuted,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
              const SizedBox(width: 8),
              TextButton(onPressed: onAddPhoto, child: const Text('新增')),
            ],
          ),
          const SizedBox(height: 10),
          if (recent.isEmpty)
            Text(
              '尚無照片',
              style: TextStyle(fontSize: 12, color: tokens.textMuted),
            )
          else
            SizedBox(
              height: 116,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recent.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final photo = recent[index];
                  return _DefectStripThumb(
                    photo: photo,
                    color: color,
                    onTap: () => onPhotoTap(photo),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _DefectStripThumb extends StatelessWidget {
  final DefectPhoto photo;
  final Color color;
  final VoidCallback onTap;

  const _DefectStripThumb({
    required this.photo,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final file = File(photo.uri);
    final location = [
      if (photo.building?.trim().isNotEmpty == true) photo.building!.trim(),
      if (photo.floor?.trim().isNotEmpty == true) photo.floor!.trim(),
    ].join(' / ');
    final spot = [
      if (photo.stair?.trim().isNotEmpty == true) photo.stair!.trim(),
      if (photo.space?.trim().isNotEmpty == true) photo.space!.trim(),
    ].join(' / ');
    final summary = [
      if (location.isNotEmpty) location,
      if (spot.isNotEmpty) spot,
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 128,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 128,
                    height: 72,
                    child: file.existsSync()
                        ? Image.file(file, fit: BoxFit.cover)
                        : Container(
                            color: tokens.panelRaised,
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.image_not_supported_outlined,
                              size: 22,
                              color: tokens.textSubtle,
                            ),
                          ),
                  ),
                ),
                Positioned(
                  left: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '#${photo.index.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        fontSize: 10,
                        fontFamily: 'JetBrains Mono',
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 3,
                  height: 14,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    summary.isNotEmpty ? summary : '未標記',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: tokens.text,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AddFromCatalogSheet extends StatelessWidget {
  final List<DefectCategory> categories;

  const _AddFromCatalogSheet({required this.categories});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.stroke),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: tokens.stroke,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '從完整清單新增',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: tokens.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '直接選一個缺失子項目開始拍攝。',
                style: TextStyle(fontSize: 12, color: tokens.textMuted),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 420,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: categories.map((cat) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cat.name,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: tokens.text,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: cat.subCategories.map((sub) {
                                return OutlinedButton(
                                  onPressed: () =>
                                      Navigator.pop(context, (cat.name, sub)),
                                  child: Text(sub),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
