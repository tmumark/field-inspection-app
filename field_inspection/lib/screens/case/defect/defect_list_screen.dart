// Phase 1 — 缺失首頁 Screen（上下分區 + 分類相簿 + 右下拍攝）
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/colors.dart';
import '../../../core/constants/defects.dart';
import '../../../models/defect_photo.dart';
import '../../../providers/defect_provider.dart';

class DefectListScreen extends ConsumerStatefulWidget {
  final String caseId;
  const DefectListScreen({super.key, required this.caseId});

  @override
  ConsumerState<DefectListScreen> createState() => _DefectListScreenState();
}

class _DefectListScreenState extends ConsumerState<DefectListScreen> {
  final _albumScrollController = ScrollController();
  final _albumViewportKey = GlobalKey();
  final _newBuildingController = TextEditingController();
  final _newBuildingFocusNode = FocusNode();
  late final Map<String, GlobalKey> _categoryAnchorKeys;
  bool _showOnlyUntagged = false;
  bool _isAddingBuilding = false;
  String _activeBuilding = '';

  @override
  void initState() {
    super.initState();
    _categoryAnchorKeys = {
      for (final c in kDefectCategories) c.id: GlobalKey(debugLabel: c.id),
    };
  }

  @override
  void dispose() {
    _albumScrollController.dispose();
    _newBuildingController.dispose();
    _newBuildingFocusNode.dispose();
    super.dispose();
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

  void _openCategoryShootFromList(String categoryName) {
    final cat = kDefectCategories.firstWhere(
      (c) => c.name == categoryName,
      orElse: () => kDefectCategories.first,
    );
    _shootWithContext(cat.name, cat.subCategories.first);
  }

  bool _isUntagged(DefectPhoto p) {
    final noBuilding = p.building == null || p.building!.trim().isEmpty;
    final noFloor = p.floor == null || p.floor!.trim().isEmpty;
    final noSpace = p.space == null || p.space!.trim().isEmpty;
    return noBuilding && noFloor && noSpace;
  }

  String _buildingValue(String? building) => building?.trim() ?? '';

  bool _matchesBuilding(DefectPhoto photo, String building) {
    final value = _buildingValue(photo.building);
    // 「不分棟」= 不做棟別篩選
    if (building.isEmpty) return true;
    return value == building;
  }

  void _startAddBuilding() {
    setState(() => _isAddingBuilding = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _newBuildingController.clear();
      _newBuildingFocusNode.requestFocus();
    });
  }

  void _cancelAddBuilding() {
    _newBuildingController.clear();
    _newBuildingFocusNode.unfocus();
    if (!mounted) return;
    setState(() => _isAddingBuilding = false);
  }

  void _confirmAddBuilding() {
    final value = _newBuildingController.text.trim();
    if (value.isEmpty) {
      _cancelAddBuilding();
      return;
    }
    ref
        .read(defectBuildingTabsProvider(widget.caseId).notifier)
        .addBuilding(value);
    setState(() {
      _activeBuilding = value;
      _isAddingBuilding = false;
    });
    _newBuildingController.clear();
    _newBuildingFocusNode.unfocus();
  }

  void _removeBuilding(String building) {
    ref
        .read(defectBuildingTabsProvider(widget.caseId).notifier)
        .removeBuilding(building);
    if (_activeBuilding == building) {
      setState(() => _activeBuilding = '');
    }
  }

  void _focusCategory(String categoryId) {
    ref.read(activeDefectCategoryIdProvider.notifier).state = categoryId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_albumScrollController.hasClients) return;
      if (categoryId == kDefectCategories.first.id) {
        _albumScrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      final targetContext = _categoryAnchorKeys[categoryId]?.currentContext;
      if (targetContext == null) return;
      final targetRender = targetContext.findRenderObject();
      if (targetRender == null) return;
      final viewport = RenderAbstractViewport.of(targetRender);

      final rawOffset = viewport.getOffsetToReveal(targetRender, 0).offset;
      final destination = rawOffset.clamp(
        0.0,
        _albumScrollController.position.maxScrollExtent,
      );
      final current = _albumScrollController.offset;
      if ((destination - current).abs() < 1) {
        _albumScrollController.jumpTo(destination);
        return;
      }
      _albumScrollController.animateTo(
        destination,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _showAddFromCatalogSheet() async {
    final picked = await showModalBottomSheet<(String, String)>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _AddFromCatalogSheet(categories: kDefectCategories),
    );
    if (picked == null || !mounted) return;
    _shootWithContext(picked.$1, picked.$2);
  }

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(defectPhotosProvider(widget.caseId));
    final savedBuildingTabs = ref.watch(
      defectBuildingTabsProvider(widget.caseId),
    );
    final activeCatId =
        ref.watch(activeDefectCategoryIdProvider) ?? kDefectCategories.first.id;

    final allBuildingTabs = <String>[...savedBuildingTabs];
    for (final p in photos) {
      final value = _buildingValue(p.building);
      if (value.isNotEmpty && !allBuildingTabs.contains(value)) {
        allBuildingTabs.add(value);
      }
    }
    if (_activeBuilding.isNotEmpty &&
        !allBuildingTabs.contains(_activeBuilding)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _activeBuilding = '');
      });
    }

    final buildingCount = <String, int>{'': photos.length};
    for (final building in allBuildingTabs) {
      buildingCount[building] = photos
          .where((p) => _buildingValue(p.building) == building)
          .length;
    }

    final scopedPhotos = photos
        .where((p) => _matchesBuilding(p, _activeBuilding))
        .toList();

    final countPerCat = <String, int>{};
    final untaggedPerCat = <String, int>{};
    for (final cat in kDefectCategories) {
      countPerCat[cat.id] = scopedPhotos
          .where((p) => p.category == cat.name)
          .length;
      untaggedPerCat[cat.id] = scopedPhotos
          .where((p) => p.category == cat.name)
          .where(_isUntagged)
          .length;
    }

    final untaggedCount = scopedPhotos.where(_isUntagged).length;
    final shownCats = kDefectCategories;
    final albumPhotos = _showOnlyUntagged
        ? scopedPhotos.where(_isUntagged).toList()
        : scopedPhotos;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/${widget.caseId}'),
        ),
        title: const Text(
          '缺失',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _shootActive,
        backgroundColor: AppColors.red,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.camera_alt),
        label: const Text('拍攝', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: Column(
        children: [
          _TopOverviewPanel(
            categories: kDefectCategories,
            countPerCat: countPerCat,
            untaggedPerCat: untaggedPerCat,
            activeCategoryId: activeCatId,
            totalPhotos: scopedPhotos.length,
            untaggedCount: untaggedCount,
            showOnlyUntagged: _showOnlyUntagged,
            onToggleUntagged: (v) => setState(() => _showOnlyUntagged = v),
            onSelectCategory: _focusCategory,
            onTapAddFromCatalog: _showAddFromCatalogSheet,
            activeBuilding: _activeBuilding,
            buildings: allBuildingTabs,
            buildingCount: buildingCount,
            deletableBuildings: savedBuildingTabs.toSet(),
            isAddingBuilding: _isAddingBuilding,
            addBuildingController: _newBuildingController,
            addBuildingFocusNode: _newBuildingFocusNode,
            onStartAddBuilding: _startAddBuilding,
            onCancelAddBuilding: _cancelAddBuilding,
            onConfirmAddBuilding: _confirmAddBuilding,
            onSelectBuilding: (value) =>
                setState(() => _activeBuilding = value),
            onDeleteBuilding: _removeBuilding,
          ),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Scrollbar(
                controller: _albumScrollController,
                thumbVisibility: true,
                interactive: true,
                radius: const Radius.circular(10),
                thickness: 8,
                child: _AlbumSection(
                  listKey: _albumViewportKey,
                  categories: shownCats,
                  photos: albumPhotos,
                  isFiltered: _showOnlyUntagged,
                  categoryAnchorKeys: _categoryAnchorKeys,
                  scrollController: _albumScrollController,
                  onAddPhoto: _shootWithContext,
                  onCategoryTap: _openCategoryShootFromList,
                  onPhotoTap: _openEditMode,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopOverviewPanel extends StatelessWidget {
  final List<DefectCategory> categories;
  final Map<String, int> countPerCat;
  final Map<String, int> untaggedPerCat;
  final String activeCategoryId;
  final int totalPhotos;
  final int untaggedCount;
  final String activeBuilding;
  final List<String> buildings;
  final Map<String, int> buildingCount;
  final Set<String> deletableBuildings;
  final bool isAddingBuilding;
  final TextEditingController addBuildingController;
  final FocusNode addBuildingFocusNode;
  final bool showOnlyUntagged;
  final VoidCallback onStartAddBuilding;
  final VoidCallback onCancelAddBuilding;
  final VoidCallback onConfirmAddBuilding;
  final void Function(bool) onToggleUntagged;
  final void Function(String categoryId) onSelectCategory;
  final void Function(String building) onSelectBuilding;
  final void Function(String building) onDeleteBuilding;
  final VoidCallback onTapAddFromCatalog;

  const _TopOverviewPanel({
    required this.categories,
    required this.countPerCat,
    required this.untaggedPerCat,
    required this.activeCategoryId,
    required this.totalPhotos,
    required this.untaggedCount,
    required this.activeBuilding,
    required this.buildings,
    required this.buildingCount,
    required this.deletableBuildings,
    required this.isAddingBuilding,
    required this.addBuildingController,
    required this.addBuildingFocusNode,
    required this.showOnlyUntagged,
    required this.onStartAddBuilding,
    required this.onCancelAddBuilding,
    required this.onConfirmAddBuilding,
    required this.onToggleUntagged,
    required this.onSelectCategory,
    required this.onSelectBuilding,
    required this.onDeleteBuilding,
    required this.onTapAddFromCatalog,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                '缺失總覽',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.text2,
                  fontFamily: 'JetBrains Mono',
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              _CountBadge(label: '總數 $totalPhotos', color: AppColors.red),
              const SizedBox(width: 6),
              _CountBadge(
                label: '未標記 $untaggedCount',
                color: AppColors.accent,
                selected: showOnlyUntagged,
                onTap: () => onToggleUntagged(!showOnlyUntagged),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '棟別',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.text3,
                fontFamily: 'JetBrains Mono',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 42,
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        _BuildingSwitchChip(
                          label: '不分棟',
                          count: buildingCount[''] ?? 0,
                          selected: activeBuilding.isEmpty,
                          onTap: () => onSelectBuilding(''),
                        ),
                        const SizedBox(width: 8),
                        ...buildings.map((building) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _BuildingSwitchChip(
                              label: building,
                              count: buildingCount[building] ?? 0,
                              selected: activeBuilding == building,
                              deletable: deletableBuildings.contains(building),
                              onTap: () => onSelectBuilding(building),
                              onDelete: () => onDeleteBuilding(building),
                            ),
                          );
                        }),
                        if (isAddingBuilding)
                          _AddBuildingInlineInput(
                            controller: addBuildingController,
                            focusNode: addBuildingFocusNode,
                            onConfirm: onConfirmAddBuilding,
                            onCancel: onCancelAddBuilding,
                          )
                        else
                          _AddBuildingDashedButton(onTap: onStartAddBuilding),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...categories.map<Widget>((cat) {
                  final total = countPerCat[cat.id] ?? 0;
                  final untagged = untaggedPerCat[cat.id] ?? 0;
                  return _CategoryMiniChip(
                    icon: cat.icon,
                    label: cat.name,
                    count: total,
                    untagged: untagged,
                    selected: activeCategoryId == cat.id,
                    onTap: () => onSelectCategory(cat.id),
                  );
                }),
                _AddCatalogChip(onTap: onTapAddFromCatalog),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BuildingSwitchChip extends StatefulWidget {
  final String label;
  final int count;
  final bool selected;
  final bool deletable;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const _BuildingSwitchChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.deletable = false,
    this.onDelete,
  });

  @override
  State<_BuildingSwitchChip> createState() => _BuildingSwitchChipState();
}

class _BuildingSwitchChipState extends State<_BuildingSwitchChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.deletable ? widget.onDelete : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: widget.selected
                ? AppColors.accent.withValues(alpha: 0.16)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: widget.selected
                  ? AppColors.accent.withValues(alpha: 0.8)
                  : AppColors.border,
              width: widget.selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: widget.selected ? AppColors.accent : AppColors.text2,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: widget.selected
                      ? AppColors.accent.withValues(alpha: 0.22)
                      : AppColors.surface2,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: widget.selected
                        ? AppColors.accent.withValues(alpha: 0.35)
                        : AppColors.border,
                  ),
                ),
                child: Text(
                  '${widget.count}',
                  style: TextStyle(
                    fontSize: 10,
                    color: widget.selected ? AppColors.accent : AppColors.text3,
                    fontFamily: 'JetBrains Mono',
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (widget.deletable) ...[
                const SizedBox(width: 4),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 120),
                  opacity: _hovered ? 1 : 0,
                  child: GestureDetector(
                    onTap: widget.onDelete,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: AppColors.red.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppColors.red.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 11,
                        color: AppColors.red,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AddBuildingDashedButton extends StatelessWidget {
  final VoidCallback onTap;

  const _AddBuildingDashedButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 42,
        height: 42,
        child: CustomPaint(
          painter: _DashedCirclePainter(color: AppColors.border),
          child: const Center(
            child: Icon(Icons.add, size: 20, color: AppColors.text3),
          ),
        ),
      ),
    );
  }
}

class _AddBuildingInlineInput extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const _AddBuildingInlineInput({
    required this.controller,
    required this.focusNode,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 172,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: '輸入棟別',
                hintStyle: TextStyle(fontSize: 11, color: AppColors.text3),
                border: InputBorder.none,
                isDense: true,
              ),
              onSubmitted: (_) => onConfirm(),
            ),
          ),
          GestureDetector(
            onTap: onConfirm,
            child: const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(
                Icons.check_rounded,
                size: 18,
                color: AppColors.accent,
              ),
            ),
          ),
          GestureDetector(
            onTap: onCancel,
            child: const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(
                Icons.close_rounded,
                size: 16,
                color: AppColors.text3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  final Color color;

  const _DashedCirclePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = Rect.fromLTWH(1.5, 1.5, size.width - 3, size.height - 3);
    const dashCount = 18;
    const gapFactor = 0.55;
    final fullSweep = (2 * 3.141592653589793) / dashCount;
    final dashSweep = fullSweep * gapFactor;
    for (int i = 0; i < dashCount; i++) {
      final start = i * fullSweep;
      canvas.drawArc(rect, start, dashSweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _CategoryMiniChip extends StatelessWidget {
  final String icon;
  final String label;
  final int count;
  final int untagged;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryMiniChip({
    required this.icon,
    required this.label,
    required this.count,
    required this.untagged,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.red.withValues(alpha: 0.12)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? AppColors.red.withValues(alpha: 0.5)
                : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 5),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 90),
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: selected ? AppColors.red : AppColors.text2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 10,
                color: selected ? AppColors.red : AppColors.text3,
                fontFamily: 'JetBrains Mono',
                fontWeight: FontWeight.w700,
              ),
            ),
            if (untagged > 0) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  '$untagged',
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.accent,
                    fontFamily: 'JetBrains Mono',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AddCatalogChip extends StatelessWidget {
  final VoidCallback onTap;

  const _AddCatalogChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.green.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.green.withValues(alpha: 0.35)),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add, size: 13, color: AppColors.green),
            SizedBox(width: 4),
            Text(
              '新增項目',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.green,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  const _CountBadge({
    required this.label,
    required this.color,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: selected ? 0.2 : 0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: color.withValues(alpha: selected ? 0.55 : 0.3),
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: color,
            fontFamily: 'JetBrains Mono',
            fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _AlbumSection extends StatelessWidget {
  final GlobalKey listKey;
  final List<DefectCategory> categories;
  final List<DefectPhoto> photos;
  final bool isFiltered;
  final Map<String, GlobalKey> categoryAnchorKeys;
  final ScrollController scrollController;
  final void Function(String category, String subCategory) onAddPhoto;
  final void Function(String category) onCategoryTap;
  final void Function(DefectPhoto photo) onPhotoTap;

  const _AlbumSection({
    required this.listKey,
    required this.categories,
    required this.photos,
    required this.isFiltered,
    required this.categoryAnchorKeys,
    required this.scrollController,
    required this.onAddPhoto,
    required this.onCategoryTap,
    required this.onPhotoTap,
  });

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            isFiltered ? '目前篩選沒有照片' : '尚無分類可顯示',
            style: const TextStyle(color: AppColors.text3, fontSize: 13),
          ),
        ),
      );
    }
    return ListView(
      key: listKey,
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(12, 12, 18, 100),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            '分類相簿',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.text2,
              fontFamily: 'JetBrains Mono',
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        ...categories.map((cat) {
          final catPhotos = photos.where((p) => p.category == cat.name).toList()
            ..sort((a, b) => a.index.compareTo(b.index));
          return KeyedSubtree(
            key: categoryAnchorKeys[cat.id],
            child: _CategoryAlbumCard(
              category: cat,
              photos: catPhotos,
              onAddPhoto: onAddPhoto,
              onCategoryTap: onCategoryTap,
              onPhotoTap: onPhotoTap,
            ),
          );
        }),
      ],
    );
  }
}

class _AddFromCatalogSheet extends StatelessWidget {
  final List<DefectCategory> categories;

  const _AddFromCatalogSheet({required this.categories});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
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
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '新增缺失項目',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '從完整清單選一個子項目直接拍攝',
                style: TextStyle(fontSize: 12, color: AppColors.text3),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 420,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: categories.map((cat) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${cat.icon} ${cat.name}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.text2,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: cat.subCategories.map((sub) {
                                return GestureDetector(
                                  onTap: () =>
                                      Navigator.pop(context, (cat.name, sub)),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface2,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      sub,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.text2,
                                      ),
                                    ),
                                  ),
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

class _CategoryAlbumCard extends StatelessWidget {
  final DefectCategory category;
  final List<DefectPhoto> photos;
  final void Function(String category, String subCategory) onAddPhoto;
  final void Function(String category) onCategoryTap;
  final void Function(DefectPhoto photo) onPhotoTap;

  const _CategoryAlbumCard({
    required this.category,
    required this.photos,
    required this.onAddPhoto,
    required this.onCategoryTap,
    required this.onPhotoTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(category.icon, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => onCategoryTap(category.name),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          category.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AppColors.text,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.open_in_new_rounded,
                        size: 13,
                        color: AppColors.text3,
                      ),
                    ],
                  ),
                ),
              ),
              Text(
                '${photos.length} 張',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.red,
                  fontFamily: 'JetBrains Mono',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (photos.isEmpty)
            _EmptyAlbumRow(
              onTap: () =>
                  onAddPhoto(category.name, category.subCategories.first),
            )
          else
            ...category.subCategories.map((sub) {
              final subPhotos =
                  photos.where((p) => p.subCategory == sub).toList()
                    ..sort((a, b) => a.index.compareTo(b.index));
              return _SubAlbumRow(
                title: sub,
                photos: subPhotos,
                onAdd: () => onAddPhoto(category.name, sub),
                onPhotoTap: onPhotoTap,
              );
            }),
        ],
      ),
    );
  }
}

class _EmptyAlbumRow extends StatelessWidget {
  final VoidCallback onTap;

  const _EmptyAlbumRow({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            '尚無照片',
            style: TextStyle(fontSize: 12, color: AppColors.text3),
          ),
        ),
        _AddPhotoCompactButton(onTap: onTap),
      ],
    );
  }
}

class _SubAlbumRow extends StatelessWidget {
  final String title;
  final List<DefectPhoto> photos;
  final VoidCallback onAdd;
  final void Function(DefectPhoto photo) onPhotoTap;

  const _SubAlbumRow({
    required this.title,
    required this.photos,
    required this.onAdd,
    required this.onPhotoTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.text2,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${photos.length}',
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.text3,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (photos.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '尚無照片',
                      style: TextStyle(fontSize: 12, color: AppColors.text3),
                    ),
                  ),
                  _AddPhotoCompactButton(onTap: onAdd),
                ],
              ),
            )
          else
            SizedBox(
              height: 112,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ...photos.map(
                    (p) =>
                        _AlbumPhotoTile(photo: p, onTap: () => onPhotoTap(p)),
                  ),
                  _AddPhotoTile(onTap: onAdd),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _AddPhotoCompactButton extends StatelessWidget {
  final VoidCallback onTap;

  const _AddPhotoCompactButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.add, size: 14),
      label: const Text(
        '新增',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.red,
        side: BorderSide(color: AppColors.red.withValues(alpha: 0.45)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        minimumSize: const Size(0, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
    );
  }
}

class _AlbumPhotoTile extends StatelessWidget {
  final DefectPhoto photo;
  final VoidCallback onTap;

  const _AlbumPhotoTile({required this.photo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final locationTagParts = <String>[];
    if (photo.building != null && photo.building!.trim().isNotEmpty) {
      locationTagParts.add(photo.building!.trim());
    }
    if (photo.floor != null && photo.floor!.trim().isNotEmpty) {
      locationTagParts.add(photo.floor!.trim());
    }
    final locationTag = locationTagParts.join('_');

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 98,
        margin: const EdgeInsets.only(right: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
          color: AppColors.surface,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(9),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    File(photo.uri).existsSync()
                        ? Image.file(File(photo.uri), fit: BoxFit.cover)
                        : Container(
                            color: AppColors.surface2,
                            child: const Icon(
                              Icons.broken_image,
                              color: AppColors.text3,
                              size: 24,
                            ),
                          ),
                    Positioned(
                      top: 4,
                      left: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          photo.index.toString().padLeft(2, '0'),
                          style: const TextStyle(
                            fontSize: 8,
                            fontFamily: 'JetBrains Mono',
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    if (locationTag.isNotEmpty)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            locationTag,
                            style: const TextStyle(
                              fontSize: 8,
                              color: Colors.black,
                              fontFamily: 'JetBrains Mono',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(5, 4, 5, 5),
              child: Text(
                photo.filename,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 8,
                  color: AppColors.text2,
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

class _AddPhotoTile extends StatelessWidget {
  final VoidCallback onTap;

  const _AddPhotoTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 98,
        margin: const EdgeInsets.only(right: 7),
        decoration: BoxDecoration(
          color: AppColors.red.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.red.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, size: 22, color: AppColors.red),
            SizedBox(height: 2),
            Text(
              '新增',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.red,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
