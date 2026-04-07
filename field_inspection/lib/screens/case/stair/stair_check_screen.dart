// Phase 1 — 樓梯 Check Screen (inline floor panel, CLAUDE.md §10.4)
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/upload_queue.dart';
import '../../../core/utils/file_naming.dart';
import '../../../models/stair_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/app_theme_provider.dart';
import '../../../providers/defect_provider.dart';
import '../../../providers/stair_provider.dart';
import '../../../providers/upload_provider.dart';
import '../../../widgets/app_handedness_toggle_button.dart';
import '../../../widgets/app_theme_toggle_button.dart';
import '../../../widgets/control_dock.dart';
import '../../../widgets/floor_panel.dart';
import '../../../widgets/inspection_table_cell.dart';
import '../../../widgets/line_filter_chip.dart';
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

  void _openDefectCapture(String building, String stairName, String floor) {
    ref
        .read(pendingDefectLocationProvider.notifier)
        .state = PendingDefectLocation(
      building: building,
      stair: stairName,
      floor: _rawFromDisplay(floor),
      source: 'stair',
    );
    context.go('/case/${widget.caseId}/defect/shoot');
  }

  void _leaveScreen({required bool returnToDefect}) {
    if (returnToDefect && Navigator.of(context).canPop()) {
      context.pop();
      return;
    }
    context.go('/case/${widget.caseId}/stair-setup');
  }

  Future<void> _openStructureSetup() async {
    await context.push('/case/${widget.caseId}/stair-setup');
  }

  Stair? _currentWorkingStair(List<Stair> stairs) {
    if (_panelBuilding != null && _panelStairName != null) {
      for (final stair in stairs) {
        if (stair.buildingValue == _panelBuilding &&
            stair.name == _panelStairName) {
          return stair;
        }
      }
    }
    if (_focusedStairKey != null) {
      for (final stair in stairs) {
        if (_stairKey(stair) == _focusedStairKey) {
          return stair;
        }
      }
    }
    if (stairs.isNotEmpty) return stairs.first;
    return null;
  }

  Future<String?> _promptNextStairName(Stair source, List<Stair> stairs) async {
    final names = stairs
        .where((item) => item.buildingValue == source.buildingValue)
        .map((item) => item.name)
        .toSet();
    var suffix = 2;
    var suggestion = '${source.name}_$suffix';
    while (names.contains(suggestion)) {
      suffix++;
      suggestion = '${source.name}_$suffix';
    }
    final tokens = context.appTheme;
    var value = suggestion;
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.panel,
        title: Text(
          '複製目前樓梯',
          style: TextStyle(color: tokens.text, fontWeight: FontWeight.w900),
        ),
        content: TextFormField(
          initialValue: suggestion,
          autofocus: true,
          style: TextStyle(color: tokens.text),
          decoration: InputDecoration(
            hintText: '輸入下一支樓梯名稱',
            hintStyle: TextStyle(color: tokens.textSubtle),
          ),
          onChanged: (next) => value = next,
          onFieldSubmitted: (_) => Navigator.pop(ctx, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, value.trim()),
            child: Text(
              '複製並切換',
              style: TextStyle(
                color: tokens.accent,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _duplicateCurrentStairAndContinue(List<Stair> stairs) async {
    final source = _currentWorkingStair(stairs);
    if (source == null) return;
    final name = await _promptNextStairName(source, stairs);
    if (!mounted || name == null) return;
    final normalized = name.trim();
    if (normalized.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓梯名稱不可為空')));
      return;
    }
    final duplicated = stairs.any(
      (item) =>
          item.buildingValue == source.buildingValue && item.name == normalized,
    );
    if (duplicated) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('該棟別已有同名樓梯')));
      return;
    }

    final copied = Stair(
      name: normalized,
      building: source.buildingValue,
      top: source.top,
      bottom: source.bottom,
      extraFloors: [...source.extraFloors],
    );
    ref.read(stairsProvider(widget.caseId).notifier).addStair(copied);
    ref
        .read(currentStairBuildingProvider(widget.caseId).notifier)
        .setBuilding(copied.buildingValue);
    ref.read(selectedStairProvider(widget.caseId).notifier).state =
        '${copied.buildingValue}||${copied.name}';
    final firstFloor = copied.allFloors.first;
    ref.read(pendingStairFloorProvider(widget.caseId).notifier).state =
        firstFloor;
    _focusStair(copied);
    _openPanel(copied.buildingValue, copied.name, firstFloor);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已複製 ${source.name}，切換到 ${copied.name}')),
    );
  }

  Future<void> _deletePhotoAt({
    required String building,
    required String stairName,
    required String floor,
    required int index,
  }) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) {
        final tokens = context.appTheme;
        return AlertDialog(
          backgroundColor: tokens.panel,
          title: Text(
            '刪除照片',
            style: TextStyle(color: tokens.text, fontWeight: FontWeight.w900),
          ),
          content: Text('確定刪除這張照片？', style: TextStyle(color: tokens.textMuted)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('取消', style: TextStyle(color: tokens.textMuted)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                '刪除',
                style: TextStyle(
                  color: tokens.danger,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        );
      },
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
      final targetFloor = ref.read(pendingStairFloorProvider(widget.caseId));
      final stair = stairs.firstWhere(
        (s) => _stairKey(s) == target,
        orElse: () => stairs.first,
      );
      ref.read(selectedStairProvider(widget.caseId).notifier).state = null;
      ref.read(pendingStairFloorProvider(widget.caseId).notifier).state = null;
      _focusStair(stair);
      final initialFloor =
          targetFloor != null && stair.allFloors.contains(targetFloor)
          ? targetFloor
          : stair.allFloors.firstWhere(
              (f) => !stair.isFloorDone(f),
              orElse: () => stair.allFloors.first,
            );
      _openPanel(stair.buildingValue, stair.name, initialFloor);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final returnToDefect =
        GoRouterState.of(context).uri.queryParameters['return'] == 'defect';
    final handedness = ref.watch(appHandednessProvider);
    final preferPrimaryOnLeft = handedness == AppHandedness.left;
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
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => _leaveScreen(returnToDefect: returnToDefect),
        ),
        titleSpacing: 8,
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
                style: TextStyle(
                  fontSize: 10,
                  fontFamily: 'JetBrains Mono',
                  color: tokens.accent,
                ),
              ),
          ],
        ),
        actions: [
          if (stairs.isNotEmpty)
            TextButton.icon(
              onPressed: () => _duplicateCurrentStairAndContinue(stairs),
              icon: const Icon(Icons.copy_outlined, size: 18),
              label: const Text(
                '下一支',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          if (returnToDefect)
            TextButton.icon(
              onPressed: () => _leaveScreen(returnToDefect: true),
              icon: const Icon(Icons.assignment_return_outlined, size: 18),
              label: const Text(
                '回缺失',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          const AppHandednessToggleButton(padding: EdgeInsets.only(right: 4)),
          const AppThemeToggleButton(),
        ],
      ),
      body: Stack(
        children: [
          // ── Scrollable checklist ─────────────────────────────
          Column(
            children: [
              TopFunctionDock(
                label: '功能',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (stairs.isNotEmpty)
                      TextButton(
                        onPressed: () =>
                            _duplicateCurrentStairAndContinue(stairs),
                        child: const Text('複製目前樓梯'),
                      ),
                    if (returnToDefect)
                      TextButton(
                        onPressed: () => _leaveScreen(returnToDefect: true),
                        child: const Text('返回缺失'),
                      ),
                    TextButton(
                      onPressed: _openStructureSetup,
                      child: const Text('樓梯結構'),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          activeBuilding.isEmpty ? '全部棟別' : activeBuilding,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: tokens.text,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${notifier.doneFloors} / ${notifier.totalFloors} 個樓層',
                          style: TextStyle(
                            fontSize: 12,
                            fontFamily: 'JetBrains Mono',
                            color: tokens.accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AppProgressBar(
                      progress: notifier.progress,
                      color: tokens.accent,
                      height: 6,
                    ),
                    if (stairs.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 38,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            ...allBuildings.map(
                              (b) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: LineFilterChip(
                                  label: b,
                                  value:
                                      '${stairs.where((s) => s.buildingValue == b).length}',
                                  selected: activeBuilding == b,
                                  onTap: () => ref
                                      .read(
                                        currentStairBuildingProvider(
                                          widget.caseId,
                                        ).notifier,
                                      )
                                      .setBuilding(
                                        activeBuilding == b ? '' : b,
                                      ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      _StairQuickNavRow(
                        stairs: visibleStairs,
                        activeStairKey: activeStairKey,
                        onSelect: _focusStair,
                      ),
                    ],
                  ],
                ),
              ),
              // Stair groups
              Expanded(
                child: visibleStairs.isEmpty
                    ? _EmptyStairStructureState(
                        buildingLabel: activeBuilding.isEmpty
                            ? '目前尚未建立樓梯結構'
                            : '$activeBuilding 尚未建立樓梯',
                        onOpenStructure: _openStructureSetup,
                      )
                    : ListView(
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
                                      entry.key.isEmpty ? '未指定棟別' : entry.key,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w900,
                                        color: tokens.textMuted,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${entry.value.length} 個樓梯',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontFamily: 'JetBrains Mono',
                                        color: tokens.textSubtle,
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
                            if (activeBuilding.isEmpty)
                              const SizedBox(height: 1),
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
                onRecordDefect: () => _openDefectCapture(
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
                preferPrimaryOnLeft: preferPrimaryOnLeft,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showAddFloorDialog(Stair stair) async {
    final tokens = context.appTheme;
    // Default suggestion: next basement floor
    final suggestion = stair.bottom < 0 ? 'B${-stair.bottom + 1}F' : 'B1F';
    final controller = TextEditingController(text: suggestion);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.panel,
        title: Text(
          '新增樓層 — 樓梯 ${stair.name}',
          style: TextStyle(
            color: tokens.text,
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: tokens.text),
          decoration: InputDecoration(
            hintText: '樓層名稱，例如 B3F、屋頂、機房',
            hintStyle: TextStyle(color: tokens.textSubtle),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: tokens.stroke),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: tokens.accent),
            ),
          ),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('取消', style: TextStyle(color: tokens.textSubtle)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              '新增',
              style: TextStyle(
                color: tokens.accent,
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

class _EmptyStairStructureState extends StatelessWidget {
  final String buildingLabel;
  final VoidCallback onOpenStructure;

  const _EmptyStairStructureState({
    required this.buildingLabel,
    required this.onOpenStructure,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.stairs_outlined, size: 36, color: tokens.textSubtle),
            const SizedBox(height: 12),
            Text(
              buildingLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.text,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '先新增一支樓梯，再直接開始拍攝或記缺失。',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.textMuted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onOpenStructure,
              icon: const Icon(Icons.add_home_work_outlined, size: 18),
              label: const Text('新增樓梯結構'),
            ),
          ],
        ),
      ),
    );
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
    final tokens = context.appTheme;
    return SizedBox(
      height: 34,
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isActive ? tokens.tableCellActive : tokens.panel,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isActive ? tokens.accent : tokens.stroke,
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
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isActive ? tokens.text : tokens.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${stair.doneCount}/${stair.totalFloors}',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontFamily: 'JetBrains Mono',
                        color: isActive ? tokens.accent : tokens.textSubtle,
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
    final tokens = context.appTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: tokens.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Group header
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Text(
                  stair.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: tokens.text,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${stair.doneCount}/${stair.totalFloors}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontFamily: 'JetBrains Mono',
                    color: tokens.accent,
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
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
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
        ],
      ),
    );
  }
}

// ── Add-floor cell widget ─────────────────────────────────────────

class _AddFloorCell extends StatelessWidget {
  final VoidCallback onTap;
  const _AddFloorCell({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: tokens.panelRaised,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: tokens.stroke, width: 1),
        ),
        child: Center(
          child: Icon(Icons.add, size: 18, color: tokens.textSubtle),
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
    Widget cell = InspectionTableCell(
      label: floor,
      photoCount: 0,
      state: isDone
          ? InspectionCellState.done
          : isActive
          ? InspectionCellState.active
          : InspectionCellState.idle,
      onTap: onTap,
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
