// Phase 1 — 缺失拍攝 Screen (defect-module-guide.md §9)
// Context bar + 快速切換 chips + photo strip + LabelPanel overlay
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/colors.dart';
import '../../../core/constants/defects.dart';
import '../../../core/services/upload_queue.dart';
import '../../../core/utils/file_naming.dart';
import '../../../providers/auth_provider.dart';
import '../../../models/defect_photo.dart';
import '../../../providers/defect_provider.dart';
import '../../../providers/stair_provider.dart';
import '../../../providers/upload_provider.dart';
import '../../../widgets/capture_action_panel.dart';
import '../../../widgets/label_panel.dart';
import 'defect_markup_screen.dart';

class DefectShootScreen extends ConsumerStatefulWidget {
  final String caseId;
  const DefectShootScreen({super.key, required this.caseId});

  @override
  ConsumerState<DefectShootScreen> createState() => _DefectShootScreenState();
}

class _DefectShootScreenState extends ConsumerState<DefectShootScreen> {
  final _picker = ImagePicker();
  final _groupedScrollController = ScrollController();
  StreamSubscription<UploadTask>? _uploadCompletedSub;
  final Map<String, GlobalKey> _subSectionKeys = {};
  String _subKeyForCategory = '';

  // ── 目前拍攝 context ──────────────────────────────────────────────
  late String _category;
  late String _subCategory;

  // ── Panel 狀態 ────────────────────────────────────────────────────
  String? _pendingUri; // 剛拍的照片 URI（新照片 mode）
  DefectPhoto? _editingPhoto; // 非 null = edit mode

  bool get _panelOpen => _pendingUri != null;

  // ── Init ──────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();

    _uploadCompletedSub = UploadQueue.instance.completedStream.listen((task) {
      if (!mounted || task.caseId != widget.caseId) return;
      if (!task.relativePath.startsWith('缺失/')) return;
      final uploadedUrl = task.uploadedUrl;
      if (uploadedUrl == null || uploadedUrl.isEmpty) return;
      final filename = task.relativePath.split('/').last;
      ref
          .read(defectPhotosProvider(widget.caseId).notifier)
          .markUploaded(filename, uploadedUrl);
    });

    // 從列表頁帶入的 context
    final cat = ref.read(pendingDefectCategoryProvider);
    final sub = ref.read(pendingDefectSubCategoryProvider);
    final editFilename = ref.read(pendingEditFilenameProvider);

    // 預設值（若沒有帶入則使用第一個類別）
    _category = cat ?? kDefectCategories.first.name;
    _subCategory = sub ?? kDefectCategories.first.subCategories.first;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 清除 providers（已讀入 local state）
      ref.read(pendingDefectCategoryProvider.notifier).state = null;
      ref.read(pendingDefectSubCategoryProvider.notifier).state = null;

      if (!mounted) return;

      if (editFilename != null) {
        // Edit mode：開啟 panel 編輯已存照片
        ref.read(pendingEditFilenameProvider.notifier).state = null;
        final photos = ref.read(defectPhotosProvider(widget.caseId));
        final photo = photos.cast<DefectPhoto?>().firstWhere(
          (p) => p?.filename == editFilename,
          orElse: () => null,
        );
        if (photo != null && mounted) {
          setState(() {
            _editingPhoto = photo;
            _pendingUri = photo.uri;
          });
        }
      } else if (cat != null) {
        // 從列表頁帶入 context → 自動觸發相機
        _pickSource();
      }
    });
  }

  @override
  void dispose() {
    _uploadCompletedSub?.cancel();
    _groupedScrollController.dispose();
    super.dispose();
  }

  // ── Category helpers ──────────────────────────────────────────────

  DefectCategory get _currentCatData {
    return kDefectCategories.firstWhere(
      (c) => c.name == _category,
      orElse: () => kDefectCategories.first,
    );
  }

  void _ensureSubSectionKeys(DefectCategory catData) {
    if (_subKeyForCategory == catData.name && _subSectionKeys.isNotEmpty) {
      return;
    }
    _subSectionKeys
      ..clear()
      ..addEntries(
        catData.subCategories.map(
          (sub) => MapEntry(sub, GlobalKey(debugLabel: '${catData.id}_$sub')),
        ),
      );
    _subKeyForCategory = catData.name;
  }

  void _focusSubCategory(String subCategory) {
    setState(() => _subCategory = subCategory);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_groupedScrollController.hasClients) return;
      if (subCategory == _currentCatData.subCategories.first) {
        _groupedScrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 230),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      final ctx = _subSectionKeys[subCategory]?.currentContext;
      if (ctx == null) return;
      final render = ctx.findRenderObject();
      if (render == null) return;
      final viewport = RenderAbstractViewport.of(render);
      final rawOffset = viewport.getOffsetToReveal(render, 0).offset;
      final target = rawOffset.clamp(
        0.0,
        _groupedScrollController.position.maxScrollExtent,
      );
      _groupedScrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 230),
        curve: Curves.easeOutCubic,
      );
    });
  }

  // ── Photo pick ────────────────────────────────────────────────────

  Future<void> _pickSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _SourceSheet(),
    );
    if (source == null) return;
    await _pick(source);
  }

  Future<void> _pick(ImageSource source) async {
    final xfile = await _picker.pickImage(source: source);
    if (xfile == null) return;
    setState(() {
      _pendingUri = xfile.path;
      _editingPhoto = null; // new mode
    });
  }

  void _openEditPanel(DefectPhoto photo) {
    setState(() {
      _category = photo.category;
      _subCategory = photo.subCategory;
      _editingPhoto = photo;
      _pendingUri = photo.uri;
    });
  }

  // ── LabelPanel callbacks ──────────────────────────────────────────

  void _confirmLabel(
    String category,
    String subCategory,
    String building,
    String floor,
    String space,
    String description,
  ) {
    final notifier = ref.read(defectPhotosProvider(widget.caseId).notifier);
    final buildingValue = building.trim().isNotEmpty ? building.trim() : null;
    final floorValue = floor.isNotEmpty ? floorDisplay(floor) : null;
    final spaceValue = space.isNotEmpty ? space : null;
    final descriptionValue = description.isNotEmpty ? description : null;

    if (_editingPhoto != null) {
      final current = _editingPhoto!;
      final pendingUri = _pendingUri;
      final isUploading = UploadQueue.instance.isUploadingByLocalPath(
        caseId: widget.caseId,
        localFilePath: current.uri,
      );
      if (isUploading) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('照片上傳中，暫時無法修改分類')));
        }
        return;
      }

      final movedCategory = current.category != category;
      final newIndex = movedCategory
          ? notifier.nextIndexForCategory(category)
          : current.index;
      final newFilename = buildDefectFilename(
        newIndex,
        subCategory,
        floor.isNotEmpty ? floor : null,
        space.isNotEmpty ? space : null,
        building: buildingValue,
      );
      final hasChanged =
          (pendingUri != null && pendingUri != current.uri) ||
          current.category != category ||
          current.subCategory != subCategory ||
          (current.building ?? '') != (buildingValue ?? '') ||
          (current.floor ?? '') != (floorValue ?? '') ||
          (current.space ?? '') != (spaceValue ?? '') ||
          (current.description ?? '') != (descriptionValue ?? '') ||
          current.index != newIndex ||
          current.filename != newFilename;

      notifier.updatePhotoAll(
        current.filename,
        newFilename,
        newIndex: newIndex,
        newCategory: category,
        newSubCategory: subCategory,
        newBuilding: buildingValue,
        newFloor: floorValue,
        newSpace: spaceValue,
        newDescription: descriptionValue,
        clearUploadedUrl: hasChanged,
      );
      if (pendingUri != null && pendingUri != current.uri) {
        notifier.replacePhotoUri(newFilename, pendingUri);
      }

      if (hasChanged) {
        final updated = current.copyWith(
          index: newIndex,
          category: category,
          subCategory: subCategory,
          building: buildingValue,
          floor: floorValue,
          space: spaceValue,
          description: descriptionValue,
          filename: newFilename,
          uri: pendingUri ?? current.uri,
          uploadedUrl: null,
        );
        unawaited(_requeueEditedUpload(current.uri, updated));
      }
    } else {
      // 新照片：nextIndex per-category
      final idx = notifier.nextIndexForCategory(category);
      final filename = buildDefectFilename(
        idx,
        subCategory,
        floor.isNotEmpty ? floor : null,
        space.isNotEmpty ? space : null,
        building: buildingValue,
      );
      final photo = DefectPhoto(
        index: idx,
        category: category,
        subCategory: subCategory,
        building: buildingValue,
        floor: floorValue,
        space: spaceValue,
        description: descriptionValue,
        filename: filename,
        uri: _pendingUri!,
      );
      notifier.addPhoto(photo);
      _enqueueDefectUpload(photo);
    }

    setState(() {
      _category = category;
      _subCategory = subCategory;
    });

    ref
        .read(currentDefectBuildingProvider(widget.caseId).notifier)
        .setBuilding(building);
    // 跨 shot 保留樓層
    if (floor.isNotEmpty) {
      ref
          .read(currentDefectFloorProvider(widget.caseId).notifier)
          .setFloor(floor);
    }
    if (building.trim().isNotEmpty) {
      ref
          .read(recentBuildingsProvider(widget.caseId).notifier)
          .addBuilding(building.trim());
      ref
          .read(defectBuildingTabsProvider(widget.caseId).notifier)
          .addBuilding(building.trim());
    }
    // 更新最近空間
    if (space.isNotEmpty) {
      ref.read(recentSpacesProvider(widget.caseId).notifier).addSpace(space);
    }

    _closePanel();
  }

  /// Skip：新照片 mode → 仍存照片但不帶 floor/space（defect-module-guide.md §10.4）
  /// Edit mode → 直接取消，不做修改
  void _skipLabel(String category, String subCategory) {
    if (_editingPhoto != null) {
      _closePanel();
      return;
    }
    unawaited(_confirmSkipAndSave(category, subCategory));
  }

  Future<void> _confirmSkipAndSave(String category, String subCategory) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          '暫存未標記',
          style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w900),
        ),
        content: const Text(
          '這張照片會先存成未標記，之後可在缺失列表點 ✏️ 補上棟別、樓層與空間。要先暫存嗎？',
          style: TextStyle(color: AppColors.text2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('返回標記', style: TextStyle(color: AppColors.text2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              '暫存',
              style: TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted || _pendingUri == null) return;

    final notifier = ref.read(defectPhotosProvider(widget.caseId).notifier);
    final idx = notifier.nextIndexForCategory(category);
    final filename = buildDefectFilename(idx, subCategory, null, null);
    final photo = DefectPhoto(
      index: idx,
      category: category,
      subCategory: subCategory,
      filename: filename,
      uri: _pendingUri!,
    );
    notifier.addPhoto(photo);
    _enqueueDefectUpload(photo);
    setState(() {
      _category = category;
      _subCategory = subCategory;
    });
    _closePanel();
  }

  void _cancelLabel() {
    FocusScope.of(context).unfocus();
    _closePanel();
  }

  void _deletePhoto() {
    if (_editingPhoto == null) return;
    final isUploading = UploadQueue.instance.isUploadingByLocalPath(
      caseId: widget.caseId,
      localFilePath: _editingPhoto!.uri,
    );
    if (isUploading) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('照片上傳中，暫時無法刪除')));
      }
      return;
    }
    unawaited(
      UploadQueue.instance.removePendingByLocalPath(
        caseId: widget.caseId,
        localFilePath: _editingPhoto!.uri,
      ),
    );
    ref
        .read(defectPhotosProvider(widget.caseId).notifier)
        .removePhoto(_editingPhoto!.filename);
    _closePanel();
  }

  Future<void> _retakePhoto() async {
    if (_editingPhoto == null) return;
    final current = _editingPhoto!;
    final isUploading = UploadQueue.instance.isUploadingByLocalPath(
      caseId: widget.caseId,
      localFilePath: current.uri,
    );
    if (isUploading) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('照片上傳中，暫時無法重拍')));
      }
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _SourceSheet(),
    );
    if (source == null) return;
    final xfile = await _picker.pickImage(source: source);
    if (xfile == null) return;

    await UploadQueue.instance.removePendingByLocalPath(
      caseId: widget.caseId,
      localFilePath: current.uri,
    );
    ref
        .read(defectPhotosProvider(widget.caseId).notifier)
        .replacePhotoUri(current.filename, xfile.path);

    final updated = ref
        .read(defectPhotosProvider(widget.caseId))
        .cast<DefectPhoto?>()
        .firstWhere((p) => p?.filename == current.filename, orElse: () => null);
    if (updated != null) {
      await _enqueueDefectUpload(updated);
      if (mounted) {
        setState(() {
          _editingPhoto = updated;
          _pendingUri = updated.uri;
        });
      }
    }

    try {
      final oldFile = File(current.uri);
      if (oldFile.existsSync()) await oldFile.delete();
    } catch (_) {}
  }

  Future<void> _openMarkupEditor() async {
    final uri = _pendingUri;
    if (uri == null) return;
    final outputPath = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => DefectMarkupScreen(imagePath: uri)),
    );
    if (!mounted || outputPath == null || outputPath.isEmpty) return;
    setState(() => _pendingUri = outputPath);
  }

  void _closePanel() {
    setState(() {
      _pendingUri = null;
      _editingPhoto = null;
    });
  }

  Future<void> _enqueueDefectUpload(DefectPhoto photo) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    await UploadQueue.instance.enqueue(
      UploadTask(
        id: 'defect_${DateTime.now().microsecondsSinceEpoch}',
        uid: uid,
        caseId: widget.caseId,
        relativePath: '${photo.folderPath}${photo.filename}',
        localFilePath: photo.uri,
      ),
    );
  }

  Future<void> _requeueEditedUpload(
    String localFilePath,
    DefectPhoto updatedPhoto,
  ) async {
    await UploadQueue.instance.removePendingByLocalPath(
      caseId: widget.caseId,
      localFilePath: localFilePath,
    );
    await _enqueueDefectUpload(updatedPhoto);
  }

  // ── 換類別：返回缺失列表（old-prototype 風格：換› 直接返回）──────

  void _goBackToDefectList() {
    context.go('/case/${widget.caseId}/defect');
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(defectPhotosProvider(widget.caseId));
    final currentBuilding = ref.watch(
      currentDefectBuildingProvider(widget.caseId),
    );
    final currentFloor = ref.watch(currentDefectFloorProvider(widget.caseId));
    final recentBuildings = ref.watch(recentBuildingsProvider(widget.caseId));
    final recentSpaces = ref.watch(recentSpacesProvider(widget.caseId));
    final pinnedSpaces = ref.watch(pinnedSpacesProvider(widget.caseId));
    final stairs = ref.watch(stairsProvider(widget.caseId));
    final maxStairFloor = stairs.isEmpty
        ? null
        : stairs.map((s) => s.top).fold<int>(1, (m, top) => top > m ? top : m);
    final queueTasks =
        ref.watch(uploadQueueStreamProvider).valueOrNull ??
        const <UploadTask>[];
    final pendingPaths = <String>{};
    final failedPaths = <String>{};
    final uploadingProgress = <String, double>{};
    for (final t in queueTasks) {
      if (t.caseId != widget.caseId || t.uploadedUrl != null) continue;
      if (t.permanentlyFailed) {
        failedPaths.add(t.localFilePath);
      } else if (t.isUploading) {
        uploadingProgress[t.localFilePath] = t.progress;
      } else {
        pendingPaths.add(t.localFilePath);
      }
    }
    final catData = _currentCatData;
    _ensureSubSectionKeys(catData);
    final defectNotifier = ref.read(
      defectPhotosProvider(widget.caseId).notifier,
    );

    // 目前類別下的所有照片（按 index 排序，供分組顯示/預覽）
    final catPhotos = photos.where((p) => p.category == _category).toList()
      ..sort((a, b) => a.index.compareTo(b.index));

    // previewIndex：panel 預覽用
    final nextIndexByCategory = <String, int>{
      for (final c in kDefectCategories)
        c.name: defectNotifier.nextIndexForCategory(c.name),
    };
    final previewIndex =
        _editingPhoto?.index ?? (nextIndexByCategory[_category] ?? 1);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: _panelOpen
              ? null
              : () => context.go('/case/${widget.caseId}/defect'),
        ),
        title: const Text(
          '缺失拍攝',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
      ),
      body: Stack(
        children: [
          // ── 主要內容 ────────────────────────────────────────────
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Context bar：目前 category / subCategory + 換› 按鈕
              _ContextBar(
                category: _category,
                subCategory: _subCategory,
                enabled: !_panelOpen,
                onSwitch: _goBackToDefectList,
              ),

              // 快速切換子類別 chips（末尾有「＋換類別」返回列表）
              _QuickSwitchRow(
                catData: catData,
                activeSubCategory: _subCategory,
                enabled: !_panelOpen,
                onSelect: _focusSubCategory,
                onSwitchCategory: _goBackToDefectList,
              ),

              Expanded(
                child: _GroupedSubAlbumSection(
                  catData: catData,
                  photos: catPhotos,
                  scrollController: _groupedScrollController,
                  sectionKeys: _subSectionKeys,
                  enabled: !_panelOpen,
                  pendingPaths: pendingPaths,
                  failedPaths: failedPaths,
                  uploadingProgressByPath: uploadingProgress,
                  onPhotoTap: _openEditPanel,
                ),
              ),

              // 拍攝按鈕區
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                child: CaptureActionPanel(
                  shootLabel: '拍攝',
                  accentColor: AppColors.accent,
                  onShoot: _panelOpen ? null : () => _pick(ImageSource.camera),
                  onGallery: _panelOpen
                      ? null
                      : () => _pick(ImageSource.gallery),
                  onDone: _panelOpen
                      ? null
                      : () => context.go('/case/${widget.caseId}/defect'),
                  onCancel: _panelOpen
                      ? null
                      : () => context.go('/case/${widget.caseId}/defect'),
                ),
              ),
            ],
          ),

          // ── 遮罩（panel 開啟時阻擋底層互動）──────────────────────
          if (_panelOpen)
            GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: Container(color: Colors.black.withValues(alpha: 0.45)),
            ),

          // ── Label Panel ──────────────────────────────────────────
          if (_panelOpen)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LabelPanel(
                key: ValueKey(_editingPhoto?.filename ?? 'new_panel'),
                currentBuilding: currentBuilding,
                currentFloor: currentFloor,
                recentBuildings: recentBuildings,
                recentSpaces: recentSpaces,
                pinnedSpaces: pinnedSpaces,
                maxStairFloor: maxStairFloor,
                categories: kDefectCategories,
                nextIndexByCategory: nextIndexByCategory,
                category: _category,
                subCategory: _subCategory,
                previewIndex: previewIndex,
                previewPhotoUri: _pendingUri!,
                editingPhoto: _editingPhoto,
                onAddRecentBuilding: (value) => ref
                    .read(recentBuildingsProvider(widget.caseId).notifier)
                    .addBuilding(value),
                onRemoveRecentBuilding: (value) => ref
                    .read(recentBuildingsProvider(widget.caseId).notifier)
                    .removeBuilding(value),
                onUpdatePinnedSpace: (index, value) => ref
                    .read(pinnedSpacesProvider(widget.caseId).notifier)
                    .setPin(index, value),
                onConfirm: _confirmLabel,
                onSkip: _skipLabel,
                onCancel: _cancelLabel,
                onAnnotate: _openMarkupEditor,
                onRetake: _editingPhoto != null ? _retakePhoto : null,
                onDelete: _editingPhoto != null ? _deletePhoto : null,
              ),
            ),
        ],
      ),
    );
  }
}

// ── Context bar ────────────────────────────────────────────────────

class _ContextBar extends StatelessWidget {
  final String category;
  final String subCategory;
  final bool enabled;
  final VoidCallback onSwitch;

  const _ContextBar({
    required this.category,
    required this.subCategory,
    required this.enabled,
    required this.onSwitch,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.red.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: AppColors.red.withValues(alpha: 0.3)),
            ),
            child: Text(
              '$category › $subCategory',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.red,
              ),
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: enabled ? onSwitch : null,
            child: Opacity(
              opacity: enabled ? 1.0 : 0.35,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface2,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '換',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.text2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(width: 2),
                    Icon(Icons.chevron_right, size: 14, color: AppColors.text2),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── 快速切換子類別 chips ───────────────────────────────────────────

class _QuickSwitchRow extends StatelessWidget {
  final DefectCategory catData;
  final String activeSubCategory;
  final bool enabled;
  final void Function(String sub) onSelect;
  final VoidCallback onSwitchCategory; // ＋換類別 → 返回缺失列表

  const _QuickSwitchRow({
    required this.catData,
    required this.activeSubCategory,
    required this.enabled,
    required this.onSelect,
    required this.onSwitchCategory,
  });

  @override
  Widget build(BuildContext context) {
    // 子類別 chips + 末尾一個「＋換類別」chip
    final totalCount = catData.subCategories.length + 1;
    return Container(
      color: AppColors.surface.withValues(alpha: 0.7),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: SizedBox(
        height: 32,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: totalCount,
          separatorBuilder: (_, index) => const SizedBox(width: 7),
          itemBuilder: (ctx, i) {
            // 最後一格：＋換類別
            if (i == catData.subCategories.length) {
              return GestureDetector(
                onTap: enabled ? onSwitchCategory : null,
                child: Opacity(
                  opacity: enabled ? 1.0 : 0.4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface2,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.border,
                        style: BorderStyle.solid,
                      ),
                    ),
                    child: const Text(
                      '＋換類別',
                      style: TextStyle(fontSize: 12, color: AppColors.text3),
                    ),
                  ),
                ),
              );
            }
            final sub = catData.subCategories[i];
            final isActive = activeSubCategory == sub;
            return GestureDetector(
              onTap: enabled ? () => onSelect(sub) : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.red.withValues(alpha: 0.15)
                      : AppColors.surface2,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isActive ? AppColors.red : AppColors.border,
                    width: isActive ? 1.5 : 1,
                  ),
                ),
                child: Text(
                  sub,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.normal,
                    color: isActive ? AppColors.red : AppColors.text2,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GroupedSubAlbumSection extends StatelessWidget {
  final DefectCategory catData;
  final List<DefectPhoto> photos;
  final ScrollController scrollController;
  final Map<String, GlobalKey> sectionKeys;
  final bool enabled;
  final Set<String> pendingPaths;
  final Set<String> failedPaths;
  final Map<String, double> uploadingProgressByPath;
  final void Function(DefectPhoto photo) onPhotoTap;

  const _GroupedSubAlbumSection({
    required this.catData,
    required this.photos,
    required this.scrollController,
    required this.sectionKeys,
    required this.enabled,
    required this.pendingPaths,
    required this.failedPaths,
    required this.uploadingProgressByPath,
    required this.onPhotoTap,
  });

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            '尚無照片，先拍一張後會依子項目分組顯示',
            style: TextStyle(fontSize: 13, color: AppColors.text3),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final grouped = <String, List<DefectPhoto>>{};
    for (final sub in catData.subCategories) {
      grouped[sub] = [];
    }
    for (final p in photos) {
      grouped.putIfAbsent(p.subCategory, () => []);
      grouped[p.subCategory]!.add(p);
    }
    final orderedSubs = <String>[
      ...catData.subCategories,
      ...grouped.keys.where((s) => !catData.subCategories.contains(s)),
    ];

    return SingleChildScrollView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...orderedSubs.map((sub) {
            final subPhotos = grouped[sub] ?? const <DefectPhoto>[];
            return Padding(
              key: sectionKeys[sub],
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        sub,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.text2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${subPhotos.length}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.text3,
                          fontFamily: 'JetBrains Mono',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (subPhotos.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Text(
                        '尚無照片',
                        style: TextStyle(fontSize: 12, color: AppColors.text3),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: subPhotos.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 0.68,
                          ),
                      itemBuilder: (_, i) {
                        final photo = subPhotos[i];
                        return _DefectPhotoCard(
                          photo: photo,
                          enabled: enabled,
                          onTap: () => onPhotoTap(photo),
                          isPending: pendingPaths.contains(photo.uri),
                          isFailed: failedPaths.contains(photo.uri),
                          uploadProgress: uploadingProgressByPath[photo.uri],
                        );
                      },
                    ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _DefectPhotoCard extends StatelessWidget {
  final DefectPhoto photo;
  final bool enabled;
  final VoidCallback onTap;
  final bool isPending;
  final bool isFailed;
  final double? uploadProgress;

  const _DefectPhotoCard({
    required this.photo,
    required this.enabled,
    required this.onTap,
    required this.isPending,
    required this.isFailed,
    required this.uploadProgress,
  });

  @override
  Widget build(BuildContext context) {
    final status = isFailed
        ? '失敗'
        : uploadProgress != null
        ? '${(uploadProgress! * 100).clamp(0, 100).toStringAsFixed(0)}%'
        : isPending
        ? '待傳'
        : null;
    final statusColor = isFailed
        ? AppColors.red
        : uploadProgress != null
        ? AppColors.accent
        : AppColors.text2;

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(11),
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
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            photo.index.toString().padLeft(2, '0'),
                            style: const TextStyle(
                              fontSize: 8,
                              color: Colors.white,
                              fontFamily: 'JetBrains Mono',
                            ),
                          ),
                        ),
                      ),
                      if (status != null)
                        Positioned(
                          left: 5,
                          bottom: 5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.62),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: statusColor.withValues(alpha: 0.9),
                              ),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                fontSize: 8,
                                color: statusColor,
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
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
                child: Text(
                  photo.filename,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.text2,
                    fontFamily: 'JetBrains Mono',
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

// ── Source picker sheet ────────────────────────────────────────────

class _SourceSheet extends StatelessWidget {
  const _SourceSheet();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context, ImageSource.camera),
                  icon: const Icon(Icons.camera_alt, size: 18),
                  label: const Text(
                    '拍照',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context, ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text(
                    '從相簿',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.red,
                    side: const BorderSide(color: AppColors.red),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
