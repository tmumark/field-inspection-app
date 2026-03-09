// Phase 1 — 樓梯設定 Screen
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/colors.dart';
import '../../../models/stair_model.dart';
import '../../../providers/stair_provider.dart';

class StairSetupScreen extends ConsumerStatefulWidget {
  final String caseId;
  const StairSetupScreen({super.key, required this.caseId});

  @override
  ConsumerState<StairSetupScreen> createState() => _StairSetupScreenState();
}

class _StairSetupScreenState extends ConsumerState<StairSetupScreen> {
  final _nameCtrl = TextEditingController();
  final _topCtrl = TextEditingController(text: '8');
  final _bottomCtrl = TextEditingController(text: '1');
  final _addBuildingCtrl = TextEditingController();
  final _addBuildingFocus = FocusNode();
  bool _isAddingBuilding = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _topCtrl.dispose();
    _bottomCtrl.dispose();
    _addBuildingCtrl.dispose();
    _addBuildingFocus.dispose();
    super.dispose();
  }

  int get _basementCount {
    final parsed = int.tryParse(_bottomCtrl.text.trim());
    if (parsed == null || parsed < 0) return 0;
    return parsed;
  }

  void _setBasementCount(int value) {
    final normalized = value < 0 ? 0 : value;
    _bottomCtrl.text = '$normalized';
  }

  void _adjustBasementCount(int delta) {
    _setBasementCount(_basementCount + delta);
    setState(() {});
  }

  int get _topCount {
    final parsed = int.tryParse(_topCtrl.text.trim());
    if (parsed == null || parsed < 1) return 1;
    return parsed;
  }

  void _setTopCount(int value) {
    final normalized = value < 1 ? 1 : value;
    _topCtrl.text = '$normalized';
  }

  void _adjustTopCount(int delta) {
    _setTopCount(_topCount + delta);
    setState(() {});
  }

  void _addStair() {
    final name = _nameCtrl.text.trim();
    final building = ref.read(currentStairBuildingProvider(widget.caseId));
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('請輸入樓梯名稱')));
      return;
    }
    final stairs = ref.read(stairsProvider(widget.caseId));
    if (stairs.any((s) => s.name == name && s.buildingValue == building)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓梯名稱已存在，請改用其他名稱')));
      return;
    }
    final top = int.tryParse(_topCtrl.text.trim());
    if (top == null || top < 1) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('最高樓層請輸入 1 以上整數')));
      return;
    }
    final basementCount = int.tryParse(_bottomCtrl.text.trim());
    if (basementCount == null || basementCount < 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('地下層數請輸入 0 以上整數')));
      return;
    }
    final bottomFloors = -basementCount;

    ref
        .read(stairsProvider(widget.caseId).notifier)
        .addStair(
          Stair(name: name, building: building, top: top, bottom: bottomFloors),
        );
    if (building.isNotEmpty) {
      ref
          .read(stairBuildingTabsProvider(widget.caseId).notifier)
          .addBuilding(building);
    }
    _nameCtrl.clear();
  }

  Future<String?> _promptStairName({
    required String title,
    required String initialValue,
    required String hintText,
    required String confirmText,
  }) {
    var value = initialValue;
    return showDialog<String>(
      context: context,
      useRootNavigator: false,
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
            child: const Text('取消', style: TextStyle(color: AppColors.text3)),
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
        .where((s) => s.buildingValue == stair.buildingValue)
        .toList();
    final newName = await _promptStairName(
      title: '複製樓梯結構',
      initialValue: _suggestDuplicateName(stair.name, stairs),
      hintText: '新樓梯名稱',
      confirmText: '建立',
    );
    if (!mounted || newName == null) return;
    if (newName.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓梯名稱不可為空')));
      return;
    }
    if (stairs.any((s) => s.name == newName)) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓梯名稱已存在，請改用其他名稱')));
      return;
    }
    ref
        .read(stairsProvider(widget.caseId).notifier)
        .addStair(
          Stair(
            name: newName,
            building: stair.buildingValue,
            top: stair.top,
            bottom: stair.bottom,
            extraFloors: [...stair.extraFloors],
          ),
        );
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('樓梯名稱不可為空')));
      return false;
    }
    if (top < 1) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('地上層數最小為 1')));
      return false;
    }
    if (basementCount < 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('地下層數不可小於 0')));
      return false;
    }

    final oldBuilding = original.buildingValue;
    final stairs = ref.read(stairsProvider(widget.caseId));
    final duplicated = stairs.any(
      (s) =>
          s.name == nextName &&
          s.buildingValue == nextBuilding &&
          !(s.name == original.name && s.buildingValue == oldBuilding),
    );
    if (duplicated) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('該棟別已有同名樓梯')));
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

  void _startAddBuilding() {
    setState(() {
      _isAddingBuilding = true;
      _addBuildingCtrl.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _addBuildingFocus.requestFocus();
    });
  }

  void _cancelAddBuilding() {
    setState(() => _isAddingBuilding = false);
    _addBuildingCtrl.clear();
  }

  void _confirmAddBuilding() {
    final value = _addBuildingCtrl.text.trim();
    if (value.isEmpty) {
      _cancelAddBuilding();
      return;
    }
    ref
        .read(stairBuildingTabsProvider(widget.caseId).notifier)
        .addBuilding(value);
    ref
        .read(currentStairBuildingProvider(widget.caseId).notifier)
        .setBuilding(value);
    _cancelAddBuilding();
  }

  List<String> _allBuildings(List<Stair> stairs, List<String> customTabs) {
    final seen = <String>{};
    final result = <String>[];
    for (final b in customTabs) {
      final value = b.trim();
      if (value.isEmpty || !seen.add(value)) continue;
      result.add(value);
    }
    for (final s in stairs) {
      final value = s.buildingValue;
      if (value.isEmpty || !seen.add(value)) continue;
      result.add(value);
    }
    return result;
  }

  Future<void> _copyWholeBuilding(String sourceBuilding) async {
    final source = sourceBuilding.trim();
    if (source.isEmpty) return;
    final existingBuildings = _allBuildings(
      ref.read(stairsProvider(widget.caseId)),
      ref.read(stairBuildingTabsProvider(widget.caseId)),
    );
    var target = source;
    if (existingBuildings.contains(target)) {
      var i = 2;
      var candidate = '${source}_$i';
      while (existingBuildings.contains(candidate)) {
        i++;
        candidate = '${source}_$i';
      }
      target = candidate;
    }
    final confirmedTarget = await _promptStairName(
      title: '複製棟別樓梯結構',
      initialValue: target,
      hintText: '輸入目標棟別名稱',
      confirmText: '複製',
    );
    if (!mounted || confirmedTarget == null) return;
    final dst = confirmedTarget.trim();
    if (dst.isEmpty) return;
    if (dst == source) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('來源棟別與目標棟別不可相同')));
      return;
    }
    ref
        .read(stairsProvider(widget.caseId).notifier)
        .duplicateBuildingStructure(
          sourceBuilding: source,
          targetBuilding: dst,
        );
    ref
        .read(stairBuildingTabsProvider(widget.caseId).notifier)
        .addBuilding(dst);
    ref
        .read(currentStairBuildingProvider(widget.caseId).notifier)
        .setBuilding(dst);
  }

  @override
  Widget build(BuildContext context) {
    final stairs = ref.watch(stairsProvider(widget.caseId));
    final customBuildingTabs = ref.watch(
      stairBuildingTabsProvider(widget.caseId),
    );
    final activeBuilding = ref.watch(
      currentStairBuildingProvider(widget.caseId),
    );
    final buildings = _allBuildings(stairs, customBuildingTabs);
    if (activeBuilding.isNotEmpty && !buildings.contains(activeBuilding)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(currentStairBuildingProvider(widget.caseId).notifier)
            .setBuilding('');
      });
    }
    final grouped = <String, List<Stair>>{};
    for (final stair in stairs) {
      final building = stair.buildingValue;
      if (activeBuilding.isNotEmpty && building != activeBuilding) continue;
      grouped.putIfAbsent(building, () => <Stair>[]).add(stair);
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => context.go('/case/${widget.caseId}'),
        ),
        title: const Text(
          '樓梯設定',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        actions: [
          if (stairs.isNotEmpty)
            TextButton(
              onPressed: () {
                ref.read(selectedStairProvider(widget.caseId).notifier).state =
                    null;
                context.go('/case/${widget.caseId}/stair-check');
              },
              child: const Text(
                '開始拍攝 →',
                style: TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // Add stair form
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '新增樓梯',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '棟別',
                  style: TextStyle(fontSize: 11, color: AppColors.text3),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 34,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _BuildingChoiceChip(
                          label: '不分棟',
                          selected: activeBuilding.isEmpty,
                          onTap: () => ref
                              .read(
                                currentStairBuildingProvider(
                                  widget.caseId,
                                ).notifier,
                              )
                              .setBuilding(''),
                        ),
                        const SizedBox(width: 6),
                        ...buildings.map((building) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: _BuildingChoiceChip(
                              label: building,
                              selected: activeBuilding == building,
                              onTap: () => ref
                                  .read(
                                    currentStairBuildingProvider(
                                      widget.caseId,
                                    ).notifier,
                                  )
                                  .setBuilding(building),
                              onLongPress: () => ref
                                  .read(
                                    stairBuildingTabsProvider(
                                      widget.caseId,
                                    ).notifier,
                                  )
                                  .removeBuilding(building),
                            ),
                          );
                        }),
                        if (_isAddingBuilding)
                          _InlineBuildingInput(
                            controller: _addBuildingCtrl,
                            focusNode: _addBuildingFocus,
                            onConfirm: _confirmAddBuilding,
                            onCancel: _cancelAddBuilding,
                          )
                        else
                          _AddBuildingTinyButton(onTap: _startAddBuilding),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  '樓梯名稱',
                  style: TextStyle(fontSize: 11, color: AppColors.text3),
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: _nameCtrl,
                  style: const TextStyle(color: AppColors.text),
                  decoration: const InputDecoration(
                    hintText: '如：A、北梯',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '地上層數',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.text3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '預設 8 層開始',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.text3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _CountStepper(
                            value: _topCount,
                            onDecrease: () => _adjustTopCount(-1),
                            onIncrease: () => _adjustTopCount(1),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '地下層數',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.text3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '預設 1 層，最小 0',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.text3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _CountStepper(
                            value: _basementCount,
                            onDecrease: () => _adjustBasementCount(-1),
                            onIncrease: () => _adjustBasementCount(1),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _addStair,
                    child: const Text(
                      '新增樓梯',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Stair list
          if (stairs.isNotEmpty) ...[
            const Text(
              '已設定的樓梯',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.text3,
                fontFamily: 'JetBrains Mono',
              ),
            ),
            const SizedBox(height: 6),
            ...grouped.entries.map((entry) {
              final building = entry.key;
              final stairsInBuilding = entry.value;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4, top: 2),
                    child: Row(
                      children: [
                        Text(
                          building.isEmpty ? '不分棟' : building,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.text2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        if (building.isNotEmpty)
                          OutlinedButton(
                            onPressed: () => _copyWholeBuilding(building),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.accent,
                              side: BorderSide(
                                color: AppColors.accentAlpha(0.5),
                              ),
                              minimumSize: const Size(0, 28),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: const Text(
                              '複製整棟結構',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  ...stairsInBuilding.map(
                    (s) => _StairTile(
                      stair: s,
                      buildings: buildings,
                      onOpen: () {
                        ref
                                .read(
                                  selectedStairProvider(widget.caseId).notifier,
                                )
                                .state =
                            '${s.buildingValue}||${s.name}';
                        context.go('/case/${widget.caseId}/stair-check');
                      },
                      onDuplicate: () => _duplicateStair(s),
                      onSave:
                          ({
                            required String name,
                            required String building,
                            required int top,
                            required int basementCount,
                          }) => _saveStairEdit(
                            original: s,
                            name: name,
                            building: building,
                            top: top,
                            basementCount: basementCount,
                          ),
                      onDelete: () => ref
                          .read(stairsProvider(widget.caseId).notifier)
                          .removeStair(s.name, building: s.buildingValue),
                    ),
                  ),
                ],
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _BuildingChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _BuildingChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentAlpha(0.18) : AppColors.surface2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.accent : AppColors.text2,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _AddBuildingTinyButton extends StatelessWidget {
  final VoidCallback onTap;

  const _AddBuildingTinyButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border, style: BorderStyle.solid),
          color: AppColors.surface,
        ),
        child: const Center(
          child: Text(
            '+',
            style: TextStyle(
              fontSize: 16,
              color: AppColors.text3,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineBuildingInput extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const _InlineBuildingInput({
    required this.controller,
    required this.focusNode,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      height: 34,
      padding: const EdgeInsets.only(left: 10, right: 6),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.accentAlpha(0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              style: const TextStyle(color: AppColors.text, fontSize: 11.5),
              decoration: const InputDecoration(
                hintText: '輸入棟別',
                border: InputBorder.none,
                isDense: true,
                hintStyle: TextStyle(color: AppColors.text3, fontSize: 11.5),
              ),
              onSubmitted: (_) => onConfirm(),
            ),
          ),
          IconButton(
            onPressed: onConfirm,
            icon: const Icon(Icons.check_rounded, size: 16),
            color: AppColors.green,
            splashRadius: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
          IconButton(
            onPressed: onCancel,
            icon: const Icon(Icons.close_rounded, size: 18),
            color: AppColors.text3,
            splashRadius: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
        ],
      ),
    );
  }
}

class _CountStepper extends StatelessWidget {
  final int value;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  const _CountStepper({
    required this.value,
    required this.onDecrease,
    required this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _StepperButton(symbol: '−', onTap: onDecrease),
          Container(width: 1, height: 22, color: AppColors.border),
          Expanded(
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.accent,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                fontFamily: 'JetBrains Mono',
              ),
            ),
          ),
          Container(width: 1, height: 22, color: AppColors.border),
          _StepperButton(symbol: '+', onTap: onIncrease),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final String symbol;
  final VoidCallback onTap;

  const _StepperButton({required this.symbol, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 38,
        height: double.infinity,
        child: Center(
          child: Text(
            symbol,
            style: const TextStyle(
              color: AppColors.text2,
              fontSize: 19,
              fontWeight: FontWeight.w300,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _StairTile extends StatefulWidget {
  final Stair stair;
  final List<String> buildings;
  final VoidCallback onOpen;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final bool Function({
    required String name,
    required String building,
    required int top,
    required int basementCount,
  })
  onSave;

  const _StairTile({
    required this.stair,
    required this.buildings,
    required this.onOpen,
    required this.onDuplicate,
    required this.onDelete,
    required this.onSave,
  });

  @override
  State<_StairTile> createState() => _StairTileState();
}

class _StairTileState extends State<_StairTile> {
  late final TextEditingController _nameCtrl;
  late int _top;
  late int _basement;
  late String _building;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _syncFromWidget();
  }

  @override
  void didUpdateWidget(covariant _StairTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed =
        oldWidget.stair.name != widget.stair.name ||
        oldWidget.stair.buildingValue != widget.stair.buildingValue ||
        oldWidget.stair.top != widget.stair.top ||
        oldWidget.stair.bottom != widget.stair.bottom;
    if (changed && !_editing) {
      _syncFromWidget();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _syncFromWidget() {
    _nameCtrl.text = widget.stair.name;
    _top = widget.stair.top;
    _basement = widget.stair.bottom < 0 ? -widget.stair.bottom : 0;
    _building = widget.stair.buildingValue;
  }

  List<String> get _buildingOptions {
    final seen = <String>{''};
    final result = <String>[''];
    for (final b in widget.buildings) {
      final value = b.trim();
      if (value.isEmpty || !seen.add(value)) continue;
      result.add(value);
    }
    if (_building.isNotEmpty && seen.add(_building)) {
      result.add(_building);
    }
    return result;
  }

  String get _rangeText {
    if (widget.stair.bottom < 0) {
      return 'B${-widget.stair.bottom}F ～ ${widget.stair.top}F　共 ${widget.stair.totalFloors} 層';
    }
    return '1F ～ ${widget.stair.top}F　共 ${widget.stair.totalFloors} 層';
  }

  void _changeTop(int delta) {
    setState(() {
      _top = (_top + delta).clamp(1, 99);
    });
  }

  void _changeBasement(int delta) {
    setState(() {
      _basement = (_basement + delta).clamp(0, 20);
    });
  }

  void _startEdit() {
    setState(() {
      _syncFromWidget();
      _editing = true;
    });
  }

  void _cancelEdit() {
    setState(() {
      _syncFromWidget();
      _editing = false;
    });
  }

  void _saveEdit() {
    final ok = widget.onSave(
      name: _nameCtrl.text.trim(),
      building: _building,
      top: _top,
      basementCount: _basement,
    );
    if (!ok) return;
    setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: _editing ? AppColors.accentAlpha(0.55) : AppColors.border,
        ),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 150),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: _editing ? _buildEdit() : _buildView(),
      ),
    );
  }

  Widget _buildView() {
    return Row(
      key: const ValueKey('view'),
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: widget.onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.stair.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    _rangeText,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontFamily: 'JetBrains Mono',
                      color: AppColors.text3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        _TileMiniButton(label: '複製', onPressed: widget.onDuplicate),
        const SizedBox(width: 6),
        _TileMiniButton(label: '編輯', onPressed: _startEdit),
      ],
    );
  }

  Widget _buildEdit() {
    return Column(
      key: const ValueKey('edit'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.accentAlpha(0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.accentAlpha(0.3)),
              ),
              child: const Text(
                '編輯中',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.accent,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const Spacer(),
            _TileMiniButton(label: '儲存', onPressed: _saveEdit, isAccent: true),
            const SizedBox(width: 6),
            _TileMiniButton(
              label: '刪除',
              onPressed: widget.onDelete,
              isDanger: true,
            ),
            const SizedBox(width: 6),
            _TileMiniButton(label: '取消', onPressed: _cancelEdit),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 30,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _buildingOptions.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final value = _buildingOptions[i];
              final selected = value == _building;
              return GestureDetector(
                onTap: () => setState(() => _building = value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.accentAlpha(0.16)
                        : AppColors.surface2,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected ? AppColors.accent : AppColors.border,
                    ),
                  ),
                  child: Text(
                    value.isEmpty ? '不分棟' : value,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.accent : AppColors.text2,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _nameCtrl,
          style: const TextStyle(color: AppColors.text, fontSize: 13),
          decoration: const InputDecoration(
            hintText: '樓梯名稱',
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _MiniStepper(
                label: '地上層數',
                value: _top,
                onDecrease: () => _changeTop(-1),
                onIncrease: () => _changeTop(1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MiniStepper(
                label: '地下層數',
                value: _basement,
                onDecrease: () => _changeBasement(-1),
                onIncrease: () => _changeBasement(1),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TileMiniButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool isAccent;
  final bool isDanger;

  const _TileMiniButton({
    required this.label,
    required this.onPressed,
    this.isAccent = false,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = isAccent
        ? Colors.black
        : isDanger
        ? AppColors.red
        : AppColors.text2;
    final bg = isAccent
        ? AppColors.accent
        : isDanger
        ? AppColors.red.withValues(alpha: 0.08)
        : AppColors.surface2;
    final borderColor = isAccent
        ? AppColors.accent
        : isDanger
        ? AppColors.red.withValues(alpha: 0.45)
        : AppColors.border;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        backgroundColor: bg,
        side: BorderSide(color: borderColor),
        minimumSize: const Size(0, 28),
        visualDensity: const VisualDensity(horizontal: -3, vertical: -3),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _MiniStepper extends StatelessWidget {
  final String label;
  final int value;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  const _MiniStepper({
    required this.label,
    required this.value,
    required this.onDecrease,
    required this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.text3,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.surface2,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              _MiniStepButton(symbol: '−', onTap: onDecrease),
              Container(width: 1, height: 18, color: AppColors.border),
              Expanded(
                child: Text(
                  '$value',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'JetBrains Mono',
                  ),
                ),
              ),
              Container(width: 1, height: 18, color: AppColors.border),
              _MiniStepButton(symbol: '+', onTap: onIncrease),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniStepButton extends StatelessWidget {
  final String symbol;
  final VoidCallback onTap;

  const _MiniStepButton({required this.symbol, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 30,
        height: double.infinity,
        child: Center(
          child: Text(
            symbol,
            style: const TextStyle(
              color: AppColors.text2,
              fontSize: 17,
              fontWeight: FontWeight.w300,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}
