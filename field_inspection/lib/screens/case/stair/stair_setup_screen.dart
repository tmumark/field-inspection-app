import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/stair_model.dart';
import '../../../providers/stair_provider.dart';
import '../../../widgets/app_handedness_toggle_button.dart';
import '../../../widgets/app_theme_toggle_button.dart';
import '../../../widgets/control_dock.dart';
import '../../../widgets/line_filter_chip.dart';

class StairSetupScreen extends ConsumerStatefulWidget {
  final String caseId;

  const StairSetupScreen({super.key, required this.caseId});

  @override
  ConsumerState<StairSetupScreen> createState() => _StairSetupScreenState();
}

class _StairSetupScreenState extends ConsumerState<StairSetupScreen> {
  final _nameCtrl = TextEditingController();
  final _topCtrl = TextEditingController(text: '10');
  final _bottomCtrl = TextEditingController(text: '1');
  final _textStructureCtrl = TextEditingController();

  String? _editingOriginalName;
  String _editingOriginalBuilding = '';
  bool _showTextEditor = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _topCtrl.dispose();
    _bottomCtrl.dispose();
    _textStructureCtrl.dispose();
    super.dispose();
  }

  int get _basementCount {
    final parsed = int.tryParse(_bottomCtrl.text.trim());
    if (parsed == null || parsed < 0) return 0;
    return parsed;
  }

  int get _topCount {
    final parsed = int.tryParse(_topCtrl.text.trim());
    if (parsed == null || parsed < 1) return 1;
    return parsed;
  }

  bool get _isEditing => _editingOriginalName != null;

  void _setBasementCount(int value) {
    _bottomCtrl.text = '${value < 0 ? 0 : value}';
  }

  void _setTopCount(int value) {
    _topCtrl.text = '${value < 1 ? 1 : value}';
  }

  void _adjustBasementCount(int delta) {
    _setBasementCount(_basementCount + delta);
    setState(() {});
  }

  void _adjustTopCount(int delta) {
    _setTopCount(_topCount + delta);
    setState(() {});
  }

  List<String> _allBuildings(List<Stair> stairs, List<String> customTabs) {
    final seen = <String>{};
    final result = <String>[];
    for (final building in customTabs) {
      final value = building.trim();
      if (value.isEmpty || !seen.add(value)) continue;
      result.add(value);
    }
    for (final stair in stairs) {
      final value = stair.buildingValue;
      if (value.isEmpty || !seen.add(value)) continue;
      result.add(value);
    }
    return result;
  }

  String _buildingLabel(String building) {
    final value = building.trim();
    return value.isEmpty ? '未指定棟別' : value;
  }

  void _closeScreen() {
    if (Navigator.of(context).canPop()) {
      context.pop();
      return;
    }
    context.go('/case/${widget.caseId}');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _serializeAllStructures(List<Stair> stairs) {
    final grouped = <String, List<Stair>>{};
    for (final stair in stairs) {
      grouped.putIfAbsent(stair.buildingValue, () => <Stair>[]).add(stair);
    }
    final buildings = grouped.keys.toList()..sort();
    final blocks = <String>[];
    for (final building in buildings) {
      final label = building.trim().isEmpty ? '未指定棟別' : building.trim();
      final lines = <String>['[$label]'];
      final items = grouped[building]!
        ..sort((a, b) => a.name.compareTo(b.name));
      for (final stair in items) {
        lines.add('${stair.name} ${_rangeToken(stair)}');
      }
      blocks.add(lines.join('\n'));
    }
    return blocks.join('\n\n');
  }

  String _serializeBuildingStructure(String building, List<Stair> stairs) {
    final items =
        stairs.where((s) => s.buildingValue == building.trim()).toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return _serializeAllStructures(items);
  }

  String _serializeSingleStair(Stair stair) {
    final building = stair.buildingValue.trim().isEmpty
        ? '未指定棟別'
        : stair.buildingValue.trim();
    return '[$building]\n${stair.name} ${_rangeToken(stair)}';
  }

  String _rangeToken(Stair stair) {
    final min = stair.bottom < 0 ? 'B${-stair.bottom}' : '1';
    final max = '${stair.top}';
    return '$min-$max';
  }

  void _copyText(String text, String successMessage) {
    Clipboard.setData(ClipboardData(text: text));
    _showMessage(successMessage);
  }

  List<Stair> _parseStructureText(String raw) {
    final lines = raw
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    final result = <Stair>[];
    var currentBuilding = '';
    for (final line in lines) {
      if (line.startsWith('[') && line.endsWith(']')) {
        final next = line.substring(1, line.length - 1).trim();
        currentBuilding = next == '未指定棟別' ? '' : next;
        continue;
      }
      final match = RegExp(r'^(.+?)\s+(B?\d+)-(\d+)$').firstMatch(line);
      if (match == null) {
        throw FormatException('無法解析：$line');
      }
      final name = match.group(1)!.trim();
      final minToken = match.group(2)!.trim().toUpperCase();
      final max = int.tryParse(match.group(3)!);
      if (name.isEmpty || max == null || max < 1) {
        throw FormatException('格式錯誤：$line');
      }
      final bottom = minToken.startsWith('B')
          ? -int.parse(minToken.substring(1))
          : 1;
      result.add(
        Stair(name: name, building: currentBuilding, top: max, bottom: bottom),
      );
    }
    return result;
  }

  void _applyStructureText() {
    final raw = _textStructureCtrl.text.trim();
    if (raw.isEmpty) {
      _showMessage('請先貼上文字結構');
      return;
    }
    try {
      final parsed = _parseStructureText(raw);
      ref.read(stairsProvider(widget.caseId).notifier).replaceAll(parsed);
      final buildings =
          parsed
              .map((s) => s.buildingValue)
              .where((b) => b.isNotEmpty)
              .toSet()
              .toList()
            ..sort();
      ref
          .read(stairBuildingTabsProvider(widget.caseId).notifier)
          .setBuildings(buildings);
      if (buildings.isNotEmpty) {
        ref
            .read(currentStairBuildingProvider(widget.caseId).notifier)
            .setBuilding(buildings.first);
      }
      _showMessage('已依文字生成結構');
    } on FormatException catch (error) {
      _showMessage(error.message);
    }
  }

  void _resetDraft({bool keepCurrentBuilding = true}) {
    _editingOriginalName = null;
    _editingOriginalBuilding = '';
    _nameCtrl.clear();
    _setTopCount(10);
    _setBasementCount(1);
    if (!keepCurrentBuilding) {
      ref
          .read(currentStairBuildingProvider(widget.caseId).notifier)
          .setBuilding('');
    }
    setState(() {});
  }

  void _loadDraftFromStair(Stair stair) {
    _editingOriginalName = stair.name;
    _editingOriginalBuilding = stair.buildingValue;
    _nameCtrl.text = stair.name;
    _setTopCount(stair.top);
    _setBasementCount(stair.bottom < 0 ? -stair.bottom : 0);
    ref
        .read(currentStairBuildingProvider(widget.caseId).notifier)
        .setBuilding(stair.buildingValue);
    setState(() {});
  }

  Future<String?> _promptName({
    required String title,
    required String initialValue,
    required String hintText,
    required String confirmText,
  }) async {
    final tokens = context.appTheme;
    var value = initialValue;
    return showDialog<String>(
      context: context,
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
          onChanged: (next) => value = next,
          onFieldSubmitted: (_) => Navigator.pop(ctx, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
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
  }

  Future<void> _addBuilding() async {
    final value = await _promptName(
      title: '新增棟別',
      initialValue: '',
      hintText: '例如 A棟、B棟、C棟',
      confirmText: '新增',
    );
    if (!mounted || value == null) return;
    final building = value.trim();
    if (building.isEmpty) return;
    ref
        .read(stairBuildingTabsProvider(widget.caseId).notifier)
        .addBuilding(building);
    ref
        .read(currentStairBuildingProvider(widget.caseId).notifier)
        .setBuilding(building);
  }

  Stair? _editingOriginal(List<Stair> stairs) {
    if (_editingOriginalName == null) return null;
    for (final stair in stairs) {
      if (stair.name == _editingOriginalName &&
          stair.buildingValue == _editingOriginalBuilding) {
        return stair;
      }
    }
    return null;
  }

  String _suggestDuplicateName(String baseName, List<Stair> stairs) {
    final names = stairs.map((s) => s.name).toSet();
    var number = 2;
    var candidate = '${baseName}_$number';
    while (names.contains(candidate)) {
      number++;
      candidate = '${baseName}_$number';
    }
    return candidate;
  }

  Future<void> _duplicateStair(Stair stair) async {
    final stairs = ref
        .read(stairsProvider(widget.caseId))
        .where((item) => item.buildingValue == stair.buildingValue)
        .toList();
    final newName = await _promptName(
      title: '複製樓梯結構',
      initialValue: _suggestDuplicateName(stair.name, stairs),
      hintText: '新樓梯名稱',
      confirmText: '建立',
    );
    if (!mounted || newName == null) return;
    final normalized = newName.trim();
    if (normalized.isEmpty) {
      _showMessage('樓梯名稱不可為空');
      return;
    }
    if (stairs.any((item) => item.name == normalized)) {
      _showMessage('樓梯名稱已存在，請改用其他名稱');
      return;
    }
    ref
        .read(stairsProvider(widget.caseId).notifier)
        .addStair(
          Stair(
            name: normalized,
            building: stair.buildingValue,
            top: stair.top,
            bottom: stair.bottom,
            extraFloors: [...stair.extraFloors],
          ),
        );
    _showMessage('已複製樓梯結構');
  }

  bool _saveStairEdit({
    required Stair original,
    required String name,
    required String building,
    required int top,
    required int basementCount,
  }) {
    final nextName = name.trim();
    final nextBuilding = building.trim();
    if (nextName.isEmpty) {
      _showMessage('樓梯名稱不可為空');
      return false;
    }
    if (top < 1) {
      _showMessage('最高樓層請輸入 1 以上整數');
      return false;
    }
    if (basementCount < 0) {
      _showMessage('地下層數請輸入 0 以上整數');
      return false;
    }

    final oldBuilding = original.buildingValue;
    final stairs = ref.read(stairsProvider(widget.caseId));
    final duplicated = stairs.any(
      (stair) =>
          stair.name == nextName &&
          stair.buildingValue == nextBuilding &&
          !(stair.name == original.name && stair.buildingValue == oldBuilding),
    );
    if (duplicated) {
      _showMessage('該棟別已有同名樓梯');
      return false;
    }

    final draft = Stair(
      name: nextName,
      building: nextBuilding,
      top: top,
      bottom: -basementCount,
      extraFloors: [...original.extraFloors],
    );
    final allowedFloors = draft.allFloors.toSet();
    final normalizedDone = <String, bool>{
      for (final entry in original.floorsDone.entries)
        if (allowedFloors.contains(entry.key)) entry.key: entry.value,
    };
    final updated = draft.copyWith(floorsDone: normalizedDone);

    ref
        .read(stairsProvider(widget.caseId).notifier)
        .editStair(
          oldName: original.name,
          oldBuilding: oldBuilding,
          updated: updated,
        );
    ref
        .read(stairPhotosProvider(widget.caseId).notifier)
        .moveStair(
          oldName: original.name,
          newName: nextName,
          oldBuilding: oldBuilding,
          newBuilding: nextBuilding,
        );

    if (nextBuilding.isNotEmpty) {
      ref
          .read(stairBuildingTabsProvider(widget.caseId).notifier)
          .addBuilding(nextBuilding);
    }

    final oldKey = '$oldBuilding||${original.name}';
    final selected = ref.read(selectedStairProvider(widget.caseId));
    if (selected == oldKey) {
      ref.read(selectedStairProvider(widget.caseId).notifier).state =
          '$nextBuilding||$nextName';
    }
    return true;
  }

  void _openStairCapture(Stair stair, {String? targetFloor}) {
    final floor =
        targetFloor ??
        stair.allFloors.firstWhere(
          (item) => !stair.isFloorDone(item),
          orElse: () => stair.allFloors.first,
        );
    ref
        .read(currentStairBuildingProvider(widget.caseId).notifier)
        .setBuilding(stair.buildingValue);
    ref.read(selectedStairProvider(widget.caseId).notifier).state =
        '${stair.buildingValue}||${stair.name}';
    ref.read(pendingStairFloorProvider(widget.caseId).notifier).state = floor;
    context.go('/case/${widget.caseId}/stair-check');
  }

  Stair? _saveDraft({bool openAfterSave = false}) {
    final name = _nameCtrl.text.trim();
    final building = ref.read(currentStairBuildingProvider(widget.caseId));
    final top = _topCount;
    final basementCount = _basementCount;

    if (name.isEmpty) {
      _showMessage('請輸入樓梯名稱');
      return null;
    }

    if (_isEditing) {
      final original = _editingOriginal(
        ref.read(stairsProvider(widget.caseId)),
      );
      if (original == null) {
        _showMessage('找不到原始樓梯資料，請重新選取');
        return null;
      }
      final updated = Stair(
        name: name,
        building: building,
        top: top,
        bottom: -basementCount,
        extraFloors: [...original.extraFloors],
        floorsDone: {
          for (final entry in original.floorsDone.entries)
            if ({
              ...Stair(
                name: name,
                building: building,
                top: top,
                bottom: -basementCount,
                extraFloors: [...original.extraFloors],
              ).allFloors,
            }.contains(entry.key))
              entry.key: entry.value,
        },
      );
      final ok = _saveStairEdit(
        original: original,
        name: name,
        building: building,
        top: top,
        basementCount: basementCount,
      );
      if (!ok) return null;
      _showMessage('已更新樓梯結構');
      _resetDraft();
      if (openAfterSave) {
        _openStairCapture(updated);
      }
      return updated;
    } else {
      final stairs = ref.read(stairsProvider(widget.caseId));
      if (stairs.any(
        (stair) => stair.name == name && stair.buildingValue == building,
      )) {
        _showMessage('樓梯名稱已存在，請改用其他名稱');
        return null;
      }
      final created = Stair(
        name: name,
        building: building,
        top: top,
        bottom: -basementCount,
      );
      ref.read(stairsProvider(widget.caseId).notifier).addStair(created);
      if (building.isNotEmpty) {
        ref
            .read(stairBuildingTabsProvider(widget.caseId).notifier)
            .addBuilding(building);
      }
      _showMessage('已新增樓梯結構');
      _resetDraft();
      if (openAfterSave) {
        _openStairCapture(created);
      }
      return created;
    }
  }

  void _deleteEditingDraft() {
    if (!_isEditing) return;
    ref
        .read(stairsProvider(widget.caseId).notifier)
        .removeStair(_editingOriginalName!, building: _editingOriginalBuilding);
    _showMessage('已刪除樓梯結構');
    _resetDraft();
  }

  Future<void> _duplicateStairAndShoot(Stair stair) async {
    final sameBuilding = ref
        .read(stairsProvider(widget.caseId))
        .where((item) => item.buildingValue == stair.buildingValue)
        .toList();
    final nextName = await _promptName(
      title: '複製下一支樓梯',
      initialValue: _suggestDuplicateName(stair.name, sameBuilding),
      hintText: '輸入新樓梯名稱',
      confirmText: '複製並開拍',
    );
    if (!mounted || nextName == null) return;
    final normalized = nextName.trim();
    if (normalized.isEmpty) {
      _showMessage('樓梯名稱不可為空');
      return;
    }
    if (sameBuilding.any((item) => item.name == normalized)) {
      _showMessage('樓梯名稱已存在，請改用其他名稱');
      return;
    }
    final duplicated = Stair(
      name: normalized,
      building: stair.buildingValue,
      top: stair.top,
      bottom: stair.bottom,
      extraFloors: [...stair.extraFloors],
    );
    ref.read(stairsProvider(widget.caseId).notifier).addStair(duplicated);
    if (duplicated.buildingValue.isNotEmpty) {
      ref
          .read(stairBuildingTabsProvider(widget.caseId).notifier)
          .addBuilding(duplicated.buildingValue);
    }
    _showMessage('已複製 ${stair.name}，準備拍攝 ${duplicated.name}');
    _openStairCapture(duplicated);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    final stairs = ref.watch(stairsProvider(widget.caseId));
    final customBuildingTabs = ref.watch(
      stairBuildingTabsProvider(widget.caseId),
    );
    final requestedBuilding = ref.watch(
      currentStairBuildingProvider(widget.caseId),
    );
    final buildings = _allBuildings(stairs, customBuildingTabs);
    final activeBuilding = buildings.contains(requestedBuilding)
        ? requestedBuilding
        : '';
    final filteredStairs = activeBuilding.isEmpty
        ? stairs
        : stairs
              .where((stair) => stair.buildingValue == activeBuilding)
              .toList();

    if (requestedBuilding.isNotEmpty && requestedBuilding != activeBuilding) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(currentStairBuildingProvider(widget.caseId).notifier)
            .setBuilding('');
      });
    }

    return Scaffold(
      backgroundColor: tokens.canvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: _closeScreen,
        ),
        titleSpacing: 8,
        title: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: tokens.panelRaised,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.stroke),
              ),
              child: Icon(
                Icons.architecture_outlined,
                color: tokens.accent,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '樓梯結構',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: tokens.text,
                    ),
                  ),
                  Text(
                    '建立後直接開拍',
                    style: TextStyle(
                      fontSize: 11,
                      color: tokens.textSubtle,
                      fontFamily: 'JetBrains Mono',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: const [
          AppHandednessToggleButton(padding: EdgeInsets.only(right: 4)),
          AppThemeToggleButton(),
          SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: BottomActionDock(
        label: '操作',
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _addBuilding,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: tokens.panel,
                ),
                icon: const Icon(Icons.apartment_outlined, size: 18),
                label: const Text('新增棟別'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _nameCtrl.text.trim().isNotEmpty || _isEditing
                    ? () => _saveDraft(openAfterSave: true)
                    : stairs.isEmpty
                    ? null
                    : () => _openStairCapture(
                        filteredStairs.isNotEmpty
                            ? filteredStairs.first
                            : stairs.first,
                      ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: Icon(
                  _nameCtrl.text.trim().isNotEmpty || _isEditing
                      ? Icons.play_circle_outline
                      : Icons.grid_view_rounded,
                  size: 18,
                ),
                label: Text(
                  _nameCtrl.text.trim().isNotEmpty || _isEditing
                      ? (_isEditing ? '更新並開拍' : '建立並開拍')
                      : '開始拍攝',
                ),
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          _SetupCard(
            icon: Icons.domain_add_outlined,
            title: '新增 / 編輯樓梯',
            trailing: _isEditing
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.tableCellActive,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: tokens.accent.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Text(
                      '編輯中',
                      style: TextStyle(
                        color: tokens.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  )
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      LineFilterChip(
                        label: '未指定棟別',
                        selected: activeBuilding.isEmpty,
                        onTap: () => ref
                            .read(
                              currentStairBuildingProvider(
                                widget.caseId,
                              ).notifier,
                            )
                            .setBuilding(''),
                      ),
                      const SizedBox(width: 8),
                      for (final building in buildings) ...[
                        LineFilterChip(
                          label: building,
                          selected: activeBuilding == building,
                          onTap: () => ref
                              .read(
                                currentStairBuildingProvider(
                                  widget.caseId,
                                ).notifier,
                              )
                              .setBuilding(
                                activeBuilding == building ? '' : building,
                              ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      OutlinedButton.icon(
                        onPressed: _addBuilding,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('新增棟別'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                  decoration: BoxDecoration(
                    color: _isEditing
                        ? tokens.tableCellActive.withValues(alpha: 0.35)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    border: Border(
                      bottom: BorderSide(
                        color: _isEditing ? tokens.accent : tokens.stroke,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeBuilding.isEmpty
                            ? '未指定棟別'
                            : _buildingLabel(activeBuilding),
                        style: TextStyle(
                          color: tokens.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _nameCtrl,
                        style: TextStyle(
                          color: tokens.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                        decoration: const InputDecoration(
                          hintText: '輸入樓梯名稱，例如 A梯、前梯、Stair 01',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _CompactCounter(
                              label: '地下',
                              value: _basementCount,
                              onDecrease: () => _adjustBasementCount(-1),
                              onIncrease: () => _adjustBasementCount(1),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'to',
                              style: TextStyle(
                                color: tokens.textSubtle,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _CompactCounter(
                              label: '最高',
                              value: _topCount,
                              onDecrease: () => _adjustTopCount(-1),
                              onIncrease: () => _adjustTopCount(1),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: _isEditing
                                ? _deleteEditingDraft
                                : _resetDraft,
                            icon: Icon(
                              _isEditing
                                  ? Icons.delete_outline
                                  : Icons.restart_alt,
                              size: 17,
                              color: _isEditing
                                  ? tokens.danger
                                  : tokens.textMuted,
                            ),
                            label: Text(
                              _isEditing ? '刪除' : '清空',
                              style: TextStyle(
                                color: _isEditing
                                    ? tokens.danger
                                    : tokens.textMuted,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            onPressed: () => _saveDraft(),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                            icon: Icon(
                              _isEditing
                                  ? Icons.save_outlined
                                  : Icons.add_circle_outline,
                              size: 18,
                            ),
                            label: Text(_isEditing ? '更新結構' : '新增樓梯'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SetupCard(
            icon: Icons.layers_outlined,
            title: '已建立樓梯',
            trailing: TextButton.icon(
              onPressed: activeBuilding.isEmpty
                  ? null
                  : () => _copyText(
                      _serializeBuildingStructure(activeBuilding, stairs),
                      '已複製整棟文字',
                    ),
              icon: const Icon(Icons.content_copy_outlined, size: 18),
              label: const Text(
                '複製棟別',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (activeBuilding.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _buildingLabel(activeBuilding),
                      style: TextStyle(
                        color: tokens.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                if (filteredStairs.isEmpty)
                  _EmptyHint(
                    message: activeBuilding.isEmpty
                        ? '尚未建立任何樓梯核心。'
                        : '${_buildingLabel(activeBuilding)} 尚未建立核心。',
                  )
                else
                  Column(
                    children: [
                      for (
                        var index = 0;
                        index < filteredStairs.length;
                        index++
                      ) ...[
                        _ConfiguredCoreRow(
                          stair: filteredStairs[index],
                          selected:
                              _editingOriginalName ==
                                  filteredStairs[index].name &&
                              _editingOriginalBuilding ==
                                  filteredStairs[index].buildingValue,
                          onEdit: () =>
                              _loadDraftFromStair(filteredStairs[index]),
                          onOpen: () =>
                              _openStairCapture(filteredStairs[index]),
                          onDuplicate: () =>
                              _duplicateStair(filteredStairs[index]),
                          onDuplicateAndShoot: () =>
                              _duplicateStairAndShoot(filteredStairs[index]),
                          onCopyText: () => _copyText(
                            _serializeSingleStair(filteredStairs[index]),
                            '已複製樓梯文字',
                          ),
                          onDelete: () {
                            ref
                                .read(stairsProvider(widget.caseId).notifier)
                                .removeStair(
                                  filteredStairs[index].name,
                                  building: filteredStairs[index].buildingValue,
                                );
                            if (_editingOriginalName ==
                                    filteredStairs[index].name &&
                                _editingOriginalBuilding ==
                                    filteredStairs[index].buildingValue) {
                              _resetDraft();
                            }
                            _showMessage('已刪除樓梯結構');
                          },
                        ),
                        if (index != filteredStairs.length - 1)
                          const SizedBox(height: 10),
                      ],
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SetupCard(
            icon: Icons.notes_outlined,
            title: '文字匯入',
            trailing: TextButton.icon(
              onPressed: () {
                setState(() {
                  _showTextEditor = !_showTextEditor;
                  if (_showTextEditor) {
                    _textStructureCtrl.text = _serializeAllStructures(stairs);
                  }
                });
              },
              icon: Icon(
                _showTextEditor
                    ? Icons.keyboard_arrow_up
                    : Icons.keyboard_arrow_down,
                size: 18,
              ),
              label: Text(
                _showTextEditor ? '收起' : '展開',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            child: !_showTextEditor
                ? Text(
                    '進階匯入用。直接貼舊案件結構文字後生成，平常可不使用。',
                    style: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _textStructureCtrl,
                        minLines: 8,
                        maxLines: 12,
                        style: TextStyle(
                          color: tokens.text,
                          fontSize: 13,
                          fontFamily: 'JetBrains Mono',
                        ),
                        decoration: const InputDecoration(
                          hintText: '[A棟]\n前梯 B1-8\n後梯 B1-8\n\n[B棟]\n北梯 1-10',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                _textStructureCtrl.text =
                                    _serializeAllStructures(stairs);
                              },
                              icon: const Icon(
                                Icons.content_copy_outlined,
                                size: 18,
                              ),
                              label: const Text('載入目前結構'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _applyStructureText,
                              icon: const Icon(
                                Icons.playlist_add_check,
                                size: 18,
                              ),
                              label: const Text('套用文字'),
                            ),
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

class _SetupCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  const _SetupCard({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      decoration: BoxDecoration(color: Colors.transparent),
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: tokens.accent, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: tokens.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              if (trailing != null) ...[trailing!],
            ],
          ),
          const SizedBox(height: 10),
          Container(height: 1, color: tokens.stroke.withValues(alpha: 0.7)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _CompactCounter extends StatelessWidget {
  final String label;
  final int value;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  const _CompactCounter({
    required this.label,
    required this.value,
    required this.onDecrease,
    required this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: tokens.textSubtle,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 44,
          decoration: BoxDecoration(
            color: tokens.panelRaised.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tokens.stroke),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: onDecrease,
                icon: Icon(Icons.remove, color: tokens.textMuted, size: 14),
              ),
              Expanded(
                child: Text(
                  '$value',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: tokens.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'JetBrains Mono',
                  ),
                ),
              ),
              IconButton(
                onPressed: onIncrease,
                icon: Icon(Icons.add, color: tokens.textMuted, size: 14),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConfiguredCoreRow extends StatelessWidget {
  final Stair stair;
  final bool selected;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDuplicateAndShoot;
  final VoidCallback onCopyText;
  final VoidCallback onDelete;

  const _ConfiguredCoreRow({
    required this.stair,
    required this.selected,
    required this.onOpen,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDuplicateAndShoot,
    required this.onCopyText,
    required this.onDelete,
  });

  String get _rangeText {
    final basementCount = stair.bottom < 0 ? -stair.bottom : 0;
    if (basementCount > 0) {
      return 'B${basementCount}F - ${stair.top}F';
    }
    return '1F - ${stair.top}F';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: selected
                ? tokens.tableCellActive.withValues(alpha: 0.45)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border(
              bottom: BorderSide(
                color: selected ? tokens.accent : tokens.stroke,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.drag_indicator, color: tokens.textSubtle),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stair.name,
                      style: TextStyle(
                        color: tokens.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${stair.buildingValue.isEmpty ? '未指定棟別' : stair.buildingValue} · $_rangeText',
                      style: TextStyle(
                        color: tokens.textMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${stair.totalFloors} 個樓層節點',
                      style: TextStyle(color: tokens.textSubtle, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onOpen,
                icon: Icon(Icons.play_arrow_rounded, color: tokens.success),
                tooltip: '開拍',
              ),
              IconButton(
                onPressed: onEdit,
                icon: Icon(Icons.edit_outlined, color: tokens.info),
                tooltip: '編輯',
              ),
              IconButton(
                onPressed: onDuplicateAndShoot,
                icon: Icon(Icons.copy_outlined, color: tokens.accent),
                tooltip: '複製並開拍',
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz, color: tokens.textMuted),
                onSelected: (value) {
                  switch (value) {
                    case 'duplicate':
                      onDuplicate();
                      break;
                    case 'copy':
                      onCopyText();
                      break;
                    case 'delete':
                      onDelete();
                      break;
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem<String>(
                    value: 'duplicate',
                    child: Text('只複製結構'),
                  ),
                  PopupMenuItem<String>(value: 'copy', child: Text('複製文字')),
                  PopupMenuItem<String>(value: 'delete', child: Text('刪除')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  final String message;

  const _EmptyHint({required this.message});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.panelRaised,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.stroke),
      ),
      child: Text(
        message,
        style: TextStyle(color: tokens.textMuted, fontSize: 13, height: 1.5),
      ),
    );
  }
}
