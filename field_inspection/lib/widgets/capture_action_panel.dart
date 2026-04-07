import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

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
  final bool preferPrimaryOnLeft;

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
    this.preferPrimaryOnLeft = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final primaryForeground =
        ThemeData.estimateBrightnessForColor(accentColor) == Brightness.dark
        ? Colors.white
        : Colors.black;
    final doneEnabled = canDone && onDone != null;
    final primaryButton = Expanded(
      flex: 2,
      child: ElevatedButton.icon(
        onPressed: onShoot,
        icon: const Icon(Icons.camera_alt, size: 16),
        label: Text(
          shootLabel,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: primaryForeground,
          disabledBackgroundColor: accentColor.withValues(alpha: 0.3),
          disabledForegroundColor: primaryForeground.withValues(alpha: 0.55),
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
    final galleryButton = Expanded(
      flex: 1,
      child: ElevatedButton.icon(
        onPressed: onGallery,
        icon: const Icon(Icons.photo_library_outlined, size: 16),
        label: Text(
          galleryLabel,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: tokens.actionSecondary,
          foregroundColor: accentColor,
          disabledBackgroundColor: tokens.actionSecondary.withValues(
            alpha: 0.55,
          ),
          disabledForegroundColor: tokens.textSubtle,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
    final cancelButton = Expanded(
      child: OutlinedButton(
        onPressed: onCancel,
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.textMuted,
          side: BorderSide(color: tokens.stroke),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          cancelLabel,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
    );
    final doneButton = Expanded(
      child: OutlinedButton.icon(
        onPressed: doneEnabled ? onDone : null,
        icon: const Icon(Icons.check_circle_outline, size: 16),
        label: Text(
          doneLabel,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.success,
          side: BorderSide(
            color: doneEnabled ? tokens.success : tokens.stroke,
            width: 1.5,
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (preferPrimaryOnLeft) primaryButton else galleryButton,
            const SizedBox(width: 8),
            if (preferPrimaryOnLeft) galleryButton else primaryButton,
          ],
        ),
        const SizedBox(height: 8),
        if (showCancel && onCancel != null)
          Row(
            children: [
              if (preferPrimaryOnLeft) doneButton else cancelButton,
              const SizedBox(width: 8),
              if (preferPrimaryOnLeft) cancelButton else doneButton,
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
                foregroundColor: tokens.success,
                side: BorderSide(
                  color: doneEnabled ? tokens.success : tokens.stroke,
                  width: 1.5,
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
