// Phase 1 — AR 拍攝 Screen
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/colors.dart';
import '../../../core/services/upload_queue.dart';
import '../../../core/utils/file_naming.dart';
import '../../../models/ar_slot.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/ar_provider.dart';
import '../../../providers/upload_provider.dart';
import '../../../widgets/capture_action_panel.dart';
import '../../../widgets/photo_preview.dart';

class ArShootScreen extends ConsumerStatefulWidget {
  final String caseId;
  final String slotId;

  const ArShootScreen({super.key, required this.caseId, required this.slotId});

  @override
  ConsumerState<ArShootScreen> createState() => _ArShootScreenState();
}

class _ArShootScreenState extends ConsumerState<ArShootScreen> {
  final _picker = ImagePicker();
  final _albumScrollController = ScrollController();
  final Map<String, GlobalKey> _albumSectionKeys = {
    'AR': GlobalKey(debugLabel: 'ar_main'),
    '多': GlobalKey(debugLabel: 'ar_multi'),
  };
  String _activeAlbumSection = 'AR';

  @override
  void dispose() {
    _albumScrollController.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    final xfile = await _picker.pickImage(source: source);
    if (xfile == null) return;
    final photos = ref
        .read(arPhotosProvider(widget.caseId).notifier)
        .photosFor(widget.slotId);
    final slots = ref.read(arSlotsProvider(widget.caseId));
    final slot = slots.firstWhere((s) => s.id == widget.slotId);
    final photoNumber = photos.length + 1;
    final base = buildArFilename(slot.id, slot.label);
    final filename = photoNumber == 1
        ? base
        : buildArMultiFilename(base, slot.label, photoNumber - 1);
    ref
        .read(arPhotosProvider(widget.caseId).notifier)
        .addPhoto(
          slotId: widget.slotId,
          localPath: xfile.path,
          filename: filename,
        );
    ref.read(arSlotsProvider(widget.caseId).notifier).addPhoto(widget.slotId);
    await _enqueueArUpload(xfile.path, photoNumber, filename);
  }

  Future<void> _enqueueArUpload(
    String localPath,
    int photoNumber,
    String filename,
  ) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final relativePath = photoNumber == 1 ? 'AR/$filename' : '多/AR/$filename';
    await UploadQueue.instance.enqueue(
      UploadTask(
        id: 'ar_${DateTime.now().microsecondsSinceEpoch}',
        uid: uid,
        caseId: widget.caseId,
        relativePath: relativePath,
        localFilePath: localPath,
      ),
    );
  }

  void _markDone() {
    final notifier = ref.read(arSlotsProvider(widget.caseId).notifier);
    notifier.markDone(widget.slotId);
    final next = notifier.nextIncomplete;
    if (next != null) {
      context.go('/case/${widget.caseId}/ar/${next.id}');
    } else {
      context.go('/case/${widget.caseId}/ar');
    }
  }

  Future<void> _deletePhotoAt(int index, ArSlot slot) async {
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
        .read(arPhotosProvider(widget.caseId).notifier)
        .photosFor(widget.slotId);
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
        .read(arPhotosProvider(widget.caseId).notifier)
        .removePhotoAt(
          slotId: widget.slotId,
          index: index,
          baseFilename: buildArFilename(slot.id, slot.label),
          slotLabel: slot.label,
        );
    final remain = ref
        .read(arPhotosProvider(widget.caseId).notifier)
        .photosFor(widget.slotId);
    ref
        .read(arSlotsProvider(widget.caseId).notifier)
        .setPhotoCount(widget.slotId, remain.length);
    try {
      final f = File(localPath);
      if (f.existsSync()) await f.delete();
    } catch (_) {}
  }

  void _focusAlbumSection(String section) {
    setState(() => _activeAlbumSection = section);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_albumScrollController.hasClients) return;
      if (section == 'AR') {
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
    final slots = ref.watch(arSlotsProvider(widget.caseId));
    final photos =
        ref.watch(arPhotosProvider(widget.caseId))[widget.slotId] ??
        const <ArPhotoRecord>[];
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
    final slot = slots.firstWhere((s) => s.id == widget.slotId);
    final allPaths = photos.map((p) => p.localPath).toList();

    final mainPhotos = <_ArGroupedPhotoItem>[];
    final multiPhotos = <_ArGroupedPhotoItem>[];
    for (var i = 0; i < photos.length; i++) {
      final item = _ArGroupedPhotoItem(record: photos[i], originalIndex: i);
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
          onPressed: () => context.go('/case/${widget.caseId}/ar'),
        ),
        title: Text(
          '${slot.id} ${slot.label}',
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
          onCancel: () => context.go('/case/${widget.caseId}/ar'),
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
                  const Text(
                    'AR 進出口',
                    style: TextStyle(
                      fontSize: 10,
                      fontFamily: 'JetBrains Mono',
                      color: AppColors.text3,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    slot.label,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    slot.filename,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'JetBrains Mono',
                      color: AppColors.purple,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _ArAlbumSectionSwitcher(
              labels: const ['AR', '多'],
              activeLabel: _activeAlbumSection,
              counts: {'AR': mainPhotos.length, '多': multiPhotos.length},
              accentColor: AppColors.purple,
              onSelect: _focusAlbumSection,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _GroupedFolderAlbumSectionAr(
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
                    _deletePhotoAt(item.originalIndex, slot),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArGroupedPhotoItem {
  final ArPhotoRecord record;
  final int originalIndex;

  const _ArGroupedPhotoItem({
    required this.record,
    required this.originalIndex,
  });
}

class _ArAlbumSectionSwitcher extends StatelessWidget {
  final List<String> labels;
  final String activeLabel;
  final Map<String, int> counts;
  final Color accentColor;
  final ValueChanged<String> onSelect;

  const _ArAlbumSectionSwitcher({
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

class _GroupedFolderAlbumSectionAr extends StatelessWidget {
  final ScrollController scrollController;
  final Map<String, GlobalKey> sectionKeys;
  final List<_ArGroupedPhotoItem> mainPhotos;
  final List<_ArGroupedPhotoItem> multiPhotos;
  final Set<String> pendingPaths;
  final Set<String> failedPaths;
  final Map<String, double> uploadingProgressByPath;
  final ValueChanged<_ArGroupedPhotoItem> onPhotoTap;
  final ValueChanged<_ArGroupedPhotoItem> onPhotoLongPress;

  const _GroupedFolderAlbumSectionAr({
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
          '尚無照片，拍攝後會依「AR / 多」分組在這裡顯示',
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
          _ArAlbumGroup(
            key: sectionKeys['AR'],
            title: 'AR',
            photos: mainPhotos,
            pendingPaths: pendingPaths,
            failedPaths: failedPaths,
            uploadingProgressByPath: uploadingProgressByPath,
            onPhotoTap: onPhotoTap,
            onPhotoLongPress: onPhotoLongPress,
          ),
          const SizedBox(height: 14),
          _ArAlbumGroup(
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

class _ArAlbumGroup extends StatelessWidget {
  final String title;
  final List<_ArGroupedPhotoItem> photos;
  final Set<String> pendingPaths;
  final Set<String> failedPaths;
  final Map<String, double> uploadingProgressByPath;
  final ValueChanged<_ArGroupedPhotoItem> onPhotoTap;
  final ValueChanged<_ArGroupedPhotoItem> onPhotoLongPress;

  const _ArAlbumGroup({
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
              return _ArPhotoCard(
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

class _ArPhotoCard extends StatelessWidget {
  final _ArGroupedPhotoItem photo;
  final bool isPending;
  final bool isFailed;
  final double? uploadProgress;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ArPhotoCard({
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
        ? AppColors.purple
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
