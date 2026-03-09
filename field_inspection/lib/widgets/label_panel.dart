// Phase 1 — Post-shot label panel for defect photos (defect-module-guide.md §10)
// New mode + Edit mode; slides in from bottom after shooting
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/constants/colors.dart';
import '../core/constants/defects.dart';
import '../core/utils/file_naming.dart';
import '../models/defect_photo.dart';
import '../providers/defect_provider.dart';

class LabelPanel extends StatefulWidget {
  final String currentBuilding; // 棟別 e.g. "A棟"
  final String currentFloor; // raw floor e.g. "1", "B1"
  final List<String> recentBuildings; // max 5
  final List<String> recentSpaces; // max 5
  final List<String> pinnedSpaces; // fixed 4 slots
  final int? maxStairFloor; // 來自樓梯設定的最高樓層（MAX）
  final List<DefectCategory> categories;
  final Map<String, int> nextIndexByCategory; // 新照片 mode 預覽流水號
  final String category; // 主類別，e.g. '防火門'
  final String subCategory; // 子類別，e.g. '門弓器損壞'（用於檔名）
  final int previewIndex; // 下一張或編輯中照片的流水號（預覽用）
  final String previewPhotoUri; // panel 顯示目前正在登記的照片
  final DefectPhoto? editingPhoto; // 非 null = edit mode
  final ValueChanged<String>? onAddRecentBuilding;
  final ValueChanged<String>? onRemoveRecentBuilding;
  final void Function(int index, String value)? onUpdatePinnedSpace;
  final void Function(
    String category,
    String subCategory,
    String building,
    String floor,
    String space,
    String description,
  )
  onConfirm;
  final void Function(String category, String subCategory) onSkip; // 新照片=儲存但不標記
  final VoidCallback onCancel; // 關閉 panel，不儲存任何變更
  final VoidCallback? onAnnotate; // 畫筆標記
  final VoidCallback? onRetake; // edit mode 才顯示
  final VoidCallback? onDelete; // edit mode 才顯示

  const LabelPanel({
    super.key,
    required this.currentBuilding,
    required this.currentFloor,
    required this.recentBuildings,
    required this.recentSpaces,
    required this.pinnedSpaces,
    this.maxStairFloor,
    required this.categories,
    required this.nextIndexByCategory,
    required this.category,
    required this.subCategory,
    required this.previewIndex,
    required this.previewPhotoUri,
    this.editingPhoto,
    this.onAddRecentBuilding,
    this.onRemoveRecentBuilding,
    this.onUpdatePinnedSpace,
    required this.onConfirm,
    required this.onSkip,
    required this.onCancel,
    this.onAnnotate,
    this.onRetake,
    this.onDelete,
  });

  @override
  State<LabelPanel> createState() => _LabelPanelState();
}

const _kBaseQuickFloorRaws = ['R', '1', 'B1'];

class _LabelPanelState extends State<LabelPanel> {
  late String _building;
  late String _floor;
  late String _selectedCategory;
  late String _selectedSubCategory;
  late List<String> _buildingTags;
  late List<String> _pinnedSpaces;
  final List<String> _extraQuickFloors = [];
  bool _inputDialogOpen = false;
  final _buildingController = TextEditingController();
  final _floorController = TextEditingController();
  final _spaceController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _buildingFocus = FocusNode();
  final _spaceFocus = FocusNode();

  bool get _isEditMode => widget.editingPhoto != null;

  DefectCategory get _selectedCatData {
    return widget.categories.firstWhere(
      (c) => c.name == _selectedCategory,
      orElse: () => widget.categories.first,
    );
  }

  @override
  void initState() {
    super.initState();

    if (_isEditMode) {
      // Edit mode：帶入已存的 floor / space
      final photo = widget.editingPhoto!;
      _building = (photo.building ?? widget.currentBuilding).trim();
      _floor = floorDisplayToRaw(photo.floor ?? widget.currentFloor);
      _spaceController.text = photo.space ?? '';
      _descriptionController.text = photo.description ?? '';
      _selectedCategory = photo.category;
      _selectedSubCategory = photo.subCategory;
    } else {
      // 新照片 mode：帶入跨 shot 保留的樓層，清空空間
      _building = widget.currentBuilding.trim();
      _floor = widget.currentFloor;
      _selectedCategory = widget.category;
      _selectedSubCategory = widget.subCategory;
    }
    _buildingController.text = _building;
    _syncFloorInput();
    _buildingTags = _initBuildingTags();
    _pinnedSpaces = widget.pinnedSpaces.isEmpty
        ? ['梯廳', '右側', '左側']
        : [...widget.pinnedSpaces];

    final initialCat = _selectedCatData;
    if (initialCat.subCategories.contains(_selectedSubCategory) == false) {
      _selectedSubCategory = initialCat.subCategories.first;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 320), () {
        if (mounted) _spaceFocus.requestFocus();
      });
    });
  }

  @override
  void dispose() {
    _buildingController.dispose();
    _floorController.dispose();
    _spaceController.dispose();
    _descriptionController.dispose();
    _buildingFocus.dispose();
    _spaceFocus.dispose();
    super.dispose();
  }

  void _adjustFloor(int delta) {
    setState(() => _floor = adjFloor(_floor, delta));
    _syncFloorInput();
  }

  void _setFloor(String raw) {
    setState(() => _floor = raw);
    _syncFloorInput();
  }

  void _setBuilding(String building) {
    final value = building.trim();
    if (value.isEmpty) return;
    setState(() {
      _building = value;
      _buildingController.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
  }

  void _setCategory(String category) {
    if (_selectedCategory == category) return;
    final cat = widget.categories.firstWhere(
      (c) => c.name == category,
      orElse: () => widget.categories.first,
    );
    setState(() {
      _selectedCategory = category;
      _selectedSubCategory = cat.subCategories.first;
    });
  }

  void _setSubCategory(String subCategory) {
    setState(() => _selectedSubCategory = subCategory);
  }

  String _floorInputText(String raw) {
    final t = raw.trim().toUpperCase();
    if (t.endsWith('F')) return t.substring(0, t.length - 1);
    return t;
  }

  void _syncFloorInput() {
    final text = _floorInputText(_floor);
    if (_floorController.text == text) return;
    _floorController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  String? _normalizeFloorRaw(String text) {
    final input = text.trim().toUpperCase();
    if (input.isEmpty) return _floor.isEmpty ? '1' : _floor;
    if (input == 'R' || input == 'RF') return 'R';

    final basementMatch = RegExp(r'^B(\d+)(F)?$').firstMatch(input);
    if (basementMatch != null) {
      final level = int.tryParse(basementMatch.group(1)!);
      if (level == null || level <= 0) return null;
      return 'B$level';
    }

    final groundMatch = RegExp(r'^(\d+)(F)?$').firstMatch(input);
    if (groundMatch != null) {
      final level = int.tryParse(groundMatch.group(1)!);
      if (level == null || level <= 0) return '1';
      return '$level';
    }
    return null;
  }

  void _commitFloorInput(String text) {
    final normalized = _normalizeFloorRaw(text);
    if (normalized == null) {
      _syncFloorInput();
      return;
    }
    setState(() => _floor = normalized);
    _syncFloorInput();
  }

  List<String> get _floorQuickRaws {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in _kBaseQuickFloorRaws) {
      if (seen.add(raw)) result.add(raw);
    }
    final maxFloor = widget.maxStairFloor;
    if (maxFloor != null && maxFloor > 0) {
      final maxRaw = '$maxFloor';
      if (seen.add(maxRaw)) result.add(maxRaw);
    }
    for (final raw in _extraQuickFloors) {
      if (seen.add(raw)) result.add(raw);
    }
    return result;
  }

  Future<String?> _showInputDialog({
    required String title,
    required String initialValue,
    required String hintText,
    required String confirmText,
  }) async {
    if (!mounted || _inputDialogOpen) return null;
    _inputDialogOpen = true;
    var value = initialValue;
    try {
      final result = await showDialog<String>(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            title,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: TextFormField(
            initialValue: initialValue,
            autofocus: true,
            style: const TextStyle(color: AppColors.text),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: const TextStyle(color: AppColors.text3),
            ),
            onChanged: (v) => value = v,
            onFieldSubmitted: (_) => Navigator.pop(ctx, value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消', style: TextStyle(color: AppColors.text2)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, value.trim()),
              child: Text(
                confirmText,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      );
      if (result == null) return null;
      return result.trim();
    } finally {
      _inputDialogOpen = false;
    }
  }

  Future<void> _addCustomQuickFloor() async {
    final input = await _showInputDialog(
      title: '新增快速樓層',
      initialValue: '',
      hintText: '例如：2、B2、R',
      confirmText: '新增',
    );
    if (!mounted || input == null || input.isEmpty) return;
    final normalized = _normalizeFloorRaw(input);
    if (normalized == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓層格式錯誤，請輸入 2、B2 或 R')));
      return;
    }
    if (_floorQuickRaws.contains(normalized)) {
      _setFloor(normalized);
      return;
    }
    setState(() => _extraQuickFloors.add(normalized));
    _setFloor(normalized);
  }

  /// Chip 點擊：append 到現有空間（defect-module-guide.md §12）
  void _appendSpace(String space) {
    _spaceController.text = _spaceController.text + space;
    _spaceFocus.requestFocus();
    _spaceController.selection = TextSelection.fromPosition(
      TextPosition(offset: _spaceController.text.length),
    );
    setState(() {});
  }

  List<String> _initBuildingTags() {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in [...widget.recentBuildings, _building]) {
      final value = raw.trim();
      if (value.isEmpty) continue;
      if (!seen.add(value)) continue;
      result.add(value);
    }
    return result;
  }

  void _addBuildingTag(String rawValue, {bool selectAfterAdd = true}) {
    final value = rawValue.trim();
    if (value.isEmpty) return;
    if (_buildingTags.contains(value) == false) {
      setState(() => _buildingTags = [..._buildingTags, value]);
    }
    widget.onAddRecentBuilding?.call(value);
    if (selectAfterAdd) _setBuilding(value);
  }

  void _commitBuildingInput() {
    final value = _buildingController.text.trim();
    if (value.isEmpty) return;
    _addBuildingTag(value);
  }

  void _removeBuildingTag(String value) {
    setState(() {
      _buildingTags = _buildingTags.where((b) => b != value).toList();
      if (_building == value) {
        _building = '';
        _buildingController.clear();
      }
    });
    widget.onRemoveRecentBuilding?.call(value);
  }

  Future<void> _editPinnedSpace(int index) async {
    final saved = await _showInputDialog(
      title: '編輯 PIN 字串',
      initialValue: _pinnedSpaces[index],
      hintText: '例如：+23r4567',
      confirmText: '儲存',
    );
    if (!mounted || saved == null) return;
    final updated = [..._pinnedSpaces];
    updated[index] = saved;
    setState(() => _pinnedSpaces = updated);
    widget.onUpdatePinnedSpace?.call(index, saved);
  }

  Future<void> _addPinnedSpace() async {
    final saved = await _showInputDialog(
      title: '新增 PIN 字串',
      initialValue: '',
      hintText: '例如：梯廳',
      confirmText: '新增',
    );
    if (!mounted || saved == null || saved.isEmpty) return;
    final updated = [..._pinnedSpaces, saved];
    setState(() => _pinnedSpaces = updated);
    widget.onUpdatePinnedSpace?.call(updated.length - 1, saved);
  }

  /// 即時預覽檔名（defect-module-guide.md §13）
  int get _previewPhotoIndex {
    if (_isEditMode) return widget.editingPhoto!.index;
    return widget.nextIndexByCategory[_selectedCategory] ?? widget.previewIndex;
  }

  String get _previewFilename {
    return buildDefectFilename(
      _previewPhotoIndex,
      _selectedSubCategory,
      _floor.isNotEmpty ? _floor : null,
      _spaceController.text.trim().isNotEmpty
          ? _spaceController.text.trim()
          : null,
      building: _building.isNotEmpty ? _building : null,
    );
  }

  String get _previewFilenameNoExt {
    final dot = _previewFilename.lastIndexOf('.');
    if (dot <= 0) return _previewFilename;
    return _previewFilename.substring(0, dot);
  }

  Future<void> _confirm() async {
    final building = _buildingController.text.trim();
    if (_floor.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('請先設定樓層')));
      return;
    }

    final space = _spaceController.text.trim();
    final description = _descriptionController.text.trim();
    if (space.isEmpty) {
      final shouldSave = await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text(
            '尚未填寫名稱',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: const Text(
            '你還沒有填寫 SPACE 名稱，要直接儲存嗎？',
            style: TextStyle(color: AppColors.text2),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(
                '返回填寫',
                style: TextStyle(color: AppColors.text2),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                '直接儲存',
                style: TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      );
      if (shouldSave != true) return;
    }

    _addBuildingTag(building, selectAfterAdd: false);
    widget.onConfirm(
      _selectedCategory,
      _selectedSubCategory,
      building,
      _floor,
      space,
      description,
    );
  }

  void _skip() {
    widget.onSkip(_selectedCategory, _selectedSubCategory);
  }

  @override
  Widget build(BuildContext context) {
    final selectedCat = _selectedCatData;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(
          top: BorderSide(
            color: AppColors.accent.withValues(alpha: 0.5),
            width: 1.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // 正在登記的照片 + 目前類別資訊（prototype/defect-form.html）
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: double.infinity,
                    height: 210,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: File(widget.previewPhotoUri).existsSync()
                              ? Image.file(
                                  File(widget.previewPhotoUri),
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  color: AppColors.bg,
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.broken_image,
                                    color: AppColors.text3,
                                  ),
                                ),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.68),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          left: 10,
                          child: GestureDetector(
                            onTap: widget.onAnnotate,
                            child: Opacity(
                              opacity: widget.onAnnotate != null ? 1.0 : 0.4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: AppColors.border,
                                    width: 0.8,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.edit_outlined,
                                      size: 12,
                                      color: AppColors.text,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      '畫筆標記',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.text,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.border,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              '第 $_previewPhotoIndex 張',
                              style: const TextStyle(
                                fontSize: 10,
                                fontFamily: 'JetBrains Mono',
                                color: AppColors.text2,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 10,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${_isEditMode ? '✏️' : '📷'} $_selectedCategory › $_selectedSubCategory',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.text,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _previewFilenameNoExt,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        fontFamily: 'JetBrains Mono',
                                        shadows: [
                                          Shadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.55,
                                            ),
                                            blurRadius: 6,
                                            offset: const Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              if (_isEditMode)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.red.withValues(
                                      alpha: 0.14,
                                    ),
                                    border: Border.all(
                                      color: AppColors.red.withValues(
                                        alpha: 0.4,
                                      ),
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    '編輯',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.red,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 類別
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _RowLabel('類別'),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 42,
                              child: DropdownButtonFormField<String>(
                                key: ValueKey('cat_$_selectedCategory'),
                                initialValue: _selectedCategory,
                                isExpanded: true,
                                dropdownColor: AppColors.surface2,
                                decoration: const InputDecoration(
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 9,
                                  ),
                                ),
                                items: widget.categories.map((c) {
                                  return DropdownMenuItem<String>(
                                    value: c.name,
                                    child: Text(
                                      '${c.icon} ${c.name}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (v) {
                                  if (v != null) _setCategory(v);
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SizedBox(
                              height: 42,
                              child: DropdownButtonFormField<String>(
                                key: ValueKey('sub_$_selectedSubCategory'),
                                initialValue: _selectedSubCategory,
                                isExpanded: true,
                                dropdownColor: AppColors.surface2,
                                decoration: const InputDecoration(
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 9,
                                  ),
                                ),
                                items: selectedCat.subCategories.map((sub) {
                                  return DropdownMenuItem<String>(
                                    value: sub,
                                    child: Text(
                                      sub,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (v) {
                                  if (v != null) _setSubCategory(v);
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 說明（放在類別下方）
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _RowLabel('說明'),
                    Expanded(
                      child: TextField(
                        controller: _descriptionController,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 13,
                        ),
                        textInputAction: TextInputAction.newline,
                        minLines: 2,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          hintText: '補充說明（可選）',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 棟別 + 快速棟別
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _RowLabel('棟別'),
                    Expanded(
                      child: Row(
                        children: [
                          SizedBox(
                            width: 132,
                            height: 38,
                            child: TextField(
                              controller: _buildingController,
                              focusNode: _buildingFocus,
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 13,
                              ),
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                hintText: 'A棟…',
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                              ),
                              onChanged: (v) =>
                                  setState(() => _building = v.trim()),
                              onSubmitted: (_) => _commitBuildingInput(),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: _commitBuildingInput,
                            child: Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.surface2,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.border,
                                  width: 1.3,
                                ),
                              ),
                              child: const Text(
                                '+',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: AppColors.text2,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SizedBox(
                              height: 28,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: _buildingTags.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 6),
                                itemBuilder: (_, i) {
                                  final b = _buildingTags[i];
                                  final isSelected = _building == b;
                                  return GestureDetector(
                                    onTap: () => _setBuilding(b),
                                    onLongPress: () => _removeBuildingTag(b),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 120,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.accent.withValues(
                                                alpha: 0.18,
                                              )
                                            : AppColors.surface2,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: isSelected
                                              ? AppColors.accent.withValues(
                                                  alpha: 0.75,
                                                )
                                              : AppColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        b,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: isSelected
                                              ? AppColors.accent
                                              : AppColors.text3,
                                          fontFamily: 'JetBrains Mono',
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 樓層 + 快速樓層
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const _RowLabel('樓層'),
                    Expanded(
                      child: Row(
                        children: [
                          SizedBox(
                            width: 146,
                            child: _FloorStepper(
                              controller: _floorController,
                              onUp: () => _adjustFloor(1),
                              onDown: () => _adjustFloor(-1),
                              onInputSubmitted: _commitFloorInput,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SizedBox(
                              height: 32,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: _floorQuickRaws.length + 1,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 7),
                                itemBuilder: (_, i) {
                                  if (i == _floorQuickRaws.length) {
                                    return GestureDetector(
                                      onTap: _addCustomQuickFloor,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: AppColors.surface2,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: const Text(
                                          '+',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.text2,
                                            height: 1.0,
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                  final raw = _floorQuickRaws[i];
                                  final isSelected = _floor == raw;
                                  return GestureDetector(
                                    onTap: () => _setFloor(raw),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 120,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.accent.withValues(
                                                alpha: 0.18,
                                              )
                                            : AppColors.surface2,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: isSelected
                                              ? AppColors.accent.withValues(
                                                  alpha: 0.7,
                                                )
                                              : AppColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        raw,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          fontFamily: 'JetBrains Mono',
                                          color: isSelected
                                              ? AppColors.accent
                                              : AppColors.text2,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // SPACE
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _RowLabel('SPACE'),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface2,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.55),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.12),
                              blurRadius: 14,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _spaceController,
                                focusNode: _spaceFocus,
                                style: const TextStyle(
                                  color: AppColors.text,
                                  fontSize: 14,
                                ),
                                textInputAction: TextInputAction.done,
                                decoration: const InputDecoration(
                                  hintText: '西側、入口…',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                ),
                                onChanged: (_) => setState(() {}),
                                onSubmitted: (_) => _confirm(),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.only(right: 12),
                              child: Icon(
                                Icons.keyboard_return_rounded,
                                size: 16,
                                color: AppColors.text3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _RowLabel('歷史'),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final pinCount = _pinnedSpaces.length;
                          const gap = 8.0;
                          final cellWidth =
                              (constraints.maxWidth - gap * 2) / 3;
                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              for (int i = 0; i < pinCount; i++)
                                SizedBox(
                                  width: cellWidth,
                                  child: _PinnedSpaceChip(
                                    value: _pinnedSpaces[i],
                                    onTap: () {
                                      final value = _pinnedSpaces[i].trim();
                                      if (value.isNotEmpty) _appendSpace(value);
                                    },
                                    onLongPress: () => _editPinnedSpace(i),
                                  ),
                                ),
                              SizedBox(
                                width: cellWidth,
                                child: _AddPinnedChip(onTap: _addPinnedSpace),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (!_isEditMode)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      '可先暫存未標記，稍後再回缺失列表補上',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.text3,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                  ),

                // 第一列：確認 + edit 快速按鍵
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _confirm,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          _isEditMode ? '✓ 更新' : '✓ 確認',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    if (_isEditMode && widget.onRetake != null) ...[
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: widget.onRetake,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.accent,
                          side: BorderSide(
                            color: AppColors.accent.withValues(alpha: 0.6),
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Icon(Icons.camera_alt, size: 18),
                      ),
                    ],
                    if (_isEditMode && widget.onDelete != null) ...[
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: widget.onDelete,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.red,
                          side: BorderSide(
                            color: AppColors.red.withValues(alpha: 0.6),
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Icon(Icons.delete_outline, size: 18),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),

                // 第二列：暫存（新照片）＋取消（兩種模式都可）
                Row(
                  children: [
                    if (!_isEditMode) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _skip,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.text2,
                            side: const BorderSide(color: AppColors.border),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            '暫存',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: OutlinedButton(
                        onPressed: widget.onCancel,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.text2,
                          side: const BorderSide(color: AppColors.border),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ).animate().slideY(
      begin: 1,
      end: 0,
      duration: 280.ms,
      curve: const Cubic(0.25, 0.8, 0.25, 1),
    );
  }
}

class _RowLabel extends StatelessWidget {
  final String text;

  const _RowLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.text3,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _PinnedSpaceChip extends StatelessWidget {
  final String value;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _PinnedSpaceChip({
    required this.value,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final text = value.isEmpty ? '長按編輯' : value;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.accent.withValues(alpha: 0.42)),
        ),
        child: Center(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontFamily: 'JetBrains Mono',
              color: value.isEmpty ? AppColors.text3 : AppColors.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _AddPinnedChip extends StatelessWidget {
  final VoidCallback onTap;

  const _AddPinnedChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.border),
        ),
        child: const Text(
          '+',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.text2,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}

// ── Floor stepper (prototype/defect-form.html style) ─────────────

class _FloorStepper extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onUp;
  final VoidCallback onDown;
  final ValueChanged<String> onInputSubmitted;

  const _FloorStepper({
    required this.controller,
    required this.onUp,
    required this.onDown,
    required this.onInputSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _StepBtn(symbol: '−', onTap: onDown),
          Container(width: 1, height: 22, color: AppColors.border),
          Expanded(
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 34,
                    child: TextField(
                      controller: controller,
                      textAlign: TextAlign.right,
                      maxLength: 3,
                      maxLengthEnforcement: MaxLengthEnforcement.enforced,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9bBrRfF]'),
                        ),
                      ],
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontFamily: 'JetBrains Mono',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        filled: false,
                        counterText: '',
                      ),
                      onSubmitted: onInputSubmitted,
                      onEditingComplete: () =>
                          onInputSubmitted(controller.text),
                      onTapOutside: (_) => onInputSubmitted(controller.text),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'F',
                    style: TextStyle(
                      color: AppColors.text3,
                      fontFamily: 'JetBrains Mono',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(width: 1, height: 22, color: AppColors.border),
          _StepBtn(symbol: '+', onTap: onUp),
        ],
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  final String symbol;
  final VoidCallback onTap;
  const _StepBtn({required this.symbol, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 38,
        alignment: Alignment.center,
        child: Text(
          symbol,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w300,
            color: AppColors.text2,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}
