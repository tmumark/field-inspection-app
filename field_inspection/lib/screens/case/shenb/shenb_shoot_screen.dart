// Phase 1 — 申報拍攝 Screen (image_picker 模擬相機)
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/colors.dart';
import '../../../core/services/upload_queue.dart';
import '../../../core/utils/file_naming.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/shenb_provider.dart';
import '../../../providers/upload_provider.dart';
import '../../../widgets/capture_action_panel.dart';
import '../../../widgets/photo_preview.dart';

class ShenbShootScreen extends ConsumerStatefulWidget {
  final String caseId;
  final int slotIndex;

  const ShenbShootScreen({
    super.key,
    required this.caseId,
    required this.slotIndex,
  });

  @override
  ConsumerState<ShenbShootScreen> createState() => _ShenbShootScreenState();
}

class _ShenbShootScreenState extends ConsumerState<ShenbShootScreen> {
  final _picker = ImagePicker();
  final _albumScrollController = ScrollController();
  final Map<String, GlobalKey> _albumSectionKeys = {
    '申報': GlobalKey(debugLabel: 'shenb_main'),
    '多': GlobalKey(debugLabel: 'shenb_multi'),
  };
  String _activeAlbumSection = '申報';

  @override
  void dispose() {
    _albumScrollController.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    final xfile = await _picker.pickImage(source: source);
    if (xfile == null) return;
    final photos = ref
        .read(shenbPhotosProvider(widget.caseId).notifier)
        .photosFor(widget.slotIndex);
    final slots = ref.read(shenbSlotsProvider(widget.caseId));
    final slot = slots.firstWhere((s) => s.index == widget.slotIndex);
    final photoNumber = photos.length + 1;
    final baseFilename = buildShenbFilename(slot.index, slot.name);
    final filename = photoNumber == 1
        ? baseFilename
        : buildShenbMultiFilename(baseFilename, slot.name, photoNumber - 1);
    ref
        .read(shenbPhotosProvider(widget.caseId).notifier)
        .addPhoto(
          slotIndex: widget.slotIndex,
          localPath: xfile.path,
          filename: filename,
        );

    // Update slot photo count
    ref
        .read(shenbSlotsProvider(widget.caseId).notifier)
        .addPhoto(widget.slotIndex);
    await _enqueueShenbUpload(xfile.path, photoNumber, filename);
  }

  Future<void> _enqueueShenbUpload(
    String localPath,
    int photoNumber,
    String filename,
  ) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final relativePath = photoNumber == 1 ? '申報/$filename' : '多/申報/$filename';
    await UploadQueue.instance.enqueue(
      UploadTask(
        id: 'shenb_${DateTime.now().microsecondsSinceEpoch}',
        uid: uid,
        caseId: widget.caseId,
        relativePath: relativePath,
        localFilePath: localPath,
      ),
    );
  }

  void _markDone() {
    ref
        .read(shenbSlotsProvider(widget.caseId).notifier)
        .markDone(widget.slotIndex);

    // Jump to next incomplete slot
    final next = ref
        .read(shenbSlotsProvider(widget.caseId).notifier)
        .nextIncomplete;
    if (next != null && mounted) {
      context.go('/case/${widget.caseId}/shenb/${next.index}');
    } else if (mounted) {
      context.go('/case/${widget.caseId}/shenb');
    }
  }

  Future<void> _deletePhotoAt(int index, String slotName) async {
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
        .read(shenbPhotosProvider(widget.caseId).notifier)
        .photosFor(widget.slotIndex);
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
        .read(shenbPhotosProvider(widget.caseId).notifier)
        .removePhotoAt(
          slotIndex: widget.slotIndex,
          index: index,
          slotName: slotName,
        );
    final remain = ref
        .read(shenbPhotosProvider(widget.caseId).notifier)
        .photosFor(widget.slotIndex);
    ref
        .read(shenbSlotsProvider(widget.caseId).notifier)
        .setPhotoCount(widget.slotIndex, remain.length);
    try {
      final f = File(localPath);
      if (f.existsSync()) await f.delete();
    } catch (_) {}
  }

  void _focusAlbumSection(String section) {
    setState(() => _activeAlbumSection = section);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_albumScrollController.hasClients) return;
      if (section == '申報') {
        _albumScrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      final ctx = _albumSectionKeys[section]?.currentContext;
      if (ctx == null) return;
      final render = ctx.findRenderObject();
      if (render == null) return;
      final viewport = RenderAbstractViewport.of(render);
      final rawOffset = viewport.getOffsetToReveal(render, 0).offset;
      final target = rawOffset.clamp(
        0.0,
        _albumScrollController.position.maxScrollExtent,
      );
      _albumScrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final slots = ref.watch(shenbSlotsProvider(widget.caseId));
    final photos =
        ref.watch(shenbPhotosProvider(widget.caseId))[widget.slotIndex] ??
        const <ShenbPhotoRecord>[];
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
    final slot = slots.firstWhere(
      (s) => s.index == widget.slotIndex,
      orElse: () => slots.first,
    );

    final photoNumber = photos.length + 1;
    final baseFilename = buildShenbFilename(slot.index, slot.name);
    final filename = photoNumber == 1
        ? baseFilename
        : buildShenbMultiFilename(baseFilename, slot.name, photoNumber - 1);
    final isMulti = photoNumber > 1;
    final allPaths = photos.map((p) => p.localPath).toList();

    final mainPhotos = <_ShenbGroupedPhotoItem>[];
    final multiPhotos = <_ShenbGroupedPhotoItem>[];
    for (var i = 0; i < photos.length; i++) {
      final item = _ShenbGroupedPhotoItem(record: photos[i], originalIndex: i);
      if (i == 0) {
        mainPhotos.add(item);
      } else {
        multiPhotos.add(item);
      }
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/${widget.caseId}/shenb'),
        ),
        title: Text(
          '${slot.index}. ${slot.name}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: CaptureActionPanel(
          shootLabel: '拍攝',
          accentColor: AppColors.accent,
          onShoot: () => _pick(ImageSource.camera),
          onGallery: () => _pick(ImageSource.gallery),
          onDone: _markDone,
          canDone: photos.isNotEmpty,
          onCancel: () => context.go('/case/${widget.caseId}/shenb'),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surface2,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isMulti ? '多張模式（第 $photoNumber 張）' : '第 1 張（主照片）',
                    style: const TextStyle(
                      fontSize: 10,
                      fontFamily: 'JetBrains Mono',
                      color: AppColors.text3,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    slot.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    filename,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'JetBrains Mono',
                      color: AppColors.green,
                    ),
                  ),
                  if (isMulti) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.accentAlpha(0.07),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.accentAlpha(0.2)),
                      ),
                      child: Text(
                        '第 2 張起存入「多/申報」\n命名：${buildShenbMultiFilename(baseFilename, slot.name, 1)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.text2,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            _AlbumSectionSwitcher(
              labels: const ['申報', '多'],
              activeLabel: _activeAlbumSection,
              counts: {'申報': mainPhotos.length, '多': multiPhotos.length},
              accentColor: AppColors.accent,
              onSelect: _focusAlbumSection,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _GroupedFolderAlbumSectionShenb(
                scrollController: _albumScrollController,
                sectionKeys: _albumSectionKeys,
                mainPhotos: mainPhotos,
                multiPhotos: multiPhotos,
                pendingPaths: pendingPaths,
                failedPaths: failedPaths,
                uploadingProgressByPath: uploadingProgress,
                onPhotoTap: (item) => showPhotoPreview(
                  context,
                  paths: allPaths,
                  initialIndex: item.originalIndex,
                ),
                onPhotoLongPress: (item) =>
                    _deletePhotoAt(item.originalIndex, slot.name),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShenbGroupedPhotoItem {
  final ShenbPhotoRecord record;
  final int originalIndex;

  const _ShenbGroupedPhotoItem({
    required this.record,
    required this.originalIndex,
  });
}

class _AlbumSectionSwitcher extends StatelessWidget {
  final List<String> labels;
  final String activeLabel;
  final Map<String, int> counts;
  final Color accentColor;
  final ValueChanged<String> onSelect;

  const _AlbumSectionSwitcher({
    required this.labels,
    required this.activeLabel,
    required this.counts,
    required this.accentColor,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (_, i) {
          final label = labels[i];
          final isActive = label == activeLabel;
          return GestureDetector(
            onTap: () => onSelect(label),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isActive
                    ? accentColor.withValues(alpha: 0.14)
                    : AppColors.surface2,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isActive ? accentColor : AppColors.border,
                  width: isActive ? 1.4 : 1,
                ),
              ),
              child: Row(
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                      color: isActive ? accentColor : AppColors.text2,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${counts[label] ?? 0}',
                    style: TextStyle(
                      fontSize: 10,
                      color: isActive ? accentColor : AppColors.text3,
                      fontFamily: 'JetBrains Mono',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GroupedFolderAlbumSectionShenb extends StatelessWidget {
  final ScrollController scrollController;
  final Map<String, GlobalKey> sectionKeys;
  final List<_ShenbGroupedPhotoItem> mainPhotos;
  final List<_ShenbGroupedPhotoItem> multiPhotos;
  final Set<String> pendingPaths;
  final Set<String> failedPaths;
  final Map<String, double> uploadingProgressByPath;
  final ValueChanged<_ShenbGroupedPhotoItem> onPhotoTap;
  final ValueChanged<_ShenbGroupedPhotoItem> onPhotoLongPress;

  const _GroupedFolderAlbumSectionShenb({
    required this.scrollController,
    required this.sectionKeys,
    required this.mainPhotos,
    required this.multiPhotos,
    required this.pendingPaths,
    required this.failedPaths,
    required this.uploadingProgressByPath,
    required this.onPhotoTap,
    required this.onPhotoLongPress,
  });

  @override
  Widget build(BuildContext context) {
    if (mainPhotos.isEmpty && multiPhotos.isEmpty) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        padding: const EdgeInsets.all(14),
        child: const Text(
          '尚無照片，拍攝後會依「申報 / 多」分組在這裡顯示',
          style: TextStyle(fontSize: 12, color: AppColors.text3),
          textAlign: TextAlign.center,
        ),
      );
    }

    return SingleChildScrollView(
      controller: scrollController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ShenbAlbumGroup(
            key: sectionKeys['申報'],
            title: '申報',
            photos: mainPhotos,
            pendingPaths: pendingPaths,
            failedPaths: failedPaths,
            uploadingProgressByPath: uploadingProgressByPath,
            onPhotoTap: onPhotoTap,
            onPhotoLongPress: onPhotoLongPress,
          ),
          const SizedBox(height: 14),
          _ShenbAlbumGroup(
            key: sectionKeys['多'],
            title: '多',
            photos: multiPhotos,
            pendingPaths: pendingPaths,
            failedPaths: failedPaths,
            uploadingProgressByPath: uploadingProgressByPath,
            onPhotoTap: onPhotoTap,
            onPhotoLongPress: onPhotoLongPress,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _ShenbAlbumGroup extends StatelessWidget {
  final String title;
  final List<_ShenbGroupedPhotoItem> photos;
  final Set<String> pendingPaths;
  final Set<String> failedPaths;
  final Map<String, double> uploadingProgressByPath;
  final ValueChanged<_ShenbGroupedPhotoItem> onPhotoTap;
  final ValueChanged<_ShenbGroupedPhotoItem> onPhotoLongPress;

  const _ShenbAlbumGroup({
    super.key,
    required this.title,
    required this.photos,
    required this.pendingPaths,
    required this.failedPaths,
    required this.uploadingProgressByPath,
    required this.onPhotoTap,
    required this.onPhotoLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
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
        const SizedBox(height: 8),
        if (photos.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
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
            itemCount: photos.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.68,
            ),
            itemBuilder: (_, i) {
              final item = photos[i];
              final localPath = item.record.localPath;
              return _ShenbPhotoCard(
                photo: item,
                isPending: pendingPaths.contains(localPath),
                isFailed: failedPaths.contains(localPath),
                uploadProgress: uploadingProgressByPath[localPath],
                onTap: () => onPhotoTap(item),
                onLongPress: () => onPhotoLongPress(item),
              );
            },
          ),
      ],
    );
  }
}

class _ShenbPhotoCard extends StatelessWidget {
  final _ShenbGroupedPhotoItem photo;
  final bool isPending;
  final bool isFailed;
  final double? uploadProgress;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ShenbPhotoCard({
    required this.photo,
    required this.isPending,
    required this.isFailed,
    required this.uploadProgress,
    required this.onTap,
    required this.onLongPress,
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
    final localPath = photo.record.localPath;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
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
                    File(localPath).existsSync()
                        ? Image.file(File(localPath), fit: BoxFit.cover)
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
                          (photo.originalIndex + 1).toString().padLeft(2, '0'),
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
                photo.record.filename,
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
    );
  }
}
