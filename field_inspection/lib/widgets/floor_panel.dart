// Phase 1 — Inline floor shoot panel (CLAUDE.md §10.4)
// Slides up from bottom; shows path preview + thumbnail strip + actions
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/constants/colors.dart';
import '../core/utils/file_naming.dart';

class FloorPanel extends StatelessWidget {
  final String stairName;
  final String floor; // raw floor string e.g. "1", "B1"
  final List<String> photoPaths;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final String? previousLabel;
  final String? nextLabel;
  final VoidCallback onShoot;
  final VoidCallback? onGallery;
  final VoidCallback onDone;
  final VoidCallback onClose;
  final void Function(int index)? onPhotoLongPress;
  final Set<String> pendingPaths;
  final Set<String> failedPaths;
  final Map<String, double> uploadingProgressByPath;

  const FloorPanel({
    super.key,
    required this.stairName,
    required this.floor,
    required this.photoPaths,
    this.onPrevious,
    this.onNext,
    this.previousLabel,
    this.nextLabel,
    required this.onShoot,
    this.onGallery,
    required this.onDone,
    required this.onClose,
    this.onPhotoLongPress,
    this.pendingPaths = const {},
    this.failedPaths = const {},
    this.uploadingProgressByPath = const {},
  });

  @override
  Widget build(BuildContext context) {
    final displayFloor = floorDisplay(floor);
    final photoCount = photoPaths.length;
    final canDone = photoCount > 0;
    // 第1張放 樓梯/{name}/{floor}.JPG；第2張起放 多/樓梯/{name}/{floor}.JPG
    final filePath = photoCount == 0
        ? '樓梯 / $stairName / $displayFloor.JPG'
        : '多 / 樓梯 / $stairName / $displayFloor.JPG';

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AppColors.accent, width: 1.5)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle bar
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Header row: title + count + close
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$stairName · $displayFloor',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    // 路徑預覽
                    Text(
                      '📁 $filePath',
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'JetBrains Mono',
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
              ),
              // Photo count badge
              if (photoCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    '$photoCount 張',
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'JetBrains Mono',
                      color: AppColors.accent,
                    ),
                  ),
                ),
              // Close button
              GestureDetector(
                onTap: onClose,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.surface2,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.close,
                    size: 16,
                    color: AppColors.text2,
                  ),
                ),
              ),
            ],
          ),
          if (onPrevious != null || onNext != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _NavButton(
                    icon: Icons.chevron_left,
                    label: previousLabel ?? '上一格',
                    onTap: onPrevious,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _NavButton(
                    icon: Icons.chevron_right,
                    label: nextLabel ?? '下一格',
                    iconTrailing: true,
                    onTap: onNext,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),

          // Thumbnail strip
          if (photoPaths.isNotEmpty)
            SizedBox(
              height: 56,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: photoPaths.length,
                padding: EdgeInsets.zero,
                itemBuilder: (ctx, i) => _Thumb(
                  path: photoPaths[i],
                  number: i + 1,
                  onLongPress: onPhotoLongPress != null
                      ? () => onPhotoLongPress!(i)
                      : null,
                  isPending: pendingPaths.contains(photoPaths[i]),
                  isFailed: failedPaths.contains(photoPaths[i]),
                  uploadProgress: uploadingProgressByPath[photoPaths[i]],
                ),
              ),
            ),
          if (photoPaths.isNotEmpty) const SizedBox(height: 12),

          if (!canDone)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                '至少拍 1 張才能完成',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.text3,
                  fontFamily: 'JetBrains Mono',
                ),
              ),
            ),

          // Action buttons — primary shoot first, then gallery/done
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onShoot,
              icon: const Icon(Icons.camera_alt, size: 16),
              label: const Text(
                '拍攝',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onGallery,
                  icon: const Icon(Icons.photo_library_outlined, size: 16),
                  label: const Text(
                    '從相簿',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.surface2,
                    foregroundColor: AppColors.accent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: canDone ? onDone : null,
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: const Text(
                    '完成 ✓',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.green,
                    side: BorderSide(
                      color: canDone ? AppColors.green : AppColors.border,
                      width: 1.5,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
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
    ).animate().slideY(
      begin: 1,
      end: 0,
      duration: 300.ms,
      curve: const Cubic(0.25, 0.8, 0.25, 1),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool iconTrailing;
  final VoidCallback? onTap;

  const _NavButton({
    required this.icon,
    required this.label,
    this.iconTrailing = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: onTap != null ? AppColors.text2 : AppColors.text3,
        side: BorderSide(
          color: onTap != null
              ? AppColors.border
              : AppColors.border.withValues(alpha: 0.5),
        ),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: iconTrailing
            ? [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
                const SizedBox(width: 3),
                Icon(icon, size: 15),
              ]
            : [
                Icon(icon, size: 15),
                const SizedBox(width: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String path;
  final int number;
  final VoidCallback? onLongPress;
  final bool isPending;
  final bool isFailed;
  final double? uploadProgress;
  const _Thumb({
    required this.path,
    required this.number,
    this.onLongPress,
    this.isPending = false,
    this.isFailed = false,
    this.uploadProgress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: onLongPress,
      child: Container(
        width: 50,
        height: 50,
        margin: const EdgeInsets.only(right: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
          color: AppColors.surface2,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Stack(
            fit: StackFit.expand,
            children: [
              File(path).existsSync()
                  ? Image.file(File(path), fit: BoxFit.cover)
                  : const Icon(Icons.image, color: AppColors.text3, size: 20),
              Positioned(
                bottom: 2,
                right: 3,
                child: Text(
                  '#$number',
                  style: const TextStyle(
                    fontSize: 8,
                    fontFamily: 'JetBrains Mono',
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 2, color: Colors.black)],
                  ),
                ),
              ),
              if (isFailed)
                const Positioned(
                  left: 2,
                  bottom: 2,
                  child: _StatusBadge(label: '失敗', color: AppColors.red),
                )
              else if (uploadProgress != null)
                Positioned(
                  left: 2,
                  bottom: 2,
                  child: _StatusBadge(
                    label:
                        '${(uploadProgress! * 100).clamp(0, 100).toStringAsFixed(0)}%',
                    color: AppColors.accent,
                  ),
                )
              else if (isPending)
                const Positioned(
                  left: 2,
                  bottom: 2,
                  child: _StatusBadge(label: '待傳', color: AppColors.text2),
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
