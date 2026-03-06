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
  String? _focusedStairName;

  // Currently open panel
  String? _panelStair;
  String? _panelFloor; // display format e.g. "2F"

  @override
  void dispose() {
    _stairsScrollController.dispose();
    super.dispose();
  }

  Future<void> _shoot(String stairName, String floor) async {
    await _pick(stairName, floor, ImageSource.camera);
  }

  Future<void> _gallery(String stairName, String floor) async {
    await _pick(stairName, floor, ImageSource.gallery);
  }

  Future<void> _pick(String stairName, String floor, ImageSource source) async {
    final xfile = await _picker.pickImage(source: source);
    if (xfile == null) return;
    final photos = ref
        .read(stairPhotosProvider(widget.caseId).notifier)
        .photosFor(stairName, floor);
    final photoNumber = photos.length + 1;
    final base = buildStairFilename(floor);
    final filename = photoNumber == 1
        ? base
        : base.replaceFirst('.JPG', '_$photoNumber.JPG');
    ref
        .read(stairPhotosProvider(widget.caseId).notifier)
        .addPhoto(
          stairName: stairName,
          floor: floor,
          localPath: xfile.path,
          filename: filename,
        );
    await _enqueueStairUpload(
      localPath: xfile.path,
      stairName: stairName,
      floor: floor,
      photoNumber: photoNumber,
    );
  }

  Future<void> _enqueueStairUpload({
    required String localPath,
    required String stairName,
    required String floor,
    required int photoNumber,
  }) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final base = buildStairFilename(floor);
    final filename = photoNumber == 1
        ? base
        : base.replaceFirst('.JPG', '_$photoNumber.JPG');
    final relativePath = photoNumber == 1
        ? '${buildStairFolderPath(stairName)}$filename'
        : '多/${buildStairFolderPath(stairName)}$filename';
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

  void _openPanel(String stairName, String floor) {
    setState(() {
      _panelStair = stairName;
      _panelFloor = floor;
      _focusedStairName = stairName;
    });
  }

  void _closePanel() {
    setState(() {
      _panelStair = null;
      _panelFloor = null;
    });
  }

  void _markDone(String stairName, String floor) {
    ref
        .read(stairsProvider(widget.caseId).notifier)
        .markFloorDone(stairName, floor);

    // Auto-open next undone floor
    final stairs = ref.read(stairsProvider(widget.caseId));
    final next = _findNextUndone(stairs, stairName, floor);
    if (next != null) {
      setState(() {
        _panelStair = next.$1;
        _panelFloor = next.$2;
        _focusedStairName = next.$1;
      });
    } else {
      _closePanel();
    }
  }

  Future<void> _deletePhotoAt({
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
        .photosFor(stairName, floor);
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
          index: index,
          baseFilename: buildStairFilename(floor),
        );
    final remain = ref
        .read(stairPhotosProvider(widget.caseId).notifier)
        .photosFor(stairName, floor);
    if (remain.isEmpty) {
      ref
          .read(stairsProvider(widget.caseId).notifier)
          .markFloorUndone(stairName, floor);
    }
    try {
      final f = File(localPath);
      if (f.existsSync()) await f.delete();
    } catch (_) {}
  }

  /// Returns (stairName, displayFloor) of the next undone floor,
  /// searching within the same stair first, then other stairs.
  (String, String)? _findNextUndone(
    List<Stair> stairs,
    String stairName,
    String currentFloor,
  ) {
    // Search within same stair starting after current position
    final sameSt = stairs.firstWhere(
      (s) => s.name == stairName,
      orElse: () => stairs.first,
    );
    final floors = sameSt.allFloors;
    final currentIdx = floors.indexOf(currentFloor);
    for (int i = currentIdx + 1; i < floors.length; i++) {
      if (!sameSt.isFloorDone(floors[i])) return (stairName, floors[i]);
    }
    // Scan from beginning of same stair
    for (int i = 0; i < currentIdx; i++) {
      if (!sameSt.isFloorDone(floors[i])) return (stairName, floors[i]);
    }
    // Search other stairs
    for (final s in stairs) {
      if (s.name == stairName) continue;
      for (final f in s.allFloors) {
        if (!s.isFloorDone(f)) return (s.name, f);
      }
    }
    return null;
  }

  List<(String, String)> _orderedFloors(List<Stair> stairs) {
    final items = <(String, String)>[];
    for (final s in stairs) {
      for (final floor in s.allFloors) {
        items.add((s.name, floor));
      }
    }
    return items;
  }

  (String, String)? _findAdjacentFloor(
    List<Stair> stairs,
    String stairName,
    String floor,
    int delta,
  ) {
    final ordered = _orderedFloors(stairs);
    if (ordered.isEmpty) return null;
    final currentIndex = ordered.indexWhere(
      (e) => e.$1 == stairName && e.$2 == floor,
    );
    if (currentIndex < 0) return null;
    final target = currentIndex + delta;
    if (target < 0 || target >= ordered.length) return null;
    return ordered[target];
  }

  void _ensureStairKeys(List<Stair> stairs) {
    final names = stairs.map((s) => s.name).toList();
    final existing = _stairSectionKeys.keys.toList();
    final unchanged =
        existing.length == names.length &&
        existing.every(names.contains) &&
        names.every(existing.contains);
    if (unchanged) return;
    _stairSectionKeys
      ..clear()
      ..addEntries(
        names.map((name) => MapEntry(name, GlobalKey(debugLabel: name))),
      );
  }

  void _focusStairByName(String stairName) {
    setState(() => _focusedStairName = stairName);
    ref.read(selectedStairProvider(widget.caseId).notifier).state = stairName;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_stairsScrollController.hasClients) return;
      final stairs = ref.read(stairsProvider(widget.caseId));
      if (stairs.isEmpty) return;
      if (stairName == stairs.first.name) {
        _stairsScrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 230),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      final targetContext = _stairSectionKeys[stairName]?.currentContext;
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
        (s) => s.name == target,
        orElse: () => stairs.first,
      );
      ref.read(selectedStairProvider(widget.caseId).notifier).state = null;
      _focusStairByName(stair.name);
      final initialFloor = stair.allFloors.firstWhere(
        (f) => !stair.isFloorDone(f),
        orElse: () => stair.allFloors.first,
      );
      _openPanel(stair.name, initialFloor);
    });
  }

  @override
  Widget build(BuildContext context) {
    final stairs = ref.watch(stairsProvider(widget.caseId));
    final stairPhotos = ref.watch(stairPhotosProvider(widget.caseId));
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
    final hasPanel = _panelStair != null && _panelFloor != null;
    final previousFloor = hasPanel
        ? _findAdjacentFloor(stairs, _panelStair!, _panelFloor!, -1)
        : null;
    final nextFloor = hasPanel
        ? _findAdjacentFloor(stairs, _panelStair!, _panelFloor!, 1)
        : null;
    _ensureStairKeys(stairs);
    _applyInitialTargetIfNeeded(stairs);
    final activeStairName = _panelStair ?? _focusedStairName;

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
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            Text(
              hasPanel ? '● 拍攝中：$_panelStair · $_panelFloor' : '點格子開始拍攝',
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'JetBrains Mono',
                color: hasPanel ? AppColors.accent : AppColors.text3,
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
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Text(
                          '已完成',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${notifier.doneFloors} / ${notifier.totalFloors} 個樓層',
                          style: const TextStyle(
                            fontSize: 13,
                            fontFamily: 'JetBrains Mono',
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AppProgressBar(
                      progress: notifier.progress,
                      color: AppColors.accent,
                      height: 5,
                    ),
                  ],
                ),
              ),
              if (stairs.isNotEmpty)
                Container(
                  color: AppColors.surface.withValues(alpha: 0.7),
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: _StairQuickNavRow(
                    stairs: stairs,
                    activeStair: activeStairName,
                    onSelect: _focusStairByName,
                  ),
                ),
              // Stair groups
              Expanded(
                child: ListView.builder(
                  controller: _stairsScrollController,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 180),
                  itemCount: stairs.length,
                  itemBuilder: (ctx, i) => KeyedSubtree(
                    key: _stairSectionKeys[stairs[i].name],
                    child: _StairGroup(
                      stair: stairs[i],
                      activeFloor: _panelStair == stairs[i].name
                          ? _panelFloor
                          : null,
                      onFloorTap: (displayFloor) =>
                          _openPanel(stairs[i].name, displayFloor),
                      onAddFloor: () => _showAddFloorDialog(stairs[i]),
                    ),
                  ),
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
                key: ValueKey('$_panelStair/$_panelFloor'),
                stairName: _panelStair!,
                floor: _rawFromDisplay(_panelFloor!),
                photoPaths:
                    (stairPhotos['$_panelStair/$_panelFloor'] ??
                            const <StairPhotoRecord>[])
                        .map((p) => p.localPath)
                        .toList(),
                onPrevious: previousFloor == null
                    ? null
                    : () => _openPanel(previousFloor.$1, previousFloor.$2),
                onNext: nextFloor == null
                    ? null
                    : () => _openPanel(nextFloor.$1, nextFloor.$2),
                previousLabel: previousFloor == null
                    ? null
                    : '${previousFloor.$1} ${previousFloor.$2}',
                nextLabel: nextFloor == null
                    ? null
                    : '${nextFloor.$1} ${nextFloor.$2}',
                onShoot: () => _shoot(_panelStair!, _panelFloor!),
                onGallery: () => _gallery(_panelStair!, _panelFloor!),
                onDone: () => _markDone(_panelStair!, _panelFloor!),
                onClose: _closePanel,
                onPhotoLongPress: (i) => _deletePhotoAt(
                  stairName: _panelStair!,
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
          .addCustomFloor(stair.name, controller.text.trim());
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
  final String? activeStair;
  final ValueChanged<String> onSelect;

  const _StairQuickNavRow({
    required this.stairs,
    required this.activeStair,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: stairs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, index) {
          final stair = stairs[index];
          final isActive = stair.name == activeStair;
          return GestureDetector(
            onTap: () => onSelect(stair.name),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 64),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: isActive ? AppColors.accent : AppColors.text2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${stair.doneCount}/${stair.totalFloors}',
                      style: TextStyle(
                        fontSize: 9.5,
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
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.3),
                  ),
                ),
                child: Center(
                  child: Text(
                    stair.name.length > 2 ? stair.name[0] : stair.name,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'JetBrains Mono',
                      color: AppColors.accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '樓梯 ${stair.name}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${stair.doneCount}/${stair.totalFloors}',
                style: const TextStyle(
                  fontSize: 11,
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
            crossAxisCount: 4,
            crossAxisSpacing: 7,
            mainAxisSpacing: 7,
            childAspectRatio: 1.05,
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
        const SizedBox(height: 18),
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
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border, width: 1),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, size: 20, color: AppColors.text3),
            SizedBox(height: 2),
            Text('新增', style: TextStyle(fontSize: 10, color: AppColors.text3)),
          ],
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
          borderRadius: BorderRadius.circular(12),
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
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    isDone ? '✅' : '🏗️',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    floor,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'JetBrains Mono',
                      color: isDone
                          ? AppColors.green
                          : isActive
                          ? AppColors.accent
                          : AppColors.text,
                    ),
                  ),
                  Text(
                    isDone ? '完成' : '未拍',
                    style: TextStyle(
                      fontSize: 9,
                      color: isDone ? AppColors.green : AppColors.text3,
                    ),
                  ),
                ],
              ),
            ),
            // Done checkmark badge
            if (isDone)
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: const BoxDecoration(
                    color: AppColors.green,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, size: 9, color: Colors.black),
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
