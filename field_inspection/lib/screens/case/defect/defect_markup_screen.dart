import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/colors.dart';

class DefectMarkupScreen extends StatefulWidget {
  final String imagePath;

  const DefectMarkupScreen({super.key, required this.imagePath});

  @override
  State<DefectMarkupScreen> createState() => _DefectMarkupScreenState();
}

class _DefectMarkupScreenState extends State<DefectMarkupScreen> {
  ui.Image? _sourceImage;
  double _aspectRatio = 4 / 3;
  Size _canvasSize = Size.zero;
  bool _saving = false;

  final List<_MarkupLayer> _layers = [];
  _MarkupTool _tool = _MarkupTool.brush;
  Color _brushColor = AppColors.red;
  double _brushWidth = 5;

  int? _selectedLayerIndex;
  int? _activeDrawingIndex;
  bool _movingSelected = false;
  Offset? _lastMovePoint;
  final TextEditingController _textController = TextEditingController();
  final FocusNode _textFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _loadImageInfo();
  }

  @override
  void dispose() {
    _sourceImage?.dispose();
    _textController.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  _MarkupLayer? get _selectedLayer {
    final idx = _selectedLayerIndex;
    if (idx == null || idx < 0 || idx >= _layers.length) return null;
    return _layers[idx];
  }

  Future<void> _loadImageInfo() async {
    try {
      final bytes = await File(widget.imagePath).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _sourceImage = frame.image;
        _aspectRatio = frame.image.width / frame.image.height;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sourceImage = null;
        _aspectRatio = 4 / 3;
      });
    }
  }

  Offset _normalizePoint(Offset point) {
    if (_canvasSize.isEmpty) return Offset.zero;
    final x = (point.dx / _canvasSize.width).clamp(0.0, 1.0);
    final y = (point.dy / _canvasSize.height).clamp(0.0, 1.0);
    return Offset(x, y);
  }

  void _setTool(_MarkupTool tool) {
    setState(() {
      _tool = tool;
      _activeDrawingIndex = null;
      _movingSelected = false;
      _lastMovePoint = null;
    });
    if (tool != _MarkupTool.text && _textFocus.hasFocus) {
      _textFocus.unfocus();
    }
  }

  void _handleTapUp(TapUpDetails details) {
    if (_saving || _canvasSize.isEmpty) return;
    final point = _normalizePoint(details.localPosition);
    final hit = _hitLayerIndex(point);

    if (_tool == _MarkupTool.text) {
      if (hit != null) {
        _selectLayer(hit);
        if (_layers[hit].tool == _MarkupTool.text) {
          _textFocus.requestFocus();
        }
        return;
      }
      _addTextLayer(point);
      return;
    }

    _selectLayer(hit);
  }

  void _handlePanStart(DragStartDetails details) {
    if (_saving || _canvasSize.isEmpty) return;
    final point = _normalizePoint(details.localPosition);
    final hit = _hitLayerIndex(point);

    if (hit != null) {
      _selectLayer(hit);
      setState(() {
        _movingSelected = true;
        _lastMovePoint = point;
        _activeDrawingIndex = null;
      });
      return;
    }

    if (_tool == _MarkupTool.text) {
      _selectLayer(null);
      return;
    }

    final layer = _MarkupLayer(
      tool: _tool,
      points: _tool == _MarkupTool.brush ? [point] : [point, point],
      color: _brushColor,
      width: _brushWidth,
    );

    setState(() {
      _layers.add(layer);
      _activeDrawingIndex = _layers.length - 1;
      _selectedLayerIndex = _activeDrawingIndex;
      _movingSelected = false;
      _lastMovePoint = null;
    });
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (_saving || _canvasSize.isEmpty) return;
    final point = _normalizePoint(details.localPosition);

    if (_movingSelected &&
        _selectedLayerIndex != null &&
        _lastMovePoint != null) {
      final idx = _selectedLayerIndex!;
      if (idx >= 0 && idx < _layers.length) {
        final delta = point - _lastMovePoint!;
        setState(() {
          _translateLayer(_layers[idx], delta);
          _lastMovePoint = point;
        });
      }
      return;
    }

    final idx = _activeDrawingIndex;
    if (idx == null || idx < 0 || idx >= _layers.length) return;

    setState(() {
      final active = _layers[idx];
      if (active.tool == _MarkupTool.brush) {
        active.points.add(point);
      } else if (active.points.length >= 2) {
        active.points[1] = point;
      }
    });
  }

  void _handlePanEnd([DragEndDetails? _]) {
    if (_saving) return;
    setState(() {
      _activeDrawingIndex = null;
      _movingSelected = false;
      _lastMovePoint = null;
    });
  }

  void _selectLayer(int? index) {
    setState(() {
      _selectedLayerIndex = index;
      if (index != null && index >= 0 && index < _layers.length) {
        final layer = _layers[index];
        _brushColor = layer.color;
        _brushWidth = layer.width;
      }
    });
    _syncTextEditorFromSelection();
  }

  int? _hitLayerIndex(Offset normalizedPoint) {
    if (_canvasSize.isEmpty) return null;
    final pointPx = _toPixel(normalizedPoint, _canvasSize);
    for (var i = _layers.length - 1; i >= 0; i--) {
      if (_layerHitAtPx(_layers[i], pointPx, _canvasSize, tolerancePx: 18)) {
        return i;
      }
    }
    return null;
  }

  void _translateLayer(_MarkupLayer layer, Offset delta) {
    if (layer.points.isEmpty || _canvasSize.isEmpty) return;
    final bounds = _layerBoundsNormalized(layer, _canvasSize);
    if (bounds == null) return;

    final adjustedDx = delta.dx.clamp(-bounds.left, 1.0 - bounds.right);
    final adjustedDy = delta.dy.clamp(-bounds.top, 1.0 - bounds.bottom);

    if (adjustedDx.abs() < 0.000001 && adjustedDy.abs() < 0.000001) return;

    for (var i = 0; i < layer.points.length; i++) {
      final p = layer.points[i];
      layer.points[i] = Offset(p.dx + adjustedDx, p.dy + adjustedDy);
    }
  }

  void _addTextLayer(Offset normalizedPoint) {
    setState(() {
      _layers.add(
        _MarkupLayer(
          tool: _MarkupTool.text,
          points: [normalizedPoint],
          color: _brushColor,
          width: _brushWidth,
          text: '文字',
        ),
      );
      _selectedLayerIndex = _layers.length - 1;
    });
    _syncTextEditorFromSelection(focus: true);
  }

  void _syncTextEditorFromSelection({bool focus = false}) {
    final layer = _selectedLayer;
    if (layer != null && layer.tool == _MarkupTool.text) {
      final value = layer.text ?? '';
      if (_textController.text != value) {
        _textController.value = TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: value.length),
        );
      }
      if (focus) _textFocus.requestFocus();
      return;
    }
    if (_textController.text.isNotEmpty) {
      _textController.clear();
    }
    if (_textFocus.hasFocus) {
      _textFocus.unfocus();
    }
  }

  void _applyTextEditor() {
    final idx = _selectedLayerIndex;
    if (idx == null || idx < 0 || idx >= _layers.length) return;
    final layer = _layers[idx];
    if (layer.tool != _MarkupTool.text) return;

    final value = _textController.text.trim();
    setState(() {
      if (value.isEmpty) {
        _layers.removeAt(idx);
        _selectedLayerIndex = null;
      } else {
        layer.text = value;
      }
    });
    _syncTextEditorFromSelection();
  }

  void _deleteSelected() {
    final idx = _selectedLayerIndex;
    if (idx == null || idx < 0 || idx >= _layers.length) return;
    setState(() {
      _layers.removeAt(idx);
      _selectedLayerIndex = null;
      _activeDrawingIndex = null;
      _movingSelected = false;
      _lastMovePoint = null;
    });
    _syncTextEditorFromSelection();
  }

  void _undo() {
    if (_layers.isEmpty) return;
    setState(() {
      _layers.removeLast();
      if (_selectedLayerIndex != null &&
          _selectedLayerIndex! >= _layers.length) {
        _selectedLayerIndex = _layers.isEmpty ? null : _layers.length - 1;
      }
    });
    _syncTextEditorFromSelection();
  }

  void _clear() {
    if (_layers.isEmpty) return;
    setState(() {
      _layers.clear();
      _selectedLayerIndex = null;
      _activeDrawingIndex = null;
      _movingSelected = false;
      _lastMovePoint = null;
    });
    _syncTextEditorFromSelection();
  }

  Future<void> _saveAndBack() async {
    if (_saving) return;
    final outputPath = await _exportAnnotatedImage();
    if (!mounted) return;
    if (outputPath == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('標記儲存失敗，請重試')));
      return;
    }
    Navigator.of(context).pop(outputPath);
  }

  Future<String?> _exportAnnotatedImage() async {
    final sourceImage = _sourceImage;
    if (sourceImage == null || _canvasSize.isEmpty) return null;

    setState(() => _saving = true);
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final outputWidth = sourceImage.width.toDouble();
      final outputHeight = sourceImage.height.toDouble();

      canvas.drawImageRect(
        sourceImage,
        Rect.fromLTWH(0, 0, outputWidth, outputHeight),
        Rect.fromLTWH(0, 0, outputWidth, outputHeight),
        Paint(),
      );

      final widthScale = outputWidth / _canvasSize.width;
      final heightScale = outputHeight / _canvasSize.height;
      final strokeScale = (widthScale + heightScale) / 2;

      final exportSize = Size(outputWidth, outputHeight);
      for (final layer in _layers) {
        _drawMarkupLayer(canvas, layer, exportSize, widthScale: strokeScale);
      }

      final picture = recorder.endRecording();
      final image = await picture.toImage(
        sourceImage.width,
        sourceImage.height,
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return null;

      final dir = await getTemporaryDirectory();
      final base = p.basenameWithoutExtension(widget.imagePath);
      final outputPath = p.join(
        dir.path,
        '${base}_markup_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      final file = File(outputPath);
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      return file.path;
    } catch (_) {
      return null;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = File(widget.imagePath).existsSync();
    final selectedTextLayer = _selectedLayer?.tool == _MarkupTool.text;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
        ),
        title: const Text(
          '畫筆標記',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
        actions: [
          TextButton(
            onPressed: (_saving || !canEdit) ? null : _saveAndBack,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(
                    '套用',
                    style: TextStyle(
                      color: AppColors.green,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: canEdit
                  ? LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        var height = width / _aspectRatio;
                        if (height > constraints.maxHeight) {
                          height = constraints.maxHeight;
                        }
                        final actualWidth = height * _aspectRatio;
                        final canvasSize = Size(actualWidth, height);
                        if (_canvasSize != canvasSize) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (!mounted) return;
                            setState(() => _canvasSize = canvasSize);
                          });
                        }

                        return Center(
                          child: SizedBox(
                            width: actualWidth,
                            height: height,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapUp: _handleTapUp,
                                onPanStart: _handlePanStart,
                                onPanUpdate: _handlePanUpdate,
                                onPanEnd: _handlePanEnd,
                                onPanCancel: _handlePanEnd,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image.file(
                                      File(widget.imagePath),
                                      fit: BoxFit.cover,
                                    ),
                                    CustomPaint(
                                      painter: _MarkupPainter(
                                        layers: _layers,
                                        selectedIndex: _selectedLayerIndex,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  : Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Text(
                        '找不到原始照片',
                        style: TextStyle(color: AppColors.text2),
                      ),
                    ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _selectedLayerIndex == null
                      ? '點選可選取；拖曳可移動；文字工具可新增文字'
                      : '已選取，可直接拖曳移動，右側可刪除',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.text3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _ToolChip(
                        icon: Icons.brush,
                        label: '畫筆',
                        selected: _tool == _MarkupTool.brush,
                        onTap: () => _setTool(_MarkupTool.brush),
                      ),
                      const SizedBox(width: 8),
                      _ToolChip(
                        icon: Icons.arrow_right_alt,
                        label: '箭頭',
                        selected: _tool == _MarkupTool.arrow,
                        onTap: () => _setTool(_MarkupTool.arrow),
                      ),
                      const SizedBox(width: 8),
                      _ToolChip(
                        icon: Icons.crop_square,
                        label: '方形',
                        selected: _tool == _MarkupTool.rect,
                        onTap: () => _setTool(_MarkupTool.rect),
                      ),
                      const SizedBox(width: 8),
                      _ToolChip(
                        icon: Icons.circle_outlined,
                        label: '圓形',
                        selected: _tool == _MarkupTool.circle,
                        onTap: () => _setTool(_MarkupTool.circle),
                      ),
                      const SizedBox(width: 8),
                      _ToolChip(
                        icon: Icons.text_fields,
                        label: '文字',
                        selected: _tool == _MarkupTool.text,
                        onTap: () => _setTool(_MarkupTool.text),
                      ),
                    ],
                  ),
                ),
                if (_tool == _MarkupTool.text || selectedTextLayer) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          focusNode: _textFocus,
                          enabled: selectedTextLayer,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 13,
                          ),
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            hintText: selectedTextLayer
                                ? '輸入標註文字'
                                : '先點選或新增一個文字標註',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 9,
                            ),
                          ),
                          onSubmitted: (_) => _applyTextEditor(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: selectedTextLayer ? _applyTextEditor : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.accent,
                          side: BorderSide(
                            color: AppColors.accent.withValues(alpha: 0.55),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        child: const Text('套用文字'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    _ColorChip(
                      color: AppColors.red,
                      selected: _brushColor == AppColors.red,
                      onTap: () => setState(() => _brushColor = AppColors.red),
                    ),
                    const SizedBox(width: 8),
                    _ColorChip(
                      color: AppColors.accent,
                      selected: _brushColor == AppColors.accent,
                      onTap: () =>
                          setState(() => _brushColor = AppColors.accent),
                    ),
                    const SizedBox(width: 8),
                    _ColorChip(
                      color: AppColors.green,
                      selected: _brushColor == AppColors.green,
                      onTap: () =>
                          setState(() => _brushColor = AppColors.green),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: AppColors.accent,
                          inactiveTrackColor: AppColors.border,
                          thumbColor: AppColors.accent,
                          overlayColor: AppColors.accent.withValues(alpha: 0.2),
                          trackHeight: 3,
                        ),
                        child: Slider(
                          min: 2,
                          max: 14,
                          divisions: 12,
                          value: _brushWidth,
                          onChanged: (v) => setState(() => _brushWidth = v),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _MiniActionButton(
                      icon: Icons.undo,
                      tooltip: '復原',
                      onTap: _layers.isEmpty ? null : _undo,
                    ),
                    const SizedBox(width: 6),
                    _MiniActionButton(
                      icon: Icons.delete_sweep_outlined,
                      tooltip: '清除全部',
                      onTap: _layers.isEmpty ? null : _clear,
                      color: AppColors.red,
                    ),
                    const SizedBox(width: 6),
                    _MiniActionButton(
                      icon: Icons.delete_outline,
                      tooltip: '刪除選取',
                      onTap: _selectedLayerIndex == null
                          ? null
                          : _deleteSelected,
                      color: AppColors.red,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _MarkupTool { brush, arrow, rect, circle, text }

class _MarkupLayer {
  _MarkupTool tool;
  List<Offset> points;
  Color color;
  double width;
  String? text;

  _MarkupLayer({
    required this.tool,
    required this.points,
    required this.color,
    required this.width,
    this.text,
  });
}

class _MarkupPainter extends CustomPainter {
  final List<_MarkupLayer> layers;
  final int? selectedIndex;

  const _MarkupPainter({required this.layers, this.selectedIndex});

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < layers.length; i++) {
      _drawMarkupLayer(canvas, layers[i], size);
      if (selectedIndex == i) {
        final bounds = _layerBoundsPx(layers[i], size);
        if (bounds != null) {
          final selectedPaint = Paint()
            ..color = Colors.white.withValues(alpha: 0.9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2;
          final rrect = RRect.fromRectAndRadius(
            bounds.inflate(4),
            const Radius.circular(8),
          );
          canvas.drawRRect(rrect, selectedPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MarkupPainter oldDelegate) => true;
}

void _drawMarkupLayer(
  Canvas canvas,
  _MarkupLayer layer,
  Size size, {
  double widthScale = 1,
}) {
  if (layer.points.isEmpty) return;

  final mapped = layer.points
      .map((p) => Offset(p.dx * size.width, p.dy * size.height))
      .toList();

  final paint = Paint()
    ..color = layer.color
    ..style = PaintingStyle.stroke
    ..strokeWidth = layer.width * widthScale
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  switch (layer.tool) {
    case _MarkupTool.brush:
      if (mapped.length == 1) {
        canvas.drawCircle(
          mapped.first,
          (layer.width * widthScale) / 2,
          paint..style = PaintingStyle.fill,
        );
        return;
      }
      final path = Path()..moveTo(mapped.first.dx, mapped.first.dy);
      for (var i = 1; i < mapped.length; i++) {
        path.lineTo(mapped[i].dx, mapped[i].dy);
      }
      canvas.drawPath(path, paint);
      return;

    case _MarkupTool.arrow:
      if (mapped.length < 2) return;
      final start = mapped.first;
      final end = mapped.last;
      canvas.drawLine(start, end, paint);

      final v = end - start;
      final len = v.distance;
      if (len <= 0.5) return;

      final angle = math.atan2(v.dy, v.dx);
      final headLen = math.max(layer.width * widthScale * 3.2, 10);
      const headAngle = math.pi / 7;

      final p1 = Offset(
        end.dx - math.cos(angle - headAngle) * headLen,
        end.dy - math.sin(angle - headAngle) * headLen,
      );
      final p2 = Offset(
        end.dx - math.cos(angle + headAngle) * headLen,
        end.dy - math.sin(angle + headAngle) * headLen,
      );

      canvas.drawLine(end, p1, paint);
      canvas.drawLine(end, p2, paint);
      return;

    case _MarkupTool.rect:
      if (mapped.length < 2) return;
      final rect = Rect.fromPoints(mapped.first, mapped.last);
      canvas.drawRect(rect, paint);
      return;

    case _MarkupTool.circle:
      if (mapped.length < 2) return;
      final rect = Rect.fromPoints(mapped.first, mapped.last);
      canvas.drawOval(rect, paint);
      return;

    case _MarkupTool.text:
      final content = (layer.text ?? '').trim();
      if (content.isEmpty) return;
      final painter = _buildTextPainter(layer, maxWidth: size.width * 0.72);
      painter.paint(canvas, mapped.first);
      return;
  }
}

Offset _toPixel(Offset normalized, Size size) {
  return Offset(normalized.dx * size.width, normalized.dy * size.height);
}

bool _layerHitAtPx(
  _MarkupLayer layer,
  Offset pointPx,
  Size size, {
  required double tolerancePx,
}) {
  if (layer.points.isEmpty) return false;
  final mapped = layer.points.map((p) => _toPixel(p, size)).toList();

  switch (layer.tool) {
    case _MarkupTool.brush:
      if (mapped.length == 1) {
        return (pointPx - mapped.first).distance <= tolerancePx;
      }
      for (var i = 0; i < mapped.length - 1; i++) {
        final d = _distanceToSegmentPx(pointPx, mapped[i], mapped[i + 1]);
        if (d <= tolerancePx) return true;
      }
      return false;

    case _MarkupTool.arrow:
      if (mapped.length < 2) return false;
      final lineDist = _distanceToSegmentPx(pointPx, mapped.first, mapped.last);
      if (lineDist <= tolerancePx) return true;
      return (pointPx - mapped.last).distance <= tolerancePx * 1.3;

    case _MarkupTool.rect:
      if (mapped.length < 2) return false;
      final rect = Rect.fromPoints(
        mapped.first,
        mapped.last,
      ).inflate(tolerancePx);
      return rect.contains(pointPx);

    case _MarkupTool.circle:
      if (mapped.length < 2) return false;
      final rect = Rect.fromPoints(mapped.first, mapped.last);
      if (rect.width <= 0 || rect.height <= 0) {
        return (pointPx - rect.center).distance <= tolerancePx;
      }
      final expanded = rect.inflate(tolerancePx);
      final cx = expanded.center.dx;
      final cy = expanded.center.dy;
      final rx = expanded.width / 2;
      final ry = expanded.height / 2;
      if (rx <= 0 || ry <= 0) return false;
      final dx = (pointPx.dx - cx) / rx;
      final dy = (pointPx.dy - cy) / ry;
      return dx * dx + dy * dy <= 1;

    case _MarkupTool.text:
      final bounds = _layerBoundsPx(layer, size);
      if (bounds == null) return false;
      return bounds.inflate(tolerancePx * 0.4).contains(pointPx);
  }
}

Rect? _layerBoundsPx(_MarkupLayer layer, Size size) {
  if (layer.points.isEmpty) return null;

  if (layer.tool == _MarkupTool.text) {
    final content = (layer.text ?? '').trim();
    if (content.isEmpty) return null;
    final anchor = _toPixel(layer.points.first, size);
    final painter = _buildTextPainter(layer, maxWidth: size.width * 0.72);
    return Rect.fromLTWH(anchor.dx, anchor.dy, painter.width, painter.height);
  }

  final mapped = layer.points.map((p) => _toPixel(p, size)).toList();
  if (mapped.isEmpty) return null;

  var minX = mapped.first.dx;
  var minY = mapped.first.dy;
  var maxX = mapped.first.dx;
  var maxY = mapped.first.dy;

  for (final p in mapped) {
    if (p.dx < minX) minX = p.dx;
    if (p.dy < minY) minY = p.dy;
    if (p.dx > maxX) maxX = p.dx;
    if (p.dy > maxY) maxY = p.dy;
  }

  if ((maxX - minX).abs() < 1) {
    minX -= 8;
    maxX += 8;
  }
  if ((maxY - minY).abs() < 1) {
    minY -= 8;
    maxY += 8;
  }

  final inflateBy = math.max(layer.width * 0.9, 6).toDouble();
  return Rect.fromLTRB(minX, minY, maxX, maxY).inflate(inflateBy);
}

Rect? _layerBoundsNormalized(_MarkupLayer layer, Size size) {
  final px = _layerBoundsPx(layer, size);
  if (px == null || size.width <= 0 || size.height <= 0) return null;
  return Rect.fromLTRB(
    (px.left / size.width).clamp(0.0, 1.0),
    (px.top / size.height).clamp(0.0, 1.0),
    (px.right / size.width).clamp(0.0, 1.0),
    (px.bottom / size.height).clamp(0.0, 1.0),
  );
}

TextPainter _buildTextPainter(_MarkupLayer layer, {required double maxWidth}) {
  final fontSize = math.max(layer.width * 3 + 7, 14).toDouble();
  final painter = TextPainter(
    text: TextSpan(
      text: layer.text,
      style: TextStyle(
        color: layer.color,
        fontSize: fontSize,
        fontWeight: FontWeight.w900,
        height: 1.12,
        shadows: const [
          Shadow(color: Colors.black54, blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
    ),
    textDirection: TextDirection.ltr,
  );
  painter.layout(maxWidth: maxWidth);
  return painter;
}

double _distanceToSegmentPx(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final ap = p - a;
  final ab2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (ab2 <= 0.000001) return ap.distance;
  final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / ab2).clamp(0.0, 1.0);
  final closest = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
  return (p - closest).distance;
}

class _ColorChip extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ColorChip({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? Colors.white : Colors.transparent,
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.3),
              blurRadius: selected ? 8 : 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ToolChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.18)
              : AppColors.surface2,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.8)
                : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? AppColors.accent : AppColors.text2,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.accent : AppColors.text2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color? color;

  const _MiniActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final fg = color ?? AppColors.text2;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap != null ? 1 : 0.35,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.surface2,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: (color ?? AppColors.border).withValues(alpha: 0.65),
            ),
          ),
          child: Icon(icon, size: 17, color: fg),
        ),
      ),
    );
  }
}
