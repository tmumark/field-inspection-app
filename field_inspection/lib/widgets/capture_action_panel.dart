import 'package:flutter/material.dart';
import '../core/constants/colors.dart';

class CaptureActionPanel extends StatelessWidget {
  final String shootLabel;
  final Color accentColor;
  final VoidCallback? onShoot;
  final VoidCallback? onGallery;
  final VoidCallback? onDone;
  final VoidCallback? onCancel;
  final bool canDone;
  final bool showCancel;
  final String doneLabel;
  final String galleryLabel;
  final String cancelLabel;

  const CaptureActionPanel({
    super.key,
    required this.shootLabel,
    required this.accentColor,
    this.onShoot,
    this.onGallery,
    this.onDone,
    this.onCancel,
    this.canDone = true,
    this.showCancel = true,
    this.doneLabel = '完成 ✓',
    this.galleryLabel = '從相簿',
    this.cancelLabel = '取消',
  });

  @override
  Widget build(BuildContext context) {
    final primaryForeground =
        ThemeData.estimateBrightnessForColor(accentColor) == Brightness.dark
        ? Colors.white
        : Colors.black;
    final doneEnabled = canDone && onDone != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: onShoot,
                icon: const Icon(Icons.camera_alt, size: 16),
                label: Text(
                  shootLabel,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: primaryForeground,
                  disabledBackgroundColor: accentColor.withValues(alpha: 0.3),
                  disabledForegroundColor: primaryForeground.withValues(
                    alpha: 0.55,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 1,
              child: ElevatedButton.icon(
                onPressed: onGallery,
                icon: const Icon(Icons.photo_library_outlined, size: 16),
                label: Text(
                  galleryLabel,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.surface2,
                  foregroundColor: accentColor,
                  disabledBackgroundColor: AppColors.surface2.withValues(
                    alpha: 0.55,
                  ),
                  disabledForegroundColor: AppColors.text3,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (showCancel && onCancel != null)
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.text2,
                    side: const BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    cancelLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: doneEnabled ? onDone : null,
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: Text(
                    doneLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.green,
                    side: BorderSide(
                      color: doneEnabled ? AppColors.green : AppColors.border,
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
          )
        else
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: doneEnabled ? onDone : null,
              icon: const Icon(Icons.check_circle_outline, size: 16),
              label: Text(
                doneLabel,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.green,
                side: BorderSide(
                  color: doneEnabled ? AppColors.green : AppColors.border,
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
    );
  }
}
