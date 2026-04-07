// Phase 1 — Post-shot label panel for defect photos (defect-module-guide.md §10)
// New mode + Edit mode; slides in from bottom after shooting
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/theme/app_theme.dart';
import '../core/constants/colors.dart';
import '../core/constants/defects.dart';
import '../core/utils/file_naming.dart';
import '../models/defect_photo.dart';
import '../providers/defect_provider.dart';

class LabelPanel extends StatefulWidget {
  final String currentBuilding; // 棟別 e.g. "A棟"
  final String currentStair; // 樓梯 e.g. "A梯"
  final String currentFloor; // raw floor e.g. "1", "B1"
  final String currentSpace; // 空間 e.g. "公共區"
  final bool lockLocation; // 位置先行入口時鎖定棟別/樓梯/樓層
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
  final bool preferPrimaryOnLeft;

  const LabelPanel({
    super.key,
    required this.currentBuilding,
    this.currentStair = '',
    required this.currentFloor,
    this.currentSpace = '',
    this.lockLocation = false,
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
    this.preferPrimaryOnLeft = false,
  });

  @override
  State<LabelPanel> createState() => _LabelPanelState();
}

const _kBaseQuickFloorRaws = ['R', '1', 'B1'];

class _LabelPanelState extends State<LabelPanel> {
  late String _building;
  late String _stair;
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
      _stair = (photo.stair ?? widget.currentStair).trim();
      _floor = floorDisplayToRaw(photo.floor ?? widget.currentFloor);
      _spaceController.text = photo.space ?? '';
      _descriptionController.text = photo.description ?? '';
      _selectedCategory = photo.category;
      _selectedSubCategory = photo.subCategory;
    } else {
      // 新照片 mode：帶入跨 shot 保留的樓層，清空空間
      _building = widget.currentBuilding.trim();
      _stair = widget.currentStair.trim();
      _floor = widget.currentFloor;
      _spaceController.text = widget.currentSpace.trim();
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
    final tokens = context.appTheme;
    try {
      final result = await showDialog<String>(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => AlertDialog(
          backgroundColor: tokens.panel,
          title: Text(
            title,
            style: TextStyle(
              color: tokens.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: TextFormField(
            initialValue: initialValue,
            autofocus: true,
            style: TextStyle(color: tokens.text),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(color: tokens.textSubtle),
            ),
            onChanged: (v) => value = v,
            onFieldSubmitted: (_) => Navigator.pop(ctx, value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('取消', style: TextStyle(color: tokens.textMuted)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, value.trim()),
              child: Text(
                confirmText,
                style: TextStyle(
                  color: tokens.accent,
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

  String get _locationContextLabel {
    final parts = <String>[
      if (_building.trim().isNotEmpty) _building.trim(),
      if (_stair.trim().isNotEmpty) _stair.trim(),
      if (_floor.trim().isNotEmpty) floorDisplay(_floor),
      if (_spaceController.text.trim().isNotEmpty) _spaceController.text.trim(),
    ];
    return parts.join(' / ');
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
    final tokens = context.appTheme;
    final selectedCat = _selectedCatData;
    return Container(
      decoration: BoxDecoration(
        color: tokens.panel,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        border: Border(top: BorderSide(color: tokens.strokeStrong, width: 1)),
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
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.82,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: tokens.stroke,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const _PanelDockLabel('功能'),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: double.infinity,
                  height: 180,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: File(widget.previewPhotoUri).existsSync()
                            ? Image.file(
                                File(widget.previewPhotoUri),
                                fit: BoxFit.cover,
                              )
                            : Container(
                                color: tokens.panelRaised,
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.broken_image,
                                  color: tokens.textSubtle,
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
                        left: widget.preferPrimaryOnLeft ? null : 10,
                        right: widget.preferPrimaryOnLeft ? 10 : null,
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
                                  color: Colors.white.withValues(alpha: 0.15),
                                  width: 0.8,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.edit_outlined,
                                    size: 12,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '畫筆標記',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.white,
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
                        right: widget.preferPrimaryOnLeft ? null : 10,
                        left: widget.preferPrimaryOnLeft ? 10 : null,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.15),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            '第 $_previewPhotoIndex 張',
                            style: TextStyle(
                              fontSize: 10,
                              fontFamily: 'JetBrains Mono',
                              color: Colors.white.withValues(alpha: 0.9),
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
                                    '$_selectedCategory / $_selectedSubCategory',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _previewFilenameNoExt,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white.withValues(
                                        alpha: 0.9,
                                      ),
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
                                  color: Colors.white.withValues(alpha: 0.12),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.18),
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '編輯',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white.withValues(alpha: 0.92),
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
              const SizedBox(height: 12),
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
                              dropdownColor: tokens.panelRaised,
                              decoration: InputDecoration(
                                isDense: true,
                                filled: true,
                                fillColor: tokens.panelRaised,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: tokens.stroke),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: tokens.stroke),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: tokens.accent),
                                ),
                              ),
                              items: widget.categories.map((c) {
                                return DropdownMenuItem<String>(
                                  value: c.name,
                                  child: Text(
                                    c.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: tokens.text,
                                    ),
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
                              dropdownColor: tokens.panelRaised,
                              decoration: InputDecoration(
                                isDense: true,
                                filled: true,
                                fillColor: tokens.panelRaised,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: tokens.stroke),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: tokens.stroke),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: tokens.accent),
                                ),
                              ),
                              items: selectedCat.subCategories.map((sub) {
                                return DropdownMenuItem<String>(
                                  value: sub,
                                  child: Text(
                                    sub,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: tokens.text,
                                    ),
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
              if (_stair.isNotEmpty || widget.lockLocation) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _RowLabel('位置'),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: widget.lockLocation
                              ? tokens.tableCellActive
                              : tokens.panelRaised,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: widget.lockLocation
                                ? tokens.info.withValues(alpha: 0.55)
                                : tokens.stroke,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              widget.lockLocation
                                  ? Icons.lock_outline_rounded
                                  : Icons.location_on_outlined,
                              size: 15,
                              color: widget.lockLocation
                                  ? tokens.info
                                  : tokens.textMuted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _locationContextLabel.isEmpty
                                    ? '未指定位置'
                                    : _locationContextLabel,
                                style: const TextStyle(
                                  color: AppColors.text,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                                    enabled: !widget.lockLocation,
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
                                  onTap: widget.lockLocation
                                      ? null
                                      : _commitBuildingInput,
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
                                          onTap: widget.lockLocation
                                              ? null
                                              : () => _setBuilding(b),
                                          onLongPress: widget.lockLocation
                                              ? null
                                              : () => _removeBuildingTag(b),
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
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: isSelected
                                                    ? AppColors.accent
                                                          .withValues(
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
                                    enabled: !widget.lockLocation,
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
                                            onTap: widget.lockLocation
                                                ? null
                                                : _addCustomQuickFloor,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                  ),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: AppColors.surface2,
                                                borderRadius:
                                                    BorderRadius.circular(999),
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
                                          onTap: widget.lockLocation
                                              ? null
                                              : () => _setFloor(raw),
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
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: isSelected
                                                    ? AppColors.accent
                                                          .withValues(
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
                                  color: AppColors.accent.withValues(
                                    alpha: 0.55,
                                  ),
                                  width: 1.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.accent.withValues(
                                      alpha: 0.12,
                                    ),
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
                                      enabled: !widget.lockLocation,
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
                                          onTap: widget.lockLocation
                                              ? null
                                              : () {
                                            final value = _pinnedSpaces[i]
                                                .trim();
                                            if (value.isNotEmpty) {
                                              _appendSpace(value);
                                            }
                                          },
                                          onLongPress: widget.lockLocation
                                              ? null
                                              : () =>
                                              _editPinnedSpace(i),
                                        ),
                                      ),
                                    SizedBox(
                                      width: cellWidth,
                                      child: _AddPinnedChip(
                                        onTap: widget.lockLocation
                                            ? null
                                            : _addPinnedSpace,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      if (!_isEditMode) ...[
                        const SizedBox(height: 14),
                        Text(
                          '可先暫存，稍後再補標記',
                          style: TextStyle(
                            fontSize: 11,
                            color: tokens.textSubtle,
                            fontFamily: 'JetBrains Mono',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const _PanelDockLabel('操作'),
              const SizedBox(height: 8),
              if (_isEditMode &&
                  (widget.onRetake != null || widget.onDelete != null)) ...[
                Row(
                  children: [
                    if (widget.preferPrimaryOnLeft && widget.onDelete != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: widget.onDelete,
                          icon: const Icon(Icons.delete_outline, size: 16),
                          label: const Text(
                            '刪除',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tokens.danger,
                            side: BorderSide(
                              color: tokens.danger.withValues(alpha: 0.6),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    if (widget.onRetake != null && widget.onDelete != null)
                      const SizedBox(width: 10),
                    if (widget.preferPrimaryOnLeft && widget.onRetake != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: widget.onRetake,
                          icon: const Icon(Icons.camera_alt, size: 16),
                          label: const Text(
                            '重拍',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tokens.accent,
                            side: BorderSide(
                              color: tokens.accent.withValues(alpha: 0.6),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    if (!widget.preferPrimaryOnLeft && widget.onRetake != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: widget.onRetake,
                          icon: const Icon(Icons.camera_alt, size: 16),
                          label: const Text(
                            '重拍',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tokens.accent,
                            side: BorderSide(
                              color: tokens.accent.withValues(alpha: 0.6),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    if (!widget.preferPrimaryOnLeft &&
                        widget.onRetake != null &&
                        widget.onDelete != null)
                      const SizedBox(width: 10),
                    if (!widget.preferPrimaryOnLeft && widget.onDelete != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: widget.onDelete,
                          icon: const Icon(Icons.delete_outline, size: 16),
                          label: const Text(
                            '刪除',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tokens.danger,
                            side: BorderSide(
                              color: tokens.danger.withValues(alpha: 0.6),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  if (widget.preferPrimaryOnLeft)
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: _confirm,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: tokens.accent,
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
                  if (widget.preferPrimaryOnLeft) const SizedBox(width: 10),
                  if (!_isEditMode && widget.preferPrimaryOnLeft) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _skip,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: tokens.textMuted,
                          side: BorderSide(color: tokens.stroke),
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
                        foregroundColor: tokens.textMuted,
                        side: BorderSide(color: tokens.stroke),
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
                  if (!widget.preferPrimaryOnLeft) const SizedBox(width: 10),
                  if (!_isEditMode && !widget.preferPrimaryOnLeft) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _skip,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: tokens.textMuted,
                          side: BorderSide(color: tokens.stroke),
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
                  if (!widget.preferPrimaryOnLeft)
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: _confirm,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: tokens.accent,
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
                ],
              ),
            ],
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

class _PanelDockLabel extends StatelessWidget {
  final String text;

  const _PanelDockLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Text(
      text,
      style: TextStyle(
        fontSize: 11,
        color: tokens.textSubtle,
        fontFamily: 'JetBrains Mono',
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
      ),
    );
  }
}

class _RowLabel extends StatelessWidget {
  final String text;

  const _RowLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return SizedBox(
      width: 56,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          color: tokens.textSubtle,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _PinnedSpaceChip extends StatelessWidget {
  final String value;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _PinnedSpaceChip({
    required this.value,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final text = value.isEmpty ? '長按編輯' : value;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: tokens.tableCellActive,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: tokens.accent.withValues(alpha: 0.42)),
        ),
        child: Center(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontFamily: 'JetBrains Mono',
              color: value.isEmpty ? tokens.textSubtle : tokens.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _AddPinnedChip extends StatelessWidget {
  final VoidCallback? onTap;

  const _AddPinnedChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tokens.panelRaised,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: tokens.stroke),
        ),
        child: Text(
          '+',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: tokens.textMuted,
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
  final bool enabled;
  final VoidCallback onUp;
  final VoidCallback onDown;
  final ValueChanged<String> onInputSubmitted;

  const _FloorStepper({
    required this.controller,
    this.enabled = true,
    required this.onUp,
    required this.onDown,
    required this.onInputSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: tokens.panelRaised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.stroke),
      ),
      child: Row(
        children: [
          _StepBtn(symbol: '−', onTap: enabled ? onDown : null),
          Container(width: 1, height: 22, color: tokens.stroke),
          Expanded(
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 34,
                    child: TextField(
                      controller: controller,
                      enabled: enabled,
                      textAlign: TextAlign.right,
                      maxLength: 3,
                      maxLengthEnforcement: MaxLengthEnforcement.enforced,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9bBrRfF]'),
                        ),
                      ],
                      style: TextStyle(
                        color: tokens.accent,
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
                  Text(
                    'F',
                    style: TextStyle(
                      color: tokens.textSubtle,
                      fontFamily: 'JetBrains Mono',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(width: 1, height: 22, color: tokens.stroke),
          _StepBtn(symbol: '+', onTap: enabled ? onUp : null),
        ],
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  final String symbol;
  final VoidCallback? onTap;
  const _StepBtn({required this.symbol, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap != null ? 1 : 0.35,
        child: Container(
          width: 36,
          height: 38,
          alignment: Alignment.center,
          child: Text(
            symbol,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w300,
              color: tokens.textMuted,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}
