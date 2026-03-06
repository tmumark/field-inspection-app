// Full-screen photo preview — swipe between photos, pinch to zoom
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Opens a full-screen photo viewer dialog.
/// [paths]   — ordered list of local file paths
/// [initialIndex] — which photo to open first (default 0)
/// [labels]  — optional: one label per photo shown at the bottom
void showPhotoPreview(
  BuildContext context, {
  required List<String> paths,
  int initialIndex = 0,
  List<String>? labels,
}) {
  if (paths.isEmpty) return;
  showDialog<void>(
    context: context,
    useSafeArea: false,
    barrierColor: Colors.transparent,
    builder: (_) => _PhotoPreviewDialog(
      paths: paths,
      initialIndex: initialIndex.clamp(0, paths.length - 1),
      labels: labels,
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────

class _PhotoPreviewDialog extends StatefulWidget {
  final List<String> paths;
  final int initialIndex;
  final List<String>? labels;

  const _PhotoPreviewDialog({
    required this.paths,
    required this.initialIndex,
    this.labels,
  });

  @override
  State<_PhotoPreviewDialog> createState() => _PhotoPreviewDialogState();
}

class _PhotoPreviewDialogState extends State<_PhotoPreviewDialog>
    with SingleTickerProviderStateMixin {
  late PageController _pageCtrl;
  late AnimationController _fadeCtrl;
  late int _current;

  @override
  void initState() {
    super.initState();
    _current = widget.initialIndex;
    _pageCtrl = PageController(initialPage: widget.initialIndex);
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..forward();

    // 全螢幕體驗：隱藏狀態列
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _fadeCtrl.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _close() {
    _fadeCtrl.reverse().then((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  String? get _currentLabel {
    final l = widget.labels;
    if (l == null || _current >= l.length) return null;
    return l[_current];
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.paths.length;

    return FadeTransition(
      opacity: _fadeCtrl,
      child: Material(
        color: Colors.black,
        child: Stack(
          children: [
            // ── 照片翻頁 ───────────────────────────────────────────
            PageView.builder(
              controller: _pageCtrl,
              itemCount: total,
              onPageChanged: (i) => setState(() => _current = i),
              itemBuilder: (ctx, i) {
                final path = widget.paths[i];
                final file = File(path);
                return InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 6.0,
                  child: Center(
                    child: file.existsSync()
                        ? Image.file(
                            file,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                            gaplessPlayback: true,
                          )
                        : const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.image_not_supported,
                                  color: Colors.white30, size: 56),
                              SizedBox(height: 8),
                              Text('找不到照片',
                                  style: TextStyle(
                                      color: Colors.white38, fontSize: 13)),
                            ],
                          ),
                  ),
                );
              },
            ),

            // ── 頂部：頁碼 + 關閉按鈕 ────────────────────────────
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 0,
              right: 0,
              child: Row(
                children: [
                  // 左側：占位
                  const SizedBox(width: 56),
                  // 中間：頁碼
                  Expanded(
                    child: Center(
                      child: total > 1
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${_current + 1} / $total',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontFamily: 'JetBrains Mono',
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                  // 右側：關閉按鈕
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: GestureDetector(
                      onTap: _close,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close,
                            color: Colors.white, size: 18),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── 底部：檔名標籤 ────────────────────────────────────
            if (_currentLabel != null)
              Positioned(
                bottom: MediaQuery.of(context).padding.bottom + 24,
                left: 20,
                right: 20,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _currentLabel!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontFamily: 'JetBrains Mono',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),

            // ── 左右翻頁箭頭 ─────────────────────────────────────
            if (total > 1) ...[
              if (_current > 0)
                Positioned(
                  left: 6,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: GestureDetector(
                      onTap: () => _pageCtrl.previousPage(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeInOut,
                      ),
                      child: _ArrowBtn(icon: Icons.chevron_left),
                    ),
                  ),
                ),
              if (_current < total - 1)
                Positioned(
                  right: 6,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: GestureDetector(
                      onTap: () => _pageCtrl.nextPage(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeInOut,
                      ),
                      child: _ArrowBtn(icon: Icons.chevron_right),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ArrowBtn extends StatelessWidget {
  final IconData icon;
  const _ArrowBtn({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        color: Colors.black45,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: Colors.white, size: 22),
    );
  }
}
