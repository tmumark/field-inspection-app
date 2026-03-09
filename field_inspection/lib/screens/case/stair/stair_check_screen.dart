// Phase 1 — 樓梯 Check Screen (inline floor panel, CLAUDE.md §10.4)
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/colors.dart';
import '../../../core/services/upload_queue.dart';
import '../../../core/utils/file_naming.dart';
import '../../../models/stair_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stair_provider.dart';
import '../../../providers/upload_provider.dart';
import '../../../widgets/floor_panel.dart';
import '../../../widgets/progress_bar.dart';

class StairCheckScreen extends ConsumerStatefulWidget {
  final String caseId;
  const StairCheckScreen({super.key, required this.caseId});

  @override
  ConsumerState<StairCheckScreen> createState() => _StairCheckScreenState();
}

class _StairCheckScreenState extends ConsumerState<StairCheckScreen> {
  final _picker = ImagePicker();
  final _stairsScrollController = ScrollController();
  final Map<String, GlobalKey> _stairSectionKeys = {};
  bool _didApplyInitialTarget = false;
  String? _focusedStairKey;

  // Currently open panel
  String? _panelBuilding;
  String? _panelStairName;
  String? _panelFloor; // display format e.g. "2F"

  String _stairKey(Stair stair) => '${stair.buildingValue}||${stair.name}';

  @override
  void dispose() {
    _stairsScrollController.dispose();
    super.dispose();
  }

  Future<void> _shoot(String building, String stairName, String floor) async {
    await _pick(building, stairName, floor, ImageSource.camera);
  }

  Future<void> _gallery(String building, String stairName, String floor) async {
    await _pick(building, stairName, floor, ImageSource.gallery);
  }

  Future<void> _pick(
    String building,
    String stairName,
    String floor,
    ImageSource source,
  ) async {
    final xfile = await _picker.pickImage(source: source);
    if (xfile == null) return;
    final photos = ref
        .read(stairPhotosProvider(widget.caseId).notifier)
        .photosFor(stairName, floor, building: building);
    final photoNumber = photos.length + 1;
    final base = buildStairFilename(floor, building: building);
    final filename = photoNumber == 1
        ? base
        : buildStairMultiFilename(base, floorDisplay(floor), photoNumber - 1);
    ref
        .read(stairPhotosProvider(widget.caseId).notifier)
        .addPhoto(
          stairName: stairName,
          floor: floor,
          building: building,
          localPath: xfile.path,
          filename: filename,
        );
    await _enqueueStairUpload(
      localPath: xfile.path,
      building: building,
      stairName: stairName,
      floor: floor,
      photoNumber: photoNumber,
    );
  }

  Future<void> _enqueueStairUpload({
    required String localPath,
    required String building,
    required String stairName,
    required String floor,
    required int photoNumber,
  }) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final base = buildStairFilename(floor, building: building);
    final filename = photoNumber == 1
        ? base
        : buildStairMultiFilename(base, floorDisplay(floor), photoNumber - 1);
    final relativePath = photoNumber == 1
        ? '${buildStairFolderPath(stairName, building: building)}$filename'
        : '多/${buildStairFolderPath(stairName, building: building)}$filename';
    await UploadQueue.instance.enqueue(
      UploadTask(
        id: 'stair_${DateTime.now().microsecondsSinceEpoch}',
        uid: uid,
        caseId: widget.caseId,
        relativePath: relativePath,
        localFilePath: localPath,
      ),
    );
  }

  void _openPanel(String building, String stairName, String floor) {
    setState(() {
      _panelBuilding = building;
      _panelStairName = stairName;
      _panelFloor = floor;
      _focusedStairKey = '$building||$stairName';
    });
  }

  void _closePanel() {
    setState(() {
      _panelBuilding = null;
      _panelStairName = null;
      _panelFloor = null;
    });
  }

  void _markDone(String building, String stairName, String floor) {
    ref
        .read(stairsProvider(widget.caseId).notifier)
        .markFloorDone(stairName, floor, building: building);

    // Auto-open next undone floor
    final stairs = ref.read(stairsProvider(widget.caseId));
    final activeBuilding = ref.read(
      currentStairBuildingProvider(widget.caseId),
    );
    final candidates = activeBuilding.isEmpty
        ? stairs
        : stairs.where((s) => s.buildingValue == activeBuilding).toList();
    final next = _findNextUndone(candidates, building, stairName, floor);
    if (next != null) {
      setState(() {
        _panelBuilding = next.$1;
        _panelStairName = next.$2;
        _panelFloor = next.$3;
        _focusedStairKey = '${next.$1}||${next.$2}';
      });
    } else {
      _closePanel();
    }
  }

  Future<void> _deletePhotoAt({
    required String building,
    required String stairName,
    required String floor,
    required int index,
  }) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          '刪除照片',
          style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w900),
        ),
        content: const Text(
          '確定刪除這張照片？',
          style: TextStyle(color: AppColors.text2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消', style: TextStyle(color: AppColors.text2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              '刪除',
              style: TextStyle(
                color: AppColors.red,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final photos = ref
        .read(stairPhotosProvider(widget.caseId).notifier)
        .photosFor(stairName, floor, building: building);
    if (index < 0 || index >= photos.length) return;
    final localPath = photos[index].localPath;
    final isUploading = UploadQueue.instance.isUploadingByLocalPath(
      caseId: widget.caseId,
      localFilePath: localPath,
    );
    if (isUploading) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('照片上傳中，暫時無法刪除')));
      }
      return;
    }
    await UploadQueue.instance.removePendingByLocalPath(
      caseId: widget.caseId,
      localFilePath: localPath,
    );
    ref
        .read(stairPhotosProvider(widget.caseId).notifier)
        .removePhotoAt(
          stairName: stairName,
          floor: floor,
          building: building,
          index: index,
          baseFilename: buildStairFilename(floor, building: building),
        );
    final remain = ref
        .read(stairPhotosProvider(widget.caseId).notifier)
        .photosFor(stairName, floor, building: building);
    if (remain.isEmpty) {
      ref
          .read(stairsProvider(widget.caseId).notifier)
          .markFloorUndone(stairName, floor, building: building);
    }
    try {
      final f = File(localPath);
      if (f.existsSync()) await f.delete();
    } catch (_) {}
  }

  /// Returns (building, stairName, displayFloor) of the next undone floor,
  /// searching within the same stair first, then other stairs.
  (String, String, String)? _findNextUndone(
    List<Stair> stairs,
    String building,
    String stairName,
    String currentFloor,
  ) {
    // Search within same stair starting after current position
    final sameSt = stairs.firstWhere(
      (s) => s.name == stairName && s.buildingValue == building,
      orElse: () => stairs.first,
    );
    final floors = sameSt.allFloors;
    final currentIdx = floors.indexOf(currentFloor);
    for (int i = currentIdx + 1; i < floors.length; i++) {
      if (!sameSt.isFloorDone(floors[i])) {
        return (sameSt.buildingValue, stairName, floors[i]);
      }
    }
    // Scan from beginning of same stair
    for (int i = 0; i < currentIdx; i++) {
      if (!sameSt.isFloorDone(floors[i])) {
        return (sameSt.buildingValue, stairName, floors[i]);
      }
    }
    // Search other stairs
    for (final s in stairs) {
      if (s.name == stairName && s.buildingValue == building) continue;
      for (final f in s.allFloors) {
        if (!s.isFloorDone(f)) return (s.buildingValue, s.name, f);
      }
    }
    return null;
  }

  List<(String, String, String)> _orderedFloors(List<Stair> stairs) {
    final items = <(String, String, String)>[];
    for (final s in stairs) {
      for (final floor in s.allFloors) {
        items.add((s.buildingValue, s.name, floor));
      }
    }
    return items;
  }

  (String, String, String)? _findAdjacentFloor(
    List<Stair> stairs,
    String building,
    String stairName,
    String floor,
    int delta,
  ) {
    final ordered = _orderedFloors(stairs);
    if (ordered.isEmpty) return null;
    final currentIndex = ordered.indexWhere(
      (e) => e.$1 == building && e.$2 == stairName && e.$3 == floor,
    );
    if (currentIndex < 0) return null;
    final target = currentIndex + delta;
    if (target < 0 || target >= ordered.length) return null;
    return ordered[target];
  }

  void _ensureStairKeys(List<Stair> stairs) {
    final keys = stairs.map(_stairKey).toList();
    final existing = _stairSectionKeys.keys.toList(growable: false);
    final unchanged =
        existing.length == keys.length &&
        existing.every(keys.contains) &&
        keys.every(existing.contains);
    if (unchanged) return;
    _stairSectionKeys
      ..clear()
      ..addEntries(
        keys.map((key) => MapEntry(key, GlobalKey(debugLabel: key))),
      );
  }

  void _focusStair(Stair stair) {
    final key = _stairKey(stair);
    setState(() => _focusedStairKey = key);
    ref.read(selectedStairProvider(widget.caseId).notifier).state = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_stairsScrollController.hasClients) return;
      final stairs = ref.read(stairsProvider(widget.caseId));
      final activeBuilding = ref.read(
        currentStairBuildingProvider(widget.caseId),
      );
      final visibleStairs = activeBuilding.isEmpty
          ? stairs
          : stairs.where((s) => s.buildingValue == activeBuilding).toList();
      if (visibleStairs.isEmpty) return;
      if (key == _stairKey(visibleStairs.first)) {
        _stairsScrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 230),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      final targetContext = _stairSectionKeys[key]?.currentContext;
      if (targetContext == null) return;
      final targetRender = targetContext.findRenderObject();
      if (targetRender == null) return;
      final viewport = RenderAbstractViewport.of(targetRender);
      final rawOffset = viewport.getOffsetToReveal(targetRender, 0).offset;
      final destination = rawOffset.clamp(
        0.0,
        _stairsScrollController.position.maxScrollExtent,
      );
      _stairsScrollController.animateTo(
        destination,
        duration: const Duration(milliseconds: 230),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _applyInitialTargetIfNeeded(List<Stair> stairs) {
    if (_didApplyInitialTarget || stairs.isEmpty) return;
    _didApplyInitialTarget = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = ref.read(selectedStairProvider(widget.caseId));
      final stair = stairs.firstWhere(
        (s) => _stairKey(s) == target,
        orElse: () => stairs.first,
      );
      ref.read(selectedStairProvider(widget.caseId).notifier).state = null;
      _focusStair(stair);
      final initialFloor = stair.allFloors.firstWhere(
        (f) => !stair.isFloorDone(f),
        orElse: () => stair.allFloors.first,
      );
      _openPanel(stair.buildingValue, stair.name, initialFloor);
    });
  }

  @override
  Widget build(BuildContext context) {
    final stairs = ref.watch(stairsProvider(widget.caseId));
    final customBuildingTabs = ref.watch(
      stairBuildingTabsProvider(widget.caseId),
    );
    final activeBuilding = ref.watch(
      currentStairBuildingProvider(widget.caseId),
    );
    ref.watch(stairPhotosProvider(widget.caseId));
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
    final notifier = ref.read(stairsProvider(widget.caseId).notifier);
    final allBuildings = <String>{
      ...customBuildingTabs.map((e) => e.trim()).where((e) => e.isNotEmpty),
      ...stairs.map((s) => s.buildingValue).where((e) => e.isNotEmpty),
    }.toList();
    if (activeBuilding.isNotEmpty && !allBuildings.contains(activeBuilding)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(currentStairBuildingProvider(widget.caseId).notifier)
            .setBuilding('');
      });
    }
    final visibleStairs = activeBuilding.isEmpty
        ? stairs
        : stairs.where((s) => s.buildingValue == activeBuilding).toList();
    final groupedVisibleStairs = <String, List<Stair>>{};
    for (final stair in visibleStairs) {
      groupedVisibleStairs.putIfAbsent(stair.buildingValue, () => <Stair>[]);
      groupedVisibleStairs[stair.buildingValue]!.add(stair);
    }
    final hasPanel =
        _panelBuilding != null &&
        _panelStairName != null &&
        _panelFloor != null;
    if (hasPanel &&
        visibleStairs.every(
          (s) =>
              !(s.buildingValue == _panelBuilding && s.name == _panelStairName),
        )) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _closePanel();
      });
    }
    final previousFloor = hasPanel
        ? _findAdjacentFloor(
            visibleStairs,
            _panelBuilding!,
            _panelStairName!,
            _panelFloor!,
            -1,
          )
        : null;
    final nextFloor = hasPanel
        ? _findAdjacentFloor(
            visibleStairs,
            _panelBuilding!,
            _panelStairName!,
            _panelFloor!,
            1,
          )
        : null;
    _ensureStairKeys(visibleStairs);
    _applyInitialTargetIfNeeded(visibleStairs);
    final activeStairKey = hasPanel
        ? '${_panelBuilding!}||${_panelStairName!}'
        : _focusedStairKey;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/${widget.caseId}/stair-setup'),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '樓梯拍攝',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            if (hasPanel)
              Text(
                '$_panelStairName · $_panelFloor',
                style: const TextStyle(
                  fontSize: 10,
                  fontFamily: 'JetBrains Mono',
                  color: AppColors.accent,
                ),
              ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: () => context.go('/case/${widget.caseId}/stair-setup'),
              child: const Text(
                '設定',
                style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // ── Scrollable checklist ─────────────────────────────
          Column(
            children: [
              // Progress header
              Container(
                color: AppColors.surface,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Text(
                          '已完成',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${notifier.doneFloors} / ${notifier.totalFloors} 個樓層',
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'JetBrains Mono',
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    AppProgressBar(
                      progress: notifier.progress,
                      color: AppColors.accent,
                      height: 4,
                    ),
                  ],
                ),
              ),
              if (stairs.isNotEmpty)
                Container(
                  color: AppColors.surface.withValues(alpha: 0.7),
                  padding: const EdgeInsets.fromLTRB(10, 3, 10, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 32,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _BuildingNavChip(
                              label: '不分棟',
                              selected: activeBuilding.isEmpty,
                              onTap: () => ref
                                  .read(
                                    currentStairBuildingProvider(
                                      widget.caseId,
                                    ).notifier,
                                  )
                                  .setBuilding(''),
                            ),
                            const SizedBox(width: 6),
                            ...allBuildings.map(
                              (b) => Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: _BuildingNavChip(
                                  label: b,
                                  selected: activeBuilding == b,
                                  onTap: () => ref
                                      .read(
                                        currentStairBuildingProvider(
                                          widget.caseId,
                                        ).notifier,
                                      )
                                      .setBuilding(b),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      _StairQuickNavRow(
                        stairs: visibleStairs,
                        activeStairKey: activeStairKey,
                        onSelect: _focusStair,
                      ),
                    ],
                  ),
                ),
              // Stair groups
              Expanded(
                child: ListView(
                  controller: _stairsScrollController,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 180),
                  children: [
                    for (final entry in groupedVisibleStairs.entries) ...[
                      if (activeBuilding.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(2, 2, 2, 6),
                          child: Row(
                            children: [
                              Text(
                                entry.key.isEmpty ? '不分棟' : entry.key,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.text2,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${entry.value.length} 個樓梯',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontFamily: 'JetBrains Mono',
                                  color: AppColors.text3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      for (final stair in entry.value)
                        KeyedSubtree(
                          key: _stairSectionKeys[_stairKey(stair)],
                          child: _StairGroup(
                            stair: stair,
                            activeFloor:
                                _panelStairName == stair.name &&
                                    _panelBuilding == stair.buildingValue
                                ? _panelFloor
                                : null,
                            onFloorTap: (displayFloor) => _openPanel(
                              stair.buildingValue,
                              stair.name,
                              displayFloor,
                            ),
                            onAddFloor: () => _showAddFloorDialog(stair),
                          ),
                        ),
                      if (activeBuilding.isEmpty) const SizedBox(height: 1),
                    ],
                  ],
                ),
              ),
            ],
          ),

          // ── Floor panel (inline bottom) ──────────────────────
          if (hasPanel)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FloorPanel(
                key: ValueKey(
                  '${_panelBuilding ?? ''}/$_panelStairName/$_panelFloor',
                ),
                stairName: _panelStairName!,
                floor: _rawFromDisplay(_panelFloor!),
                photoPaths: ref
                    .read(stairPhotosProvider(widget.caseId).notifier)
                    .photosFor(
                      _panelStairName!,
                      _panelFloor!,
                      building: _panelBuilding ?? '',
                    )
                    .map((p) => p.localPath)
                    .toList(),
                onPrevious: previousFloor == null
                    ? null
                    : () => _openPanel(
                        previousFloor.$1,
                        previousFloor.$2,
                        previousFloor.$3,
                      ),
                onNext: nextFloor == null
                    ? null
                    : () =>
                          _openPanel(nextFloor.$1, nextFloor.$2, nextFloor.$3),
                previousLabel: previousFloor == null
                    ? null
                    : '${previousFloor.$2} ${previousFloor.$3}',
                nextLabel: nextFloor == null
                    ? null
                    : '${nextFloor.$2} ${nextFloor.$3}',
                onShoot: () => _shoot(
                  _panelBuilding ?? '',
                  _panelStairName!,
                  _panelFloor!,
                ),
                onGallery: () => _gallery(
                  _panelBuilding ?? '',
                  _panelStairName!,
                  _panelFloor!,
                ),
                onDone: () => _markDone(
                  _panelBuilding ?? '',
                  _panelStairName!,
                  _panelFloor!,
                ),
                onClose: _closePanel,
                onPhotoLongPress: (i) => _deletePhotoAt(
                  building: _panelBuilding ?? '',
                  stairName: _panelStairName!,
                  floor: _panelFloor!,
                  index: i,
                ),
                pendingPaths: pendingPaths,
                failedPaths: failedPaths,
                uploadingProgressByPath: uploadingProgress,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showAddFloorDialog(Stair stair) async {
    // Default suggestion: next basement floor
    final suggestion = stair.bottom < 0 ? 'B${-stair.bottom + 1}F' : 'B1F';
    final controller = TextEditingController(text: suggestion);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          '新增樓層 — 樓梯 ${stair.name}',
          style: const TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: AppColors.text),
          decoration: const InputDecoration(
            hintText: '樓層名稱，例如 B3F、屋頂、機房',
            hintStyle: TextStyle(color: AppColors.text3),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.border),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.accent),
            ),
          ),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消', style: TextStyle(color: AppColors.text3)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              '新增',
              style: TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && controller.text.trim().isNotEmpty) {
      ref
          .read(stairsProvider(widget.caseId).notifier)
          .addCustomFloor(
            stair.name,
            controller.text.trim(),
            building: stair.buildingValue,
          );
    }
  }

  /// '2F' → '2', 'B1F' → 'B1'
  String _rawFromDisplay(String display) {
    if (display.endsWith('F')) {
      return display.substring(0, display.length - 1);
    }
    return display;
  }
}

class _StairQuickNavRow extends StatelessWidget {
  final List<Stair> stairs;
  final String? activeStairKey;
  final ValueChanged<Stair> onSelect;

  const _StairQuickNavRow({
    required this.stairs,
    required this.activeStairKey,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 1),
        itemCount: stairs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 4),
        itemBuilder: (_, index) {
          final stair = stairs[index];
          final isActive =
              '${stair.buildingValue}||${stair.name}' == activeStairKey;
          return GestureDetector(
            onTap: () => onSelect(stair),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 52),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.accent.withValues(alpha: 0.14)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isActive ? AppColors.accent : AppColors.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        stair.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: isActive ? AppColors.accent : AppColors.text2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${stair.doneCount}/${stair.totalFloors}',
                      style: TextStyle(
                        fontSize: 8.8,
                        fontFamily: 'JetBrains Mono',
                        color: isActive ? AppColors.accent : AppColors.text3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BuildingNavChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _BuildingNavChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentAlpha(0.16) : AppColors.surface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: selected ? AppColors.accent : AppColors.text2,
          ),
        ),
      ),
    );
  }
}

// ── Stair group widget ──────────────────────────────────────────────

class _StairGroup extends StatelessWidget {
  final Stair stair;
  final String? activeFloor; // display format e.g. "2F"
  final void Function(String displayFloor) onFloorTap;
  final VoidCallback onAddFloor;

  const _StairGroup({
    required this.stair,
    required this.activeFloor,
    required this.onFloorTap,
    required this.onAddFloor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Group header
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Text(
                '樓梯 ${stair.name}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${stair.doneCount}/${stair.totalFloors}',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontFamily: 'JetBrains Mono',
                  color: AppColors.text3,
                ),
              ),
            ],
          ),
        ),

        // Floor grid (4 columns) + add-floor cell at end
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 6,
            crossAxisSpacing: 5,
            mainAxisSpacing: 5,
            childAspectRatio: 1.06,
          ),
          itemCount: stair.allFloors.length + 1,
          itemBuilder: (ctx, i) {
            // Last item → add-floor button
            if (i == stair.allFloors.length) {
              return _AddFloorCell(onTap: onAddFloor);
            }
            final displayFloor = stair.allFloors[i];
            final isDone = stair.isFloorDone(displayFloor);
            final isActive = activeFloor == displayFloor;

            return _FloorCell(
              floor: displayFloor,
              isDone: isDone,
              isActive: isActive,
              onTap: () => onFloorTap(displayFloor),
            );
          },
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

// ── Add-floor cell widget ─────────────────────────────────────────

class _AddFloorCell extends StatelessWidget {
  final VoidCallback onTap;
  const _AddFloorCell({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: AppColors.border, width: 1),
        ),
        child: const Center(
          child: Text(
            '+',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.text3,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Floor cell widget ─────────────────────────────────────────────

class _FloorCell extends StatelessWidget {
  final String floor; // display format e.g. '2F'
  final bool isDone;
  final bool isActive; // currently open in panel → pulsing border
  final VoidCallback onTap;

  const _FloorCell({
    required this.floor,
    required this.isDone,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget cell = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isDone
              ? AppColors.green.withValues(alpha: 0.07)
              : isActive
              ? AppColors.accent.withValues(alpha: 0.09)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDone
                ? AppColors.green.withValues(alpha: 0.45)
                : isActive
                ? AppColors.accent
                : AppColors.border,
            width: isActive ? 1.8 : 1,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Text(
                floor,
                style: TextStyle(
                  fontSize: 10.8,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'JetBrains Mono',
                  color: isDone
                      ? AppColors.green
                      : isActive
                      ? AppColors.accent
                      : AppColors.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    // Pulsing border animation when active
    if (isActive) {
      cell = cell
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .boxShadow(
            begin: const BoxShadow(
              color: Color(0x00F59E0B),
              blurRadius: 0,
              spreadRadius: 0,
            ),
            end: const BoxShadow(
              color: Color(0x44F59E0B),
              blurRadius: 8,
              spreadRadius: 1,
            ),
            duration: 700.ms,
            curve: Curves.easeInOut,
          );
    }

    return cell;
  }
}
