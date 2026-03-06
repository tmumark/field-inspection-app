// Phase 1 — Photo thumbnail strip widget
import 'dart:io';
import 'package:flutter/material.dart';
import '../core/constants/colors.dart';

class PhotoStrip extends StatelessWidget {
  final List<String> photoPaths; // 本機路徑清單
  final VoidCallback? onAddTap;
  final void Function(int index)? onPhotoTap;
  final void Function(int index)? onPhotoLongPress;
  final Set<String> pendingPaths;
  final Set<String> failedPaths;
  final Map<String, double> uploadingProgressByPath;

  const PhotoStrip({
    super.key,
    required this.photoPaths,
    this.onAddTap,
    this.onPhotoTap,
    this.onPhotoLongPress,
    this.pendingPaths = const {},
    this.failedPaths = const {},
    this.uploadingProgressByPath = const {},
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        children: [
          ...photoPaths.asMap().entries.map((e) => _PhotoThumb(
                path: e.value,
                index: e.key + 1,
                onTap: onPhotoTap != null ? () => onPhotoTap!(e.key) : null,
                onLongPress: onPhotoLongPress != null
                    ? () => onPhotoLongPress!(e.key)
                    : null,
                isPending: pendingPaths.contains(e.value),
                isFailed: failedPaths.contains(e.value),
                uploadProgress: uploadingProgressByPath[e.value],
              )),
          if (onAddTap != null) _AddThumb(onTap: onAddTap!),
        ],
      ),
    );
  }
}

class _PhotoThumb extends StatelessWidget {
  final String path;
  final int index;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isPending;
  final bool isFailed;
  final double? uploadProgress;

  const _PhotoThumb({
    required this.path,
    required this.index,
    this.onTap,
    this.onLongPress,
    this.isPending = false,
    this.isFailed = false,
    this.uploadProgress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        width: 52,
        height: 52,
        margin: const EdgeInsets.only(right: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Stack(
            fit: StackFit.expand,
            children: [
              File(path).existsSync()
                  ? Image.file(File(path), fit: BoxFit.cover)
                  : Container(
                      color: AppColors.surface2,
                      child: const Icon(Icons.image, color: AppColors.text3, size: 20),
                    ),
              Positioned(
                top: 2,
                right: 4,
                child: Text(
                  '$index',
                  style: const TextStyle(
                    fontSize: 8,
                    fontFamily: 'JetBrains Mono',
                    color: AppColors.text3,
                  ),
                ),
              ),
              if (isFailed)
                const Positioned(
                  left: 2,
                  bottom: 2,
                  child: _StatusBadge(
                    label: '失敗',
                    color: AppColors.red,
                  ),
                )
              else if (uploadProgress != null)
                Positioned(
                  left: 2,
                  bottom: 2,
                  child: _StatusBadge(
                    label: '${(uploadProgress! * 100).clamp(0, 100).toStringAsFixed(0)}%',
                    color: AppColors.accent,
                  ),
                )
              else if (isPending)
                const Positioned(
                  left: 2,
                  bottom: 2,
                  child: _StatusBadge(
                    label: '待傳',
                    color: AppColors.text2,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.9), width: 0.8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 8,
          fontFamily: 'JetBrains Mono',
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AddThumb extends StatelessWidget {
  final VoidCallback onTap;
  const _AddThumb({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        margin: const EdgeInsets.only(right: 7),
        decoration: BoxDecoration(
          color: AppColors.accentAlpha(0.07),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppColors.accentAlpha(0.35),
            width: 1.5,
            strokeAlign: BorderSide.strokeAlignInside,
          ),
          // Dashed border simulation via decoration
        ),
        child: const Icon(Icons.add, color: AppColors.accent, size: 18),
      ),
    );
  }
}
