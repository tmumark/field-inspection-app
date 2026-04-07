// Phase 1 — 缺失拍攝 Screen (defect-module-guide.md §9)
// Context bar + 快速切換 chips + photo strip + LabelPanel overlay
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/defects.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/upload_queue.dart';
import '../../../core/utils/file_naming.dart';
import '../../../providers/auth_provider.dart';
import '../../../models/defect_photo.dart';
import '../../../providers/app_theme_provider.dart';
import '../../../providers/defect_provider.dart';
import '../../../providers/stair_provider.dart';
import '../../../providers/upload_provider.dart';
import '../../../widgets/app_handedness_toggle_button.dart';
import '../../../widgets/app_theme_toggle_button.dart';
import '../../../widgets/capture_action_panel.dart';
import '../../../widgets/control_dock.dart';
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
  String _currentStairContext = '';
  String _prefilledBuildingContext = '';
  String _prefilledFloorContext = '';
  String _prefilledSpaceContext = '';
  String _locationEntrySource = '';
  bool _enteredFromLocationFlow = false;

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
    final pendingLocation = ref.read(pendingDefectLocationProvider);
    final editFilename = ref.read(pendingEditFilenameProvider);

    if (pendingLocation != null) {
      _enteredFromLocationFlow = true;
      _prefilledBuildingContext = pendingLocation.building.trim();
      _currentStairContext = pendingLocation.stair.trim();
      _prefilledFloorContext = pendingLocation.floor.trim();
      _prefilledSpaceContext = pendingLocation.space.trim();
      _locationEntrySource = pendingLocation.source.trim();
    }

    // 預設值（若沒有帶入則使用第一個類別）
    _category = cat ?? kDefectCategories.first.name;
    _subCategory = sub ?? kDefectCategories.first.subCategories.first;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 清除 providers（已讀入 local state）
      ref.read(pendingDefectCategoryProvider.notifier).state = null;
      ref.read(pendingDefectSubCategoryProvider.notifier).state = null;
      ref.read(pendingDefectLocationProvider.notifier).state = null;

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
            _currentStairContext = photo.stair?.trim() ?? '';
            _enteredFromLocationFlow = false;
          });
        }
      } else if (cat != null || pendingLocation != null) {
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
      _currentStairContext = photo.stair?.trim() ?? '';
      _enteredFromLocationFlow = false;
    });
  }

  String get _backRoute => _enteredFromLocationFlow
      ? (_locationEntrySource == 'matrix'
            ? '/case/${widget.caseId}/location-matrix'
            : '/case/${widget.caseId}/stair-check')
      : '/case/${widget.caseId}/defect';

  String _effectiveBuilding(String currentBuilding) {
    if (_editingPhoto == null && _enteredFromLocationFlow) {
      return _prefilledBuildingContext;
    }
    return currentBuilding;
  }

  String _effectiveFloor(String currentFloor) {
    if (_editingPhoto == null && _enteredFromLocationFlow) {
      return _prefilledFloorContext;
    }
    return currentFloor;
  }

  Future<void> _switchToStairCapture() async {
    final stairs = ref.read(stairsProvider(widget.caseId));
    if (stairs.isEmpty) {
      _showInlineMessage('尚未建立樓梯結構，先建立後才能快速切換樓梯拍攝');
      return;
    }

    final currentBuilding = _effectiveBuilding(
      ref.read(currentDefectBuildingProvider(widget.caseId)),
    ).trim();
    final targetBuilding = (_editingPhoto?.building ?? currentBuilding).trim();
    final targetStair = (_editingPhoto?.stair ?? _currentStairContext).trim();
    final editedFloor = (_editingPhoto?.floor ?? '').trim();
    final rawFloor = editedFloor.isNotEmpty
        ? floorDisplayToRaw(editedFloor)
        : _effectiveFloor(
            ref.read(currentDefectFloorProvider(widget.caseId)),
          ).trim();
    final targetFloor = rawFloor.isEmpty ? '' : floorDisplay(rawFloor);

    if (targetBuilding.isNotEmpty) {
      ref
          .read(currentStairBuildingProvider(widget.caseId).notifier)
          .setBuilding(targetBuilding);
    }
    ref.read(selectedStairProvider(widget.caseId).notifier).state =
        targetStair.isEmpty ? null : '$targetBuilding||$targetStair';
    ref.read(pendingStairFloorProvider(widget.caseId).notifier).state =
        targetFloor.isEmpty ? null : targetFloor;

    await context.push('/case/${widget.caseId}/stair-check?return=defect');
  }

  Future<void> _openStructureSetup() async {
    await context.push('/case/${widget.caseId}/stair-setup');
  }

  void _showInlineMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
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
    final stairValue = _editingPhoto?.stair?.trim().isNotEmpty == true
        ? _editingPhoto!.stair!.trim()
        : (_currentStairContext.trim().isNotEmpty
              ? _currentStairContext.trim()
              : null);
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
          (current.stair ?? '') != (stairValue ?? '') ||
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
        newStair: stairValue,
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
          stair: stairValue,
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
        stair: stairValue,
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
      builder: (_) {
        final tokens = context.appTheme;
        return AlertDialog(
          backgroundColor: tokens.panel,
          title: Text(
            '暫存未標記',
            style: TextStyle(color: tokens.text, fontWeight: FontWeight.w900),
          ),
          content: Text(
            '這張照片會先存成未標記，之後可在缺失列表點 ✏️ 補上棟別、樓層與空間。要先暫存嗎？',
            style: TextStyle(color: tokens.textMuted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('返回標記', style: TextStyle(color: tokens.textMuted)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                '暫存',
                style: TextStyle(
                  color: tokens.accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        );
      },
    );
    if (confirm != true || !mounted || _pendingUri == null) return;

    final notifier = ref.read(defectPhotosProvider(widget.caseId).notifier);
    final idx = notifier.nextIndexForCategory(category);
    final currentBuilding = _effectiveBuilding(
      ref.read(currentDefectBuildingProvider(widget.caseId)),
    );
    final currentFloor = _effectiveFloor(
      ref.read(currentDefectFloorProvider(widget.caseId)),
    );
    final shouldKeepLocation = _enteredFromLocationFlow;
    final filename = buildDefectFilename(
      idx,
      subCategory,
      shouldKeepLocation ? currentFloor : null,
      null,
      building: shouldKeepLocation ? currentBuilding : null,
    );
    final photo = DefectPhoto(
      index: idx,
      category: category,
      subCategory: subCategory,
      building: shouldKeepLocation && currentBuilding.trim().isNotEmpty
          ? currentBuilding.trim()
          : null,
      stair: shouldKeepLocation && _currentStairContext.trim().isNotEmpty
          ? _currentStairContext.trim()
          : null,
      floor: shouldKeepLocation && currentFloor.trim().isNotEmpty
          ? floorDisplay(currentFloor)
          : null,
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
    context.go(_backRoute);
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final photos = ref.watch(defectPhotosProvider(widget.caseId));
    final currentBuilding = ref.watch(
      currentDefectBuildingProvider(widget.caseId),
    );
    final currentFloor = ref.watch(currentDefectFloorProvider(widget.caseId));
    final panelBuilding = _effectiveBuilding(currentBuilding);
    final panelFloor = _effectiveFloor(currentFloor);
    final recentBuildings = ref.watch(recentBuildingsProvider(widget.caseId));
    final recentSpaces = ref.watch(recentSpacesProvider(widget.caseId));
    final pinnedSpaces = ref.watch(pinnedSpacesProvider(widget.caseId));
    final stairs = ref.watch(stairsProvider(widget.caseId));
    final handedness = ref.watch(appHandednessProvider);
    final preferPrimaryOnLeft = handedness == AppHandedness.left;
    final hasStairStructure = stairs.isNotEmpty;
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
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: _panelOpen ? null : () => context.go(_backRoute),
        ),
        title: const Text(
          '缺失拍攝',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
        actions: [
          TextButton.icon(
            onPressed: _openStructureSetup,
            icon: const Icon(Icons.account_tree_outlined, size: 18),
            label: const Text(
              '結構',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          TextButton.icon(
            onPressed: hasStairStructure ? _switchToStairCapture : null,
            icon: const Icon(Icons.stairs_outlined, size: 18),
            label: const Text(
              '樓梯',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          const AppHandednessToggleButton(padding: EdgeInsets.only(right: 4)),
          const AppThemeToggleButton(),
        ],
      ),
      bottomNavigationBar: _panelOpen
          ? null
          : BottomActionDock(
              label: '操作',
              child: CaptureActionPanel(
                shootLabel: '拍攝',
                accentColor: tokens.accent,
                preferPrimaryOnLeft: preferPrimaryOnLeft,
                onShoot: () => _pick(ImageSource.camera),
                onGallery: () => _pick(ImageSource.gallery),
                onDone: () => context.go(_backRoute),
                onCancel: () => context.go(_backRoute),
              ),
            ),
      body: Stack(
        children: [
          // ── 主要內容 ────────────────────────────────────────────
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TopFunctionDock(
                label: '功能',
                child: Column(
                  children: [
                    _ContextBar(
                      category: _category,
                      subCategory: _subCategory,
                      enabled: !_panelOpen && !_enteredFromLocationFlow,
                      onSwitch: _goBackToDefectList,
                    ),
                    const SizedBox(height: 8),
                    _QuickSwitchRow(
                      catData: catData,
                      activeSubCategory: _subCategory,
                      enabled: !_panelOpen,
                      showSwitchCategory: !_enteredFromLocationFlow,
                      onSelect: _focusSubCategory,
                      onSwitchCategory: _goBackToDefectList,
                    ),
                  ],
                ),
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
                currentBuilding: panelBuilding,
                currentStair: _editingPhoto?.stair ?? _currentStairContext,
                currentFloor: panelFloor,
                currentSpace: _editingPhoto?.space ?? _prefilledSpaceContext,
                lockLocation: _editingPhoto == null && _enteredFromLocationFlow,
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
                preferPrimaryOnLeft: preferPrimaryOnLeft,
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
    final tokens = context.appTheme;
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: tokens.panelRaised,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tokens.stroke),
            ),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 18,
                  decoration: BoxDecoration(
                    color: tokens.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$category / $subCategory',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: tokens.text,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: enabled ? onSwitch : null,
          child: Opacity(
            opacity: enabled ? 1.0 : 0.35,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: tokens.panelRaised,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tokens.stroke),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '切換',
                    style: TextStyle(
                      fontSize: 12,
                      color: tokens.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.chevron_right, size: 14, color: tokens.textMuted),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── 快速切換子類別 chips ───────────────────────────────────────────

class _QuickSwitchRow extends StatelessWidget {
  final DefectCategory catData;
  final String activeSubCategory;
  final bool enabled;
  final bool showSwitchCategory;
  final void Function(String sub) onSelect;
  final VoidCallback onSwitchCategory; // ＋換類別 → 返回缺失列表

  const _QuickSwitchRow({
    required this.catData,
    required this.activeSubCategory,
    required this.enabled,
    this.showSwitchCategory = true,
    required this.onSelect,
    required this.onSwitchCategory,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    // 子類別 chips + 末尾一個「＋換類別」chip
    final totalCount =
        catData.subCategories.length + (showSwitchCategory ? 1 : 0);
    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: totalCount,
        separatorBuilder: (_, index) => const SizedBox(width: 7),
        itemBuilder: (ctx, i) {
          if (showSwitchCategory && i == catData.subCategories.length) {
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
                    color: tokens.panelRaised,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: tokens.stroke),
                  ),
                  child: Text(
                    '切類別',
                    style: TextStyle(fontSize: 12, color: tokens.textSubtle),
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isActive ? tokens.tableCellIssue : tokens.panelRaised,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isActive ? tokens.danger : tokens.stroke,
                  width: isActive ? 1.5 : 1,
                ),
              ),
              child: Text(
                sub,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.normal,
                  color: isActive ? tokens.danger : tokens.textMuted,
                ),
              ),
            ),
          );
        },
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
    final tokens = context.appTheme;
    if (photos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            '尚無照片，先拍一張後會依子項目分組顯示',
            style: TextStyle(fontSize: 13, color: tokens.textSubtle),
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
                        style: TextStyle(
                          fontSize: 13,
                          color: tokens.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${subPhotos.length}',
                        style: TextStyle(
                          fontSize: 10,
                          color: tokens.textSubtle,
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
                        color: tokens.panel,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: tokens.stroke),
                      ),
                      child: Text(
                        '尚無照片',
                        style: TextStyle(
                          fontSize: 12,
                          color: tokens.textSubtle,
                        ),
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
    final tokens = context.appTheme;
    final status = isFailed
        ? '失敗'
        : uploadProgress != null
        ? '${(uploadProgress! * 100).clamp(0, 100).toStringAsFixed(0)}%'
        : isPending
        ? '待傳'
        : null;
    final statusColor = isFailed
        ? tokens.danger
        : uploadProgress != null
        ? tokens.accent
        : tokens.textMuted;

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Container(
          decoration: BoxDecoration(
            color: tokens.panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tokens.stroke),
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
                              color: tokens.panelRaised,
                              child: Icon(
                                Icons.broken_image,
                                color: tokens.textSubtle,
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
                  style: TextStyle(
                    fontSize: 10,
                    color: tokens.textMuted,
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
    final tokens = context.appTheme;
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.stroke),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: tokens.stroke,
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
                    backgroundColor: tokens.danger,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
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
                    foregroundColor: tokens.danger,
                    side: BorderSide(color: tokens.danger),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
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
